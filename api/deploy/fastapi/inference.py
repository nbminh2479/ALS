import pandas as pd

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
    top_k=5, behavior_override=None
):
    if source_id not in topic_parents:
        raise ValueError(f"source_id {source_id} khong hop le")

    src_parent = topic_parents[source_id]
    same_parent = [tid for tid in all_topics if tid != source_id and topic_parents.get(tid) == src_parent]
    same_scored = score_candidates(
        source_id, same_parent, model, topic_parents, behavior_agg, global_defaults,
        features, behavior_cols, behavior_map, behavior_override
    )

    if len(same_scored) >= top_k:
        return same_scored.head(top_k)

    ranked_parts = [same_scored]
    excluded = set([source_id] + same_parent)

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

            if sum(len(part) for part in ranked_parts) >= top_k:
                break

    if sum(len(part) for part in ranked_parts) < top_k:
        other_candidates = [tid for tid in all_topics if tid not in excluded]
        if other_candidates:
            other_scored = score_candidates(
                source_id, other_candidates, model, topic_parents, behavior_agg, global_defaults,
                features, behavior_cols, behavior_map, behavior_override
            )
            ranked_parts.append(other_scored)

    combined = pd.concat(ranked_parts, ignore_index=True)
    return combined.head(top_k)