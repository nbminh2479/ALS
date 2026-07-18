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

    elif diversity_method == 'softmax':
        # Select a slightly larger candidate pool (up to 3 * top_k) to sample from
        pool_size = min(len(combined), top_k * 3)
        pool = combined.head(pool_size).copy()

        scores = pool['score'].values
        # Numerical-stable Softmax with temperature scaling
        max_score = np.max(scores)
        exp_scores = np.exp((scores - max_score) / temperature)
        probs = exp_scores / np.sum(exp_scores)

        # Sample K items without replacement based on Softmax probabilities
        sampled_indices = np.random.choice(
            len(pool),
            size=min(top_k, len(pool)),
            replace=False,
            p=probs
        )

        sampled_df = pool.iloc[sampled_indices].copy()
        # Sort by original index to keep more relevant/same parent items higher in the display
        return sampled_df.sort_index()

    else:
        # Fallback to standard baseline
        return combined.head(top_k)
