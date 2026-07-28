import pandas as pd
import numpy as np

def resolve_behavior(source_id, behavior_override, behavior_agg, global_defaults, behavior_cols, behavior_map):
    source_row = behavior_agg[behavior_agg['source_topic_id'] == source_id]
    if len(source_row) == 1:
        behavior = source_row.iloc[0][behavior_cols].to_dict()
    else:
        behavior = dict(global_defaults)

    if behavior_override:
        for model_col, user_key in behavior_map.items():
            if user_key in behavior_override:
                behavior[model_col] = behavior_override[user_key]

    return behavior


def score_candidates(source_id, candidate_ids, model, topic_parents, behavior_agg, global_defaults, features, behavior_cols, behavior_map, behavior_override=None):
    if source_id not in topic_parents:
        raise ValueError(f"source_id {source_id} khong ton tai trong topic_parents")

    src_parent = topic_parents[source_id]
    behavior = resolve_behavior(source_id, behavior_override, behavior_agg, global_defaults, behavior_cols, behavior_map)
    rows = []

    for cand_id in candidate_ids:
        cand_parent = int(topic_parents.get(cand_id, -1))
        row = {
            'source_topic_id': source_id,
            'recommended_topic_id': cand_id,
            'source_parent': src_parent,
            'candidate_parent': cand_parent,
            'is_same_parent': 1 if src_parent == cand_parent else 0,
            'parent_distance': abs(src_parent - cand_parent),
        }
        row.update(behavior)
        rows.append(row)

    cand_df = pd.DataFrame(rows)
    cand_df['score'] = model.predict(cand_df[features])
    return cand_df.sort_values(['score', 'recommended_topic_id'], ascending=[False, True])


def recommend_related(
    source_id, model, all_topics, topic_parents, behavior_agg, global_defaults,
    features, behavior_cols, behavior_map, transition_parent_prefs=None,
    top_k=5, behavior_override=None,
    exclude_ids=None,
    diversity_method='softmax',
    temperature=0.08
):
    if source_id not in topic_parents:
        raise ValueError(f"source_id {source_id} khong hop le")

    # 1. Apply History Exclusion / Filtering
    if exclude_ids is None:
        exclude_ids = []
    exclude_set = set(exclude_ids)
    exclude_set.add(source_id)  # Always exclude the source topic itself

    src_parent = topic_parents[source_id]
    same_parent = [tid for tid in all_topics if tid not in exclude_set and topic_parents.get(tid) == src_parent]

    if same_parent:
        same_scored = score_candidates(
            source_id, same_parent, model, topic_parents, behavior_agg, global_defaults,
            features, behavior_cols, behavior_map, behavior_override
        )
    else:
        same_scored = pd.DataFrame(columns=['recommended_topic_id', 'score', 'is_same_parent'])

    ranked_parts = [same_scored]
    excluded = set(list(exclude_set) + same_parent)

    # 2. Add Preferred Transition Parents (Tier 2)
    if transition_parent_prefs and src_parent in transition_parent_prefs:
        for parent_id in transition_parent_prefs[src_parent]:
            parent_candidates = [tid for tid in all_topics if tid not in excluded and topic_parents.get(tid) == parent_id]
            if not parent_candidates:
                continue

            parent_scored = score_candidates(
                source_id, parent_candidates, model, topic_parents, behavior_agg, global_defaults,
                features, behavior_cols, behavior_map, behavior_override
            )
            ranked_parts.append(parent_scored)
            excluded.update(parent_candidates)

    # 3. Add Other Candidates (Tier 3)
    other_candidates = [tid for tid in all_topics if tid not in excluded]
    if other_candidates:
        other_scored = score_candidates(
            source_id, other_candidates, model, topic_parents, behavior_agg, global_defaults,
            features, behavior_cols, behavior_map, behavior_override
        )
        ranked_parts.append(other_scored)

    # Combine all candidates across tiers
    combined = pd.concat([df for df in ranked_parts if not df.empty], ignore_index=True)
    if combined.empty:
        return combined

    # 4. Apply Diversity Strategy
    if diversity_method == 'baseline':
        return combined.head(top_k)

    elif diversity_method == 'softmax' or diversity_method == 'gumbel':
        # Candidate pool for sampling (up to 3.5 * top_k candidates)
        pool_size = min(len(combined), max(top_k * 3, 15))
        pool = combined.head(pool_size).copy()

        scores = pool['score'].values.astype(float)
        
        # Adaptive temperature scaling: if mobile sends very low temperature (e.g. 0.08),
        # scale it adaptively so probabilities are not 99.9% concentrated on top 1.
        eff_temp = max(temperature, 0.25) if diversity_method == 'softmax' else max(temperature, 0.15)
        
        # Add Gumbel noise to perturbed scores: S_perturbed = S_i + temp * Gumbel_i
        # Gumbel(0,1) noise = -log(-log(Uniform(0,1)))
        u = np.random.uniform(low=1e-10, high=1.0 - 1e-10, size=len(scores))
        gumbel_noise = -np.log(-np.log(u))
        
        # Calculate perturbed ranking score
        perturbed_scores = scores + (eff_temp * gumbel_noise)
        pool['perturbed_score'] = perturbed_scores
        
        # Rank by perturbed score to get sampled items without replacement
        sampled_df = pool.sort_values('perturbed_score', ascending=False).head(top_k)
        return sampled_df.drop(columns=['perturbed_score'])

    elif diversity_method == 'mmr':
        # Maximal Marginal Relevance (MMR) to balance relevance & parent group diversity
        pool_size = min(len(combined), max(top_k * 4, 20))
        pool = combined.head(pool_size).copy()
        
        selected_rows = []
        selected_parents = []
        remaining = pool.to_dict('records')
        
        lambda_param = 0.7  # 0.7 relevance weight, 0.3 diversity weight
        
        while len(selected_rows) < top_k and remaining:
            best_idx = 0
            best_mmr_score = -float('inf')
            
            for idx, cand in enumerate(remaining):
                rel_score = cand['score']
                cand_parent = cand['candidate_parent']
                # Diversity penalty if parent already represented in selected
                redundancy = selected_parents.count(cand_parent) * 0.25
                div_score = 1.0 - min(redundancy, 1.0)
                
                mmr_score = lambda_param * rel_score + (1 - lambda_param) * div_score
                if mmr_score > best_mmr_score:
                    best_mmr_score = mmr_score
                    best_idx = idx
            
            chosen = remaining.pop(best_idx)
            selected_rows.append(chosen)
            selected_parents.append(chosen['candidate_parent'])
            
        return pd.DataFrame(selected_rows)

    else:
        # Fallback to standard baseline
        return combined.head(top_k)

