import joblib
import os
import pandas as pd
import numpy as np
from inference import recommend_related

def run_tests():
    base_dir = os.path.dirname(os.path.abspath(__file__))
    model_path = os.path.join(base_dir, 'recommendation_ranking_model_v2.pkl')
    artifacts_path = os.path.join(base_dir, 'recommendation_ranking_artifacts_v2.pkl')

    if not os.path.exists(model_path) or not os.path.exists(artifacts_path):
        # Check inside models directory
        model_path = os.path.join(base_dir, 'models', 'recommendation_ranking_model_v2.pkl')
        artifacts_path = os.path.join(base_dir, 'models', 'recommendation_ranking_artifacts_v2.pkl')

    print(f"Loading model from: {model_path}")
    print(f"Loading artifacts from: {artifacts_path}")

    model = joblib.load(model_path)
    artifacts = joblib.load(artifacts_path)

    all_topics = artifacts['all_topics']
    topic_parents = artifacts['topic_parents']
    behavior_agg = artifacts['behavior_agg']
    global_defaults = artifacts['global_behavior_defaults']
    features = artifacts['features']
    behavior_cols = artifacts['behavior_cols']
    behavior_map = artifacts['behavior_map']
    transition_parent_prefs = artifacts['transition_parent_prefs']
    topic_names = artifacts.get('topic_names', {})

    source_topic_id = 12
    top_k = 8
    num_runs = 10

    print("=" * 70)
    print(f"TEST 1: 10 CONSECUTIVE REQUESTS WITH IDENTICAL INPUT (source_topic_id={source_topic_id}, top_k={top_k})")
    print("=" * 70)

    results_softmax = []
    for i in range(num_runs):
        res = recommend_related(
            source_id=source_topic_id,
            model=model,
            all_topics=all_topics,
            topic_parents=topic_parents,
            behavior_agg=behavior_agg,
            global_defaults=global_defaults,
            features=features,
            behavior_cols=behavior_cols,
            behavior_map=behavior_map,
            transition_parent_prefs=transition_parent_prefs,
            top_k=top_k,
            diversity_method='softmax',
            temperature=0.08
        )
        rec_ids = res['recommended_topic_id'].tolist()
        results_softmax.append(rec_ids)
        print(f"Run {i+1:2d}: {rec_ids}")

    # Check for identical consecutive outputs
    unique_lists = len(set(tuple(r) for r in results_softmax))
    all_unique_items = len(set(item for r in results_softmax for item in r))
    
    print("\n--- RESULTS ANALYSIS ---")
    print(f"Total Unique Recommendation Lists: {unique_lists} / {num_runs}")
    print(f"Total Unique Topic IDs Recommended across runs: {all_unique_items}")

    print("\n" + "=" * 70)
    print("TEST 2: COMPARING DIVERSITY METHODS (baseline vs softmax vs mmr)")
    print("=" * 70)

    for method in ['baseline', 'softmax', 'mmr']:
        res = recommend_related(
            source_id=source_topic_id,
            model=model,
            all_topics=all_topics,
            topic_parents=topic_parents,
            behavior_agg=behavior_agg,
            global_defaults=global_defaults,
            features=features,
            behavior_cols=behavior_cols,
            behavior_map=behavior_map,
            transition_parent_prefs=transition_parent_prefs,
            top_k=top_k,
            diversity_method=method,
            temperature=0.08
        )
        rec_ids = res['recommended_topic_id'].tolist()
        print(f"Method [{method:<8}]: {rec_ids}")

    print("\n>> Diversity test complete!")

if __name__ == '__main__':
    run_tests()
