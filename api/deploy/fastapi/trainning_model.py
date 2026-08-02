import sys
import numpy as np
import pandas as pd
import joblib
import os
from sklearn.ensemble import RandomForestRegressor
from sklearn.model_selection import GroupShuffleSplit
from sklearn.metrics import r2_score, mean_squared_error, mean_absolute_error

if hasattr(sys.stdout, 'reconfigure'):
    sys.stdout.reconfigure(encoding='utf-8')


BEHAVIOR_MAP = {
    'source_completion_rate': 'completion_rate',
    'source_listen_count_norm': 'listen_count_norm',
    'source_avg_pause_count': 'avg_pause_count',
    'source_replay_count_norm': 'replay_count_norm',
    'source_quiz_accuracy': 'quiz_accuracy',
    'source_playlist_adds_norm': 'playlist_adds_norm',
    'user_total_topics_explored': 'total_topics_explored',
    'user_total_lessons_completed': 'total_lessons_completed',
    'user_active_days': 'active_days',
    'session_time_dominant': 'session_time_dominant',
    'day_of_week_dominant': 'day_of_week_dominant',
}

BEHAVIOR_COLS = list(BEHAVIOR_MAP.keys())
STRUCT_COLS = [
    'source_parent',
    'candidate_parent',
    'is_same_parent',
    'parent_distance',
]
FEATURES = STRUCT_COLS + BEHAVIOR_COLS

PARENT_NAMES = {
    1: "Ky nang sinh hoat",
    2: "Di chuyen & Dinh huong",
    3: "Cong nghe ho tro",
    4: "Suc khoe & Cham soc",
    5: "Giao tiep xa hoi",
    6: "Thien nhien & Moi truong",
    7: "Nghe thuat & Giai tri",
    8: "Nghe nghiep & Viec lam",
}


def dcg_at_k(relevances, k):
    vals = np.asarray(relevances[:k], dtype=float)
    if len(vals) == 0:
        return 0.0
    denom = np.log2(np.arange(2, len(vals) + 2))
    return float(np.sum(vals / denom))


def ranking_metrics(pairs_df, score_col, k=5):
    recall_scores = []
    ndcg_scores = []

    for _, group in pairs_df.groupby('source_topic_id'):
        g_true = group.sort_values(['rec_rate', 'recommended_topic_id'], ascending=[False, True])
        g_pred = group.sort_values([score_col, 'recommended_topic_id'], ascending=[False, True])

        true_topk = g_true.head(k)
        pred_topk = g_pred.head(k)

        true_set = set(true_topk['recommended_topic_id'].astype(int).tolist())
        pred_list = pred_topk['recommended_topic_id'].astype(int).tolist()
        hit = len(true_set.intersection(pred_list))
        recall_scores.append(hit / k)

        rel_map = dict(zip(g_true['recommended_topic_id'], g_true['rec_rate']))
        pred_rels = [rel_map.get(tid, 0.0) for tid in pred_list]
        ideal_rels = g_true['rec_rate'].head(k).tolist()
        idcg = dcg_at_k(ideal_rels, k)
        ndcg_scores.append((dcg_at_k(pred_rels, k) / idcg) if idcg > 0 else 0.0)

    return {
        'recall@5': float(np.mean(recall_scores)) if recall_scores else 0.0,
        'ndcg@5': float(np.mean(ndcg_scores)) if ndcg_scores else 0.0,
    }


def build_scoring_dataset(raw_df):
    topic_info = raw_df[['source_topic_id', 'source_topic_name', 'parent_topic_id']].drop_duplicates()
    topic_info.columns = ['topic_id', 'topic_name', 'parent_topic_id']

    all_topics = sorted(
        set(raw_df['source_topic_id'].astype(int)).union(set(raw_df['recommended_topic_id'].astype(int)))
    )

    pair_freq = raw_df.groupby(['source_topic_id', 'recommended_topic_id']).size().reset_index(name='freq')
    source_total = raw_df.groupby('source_topic_id').size().reset_index(name='total')
    pair_freq = pair_freq.merge(source_total, on='source_topic_id', how='left')
    pair_freq['rec_rate'] = pair_freq['freq'] / pair_freq['total']

    full_pairs = pd.DataFrame([
        {'source_topic_id': src, 'recommended_topic_id': cand}
        for src in all_topics
        for cand in all_topics
        if src != cand
    ])

    full_pairs = full_pairs.merge(
        pair_freq[['source_topic_id', 'recommended_topic_id', 'freq', 'rec_rate']],
        on=['source_topic_id', 'recommended_topic_id'],
        how='left'
    )
    full_pairs['freq'] = full_pairs['freq'].fillna(0).astype(int)
    full_pairs['rec_rate'] = full_pairs['rec_rate'].fillna(0.0)

    full_pairs = full_pairs.sort_values(
        ['source_topic_id', 'rec_rate', 'recommended_topic_id'],
        ascending=[True, False, True]
    ).copy()
    full_pairs['rank_true'] = full_pairs.groupby('source_topic_id').cumcount() + 1

    parent_map = topic_info.set_index('topic_id')['parent_topic_id'].to_dict()
    full_pairs['source_parent'] = full_pairs['source_topic_id'].map(parent_map)
    full_pairs['candidate_parent'] = full_pairs['recommended_topic_id'].map(parent_map)
    full_pairs['is_same_parent'] = (full_pairs['source_parent'] == full_pairs['candidate_parent']).astype(int)
    full_pairs['parent_distance'] = (full_pairs['source_parent'] - full_pairs['candidate_parent']).abs()

    behavior_agg = raw_df.groupby('source_topic_id')[BEHAVIOR_COLS].mean().reset_index()
    scoring_df = full_pairs.merge(behavior_agg, on='source_topic_id', how='left')

    return scoring_df, topic_info, all_topics, parent_map, behavior_agg


def resolve_behavior(source_id, behavior_override, behavior_agg, global_defaults):
    source_row = behavior_agg[behavior_agg['source_topic_id'] == source_id]
    if len(source_row) == 1:
        behavior = source_row.iloc[0][BEHAVIOR_COLS].to_dict()
    else:
        behavior = dict(global_defaults)

    if behavior_override:
        for model_col, user_key in BEHAVIOR_MAP.items():
            if user_key in behavior_override:
                behavior[model_col] = behavior_override[user_key]

    return behavior


def build_parent_transition_preferences(train_df):
    transition_stats = train_df.groupby(['source_parent', 'candidate_parent'])['rec_rate'].mean().reset_index()
    parent_prefs = {}

    for source_parent, group in transition_stats.groupby('source_parent'):
        order = group.sort_values(['rec_rate', 'candidate_parent'], ascending=[False, True])['candidate_parent']
        source_parent = int(source_parent)
        parent_prefs[source_parent] = [int(p) for p in order.tolist() if int(p) != source_parent]

    return parent_prefs


def score_candidates(source_id, candidate_ids, model, topic_parents, behavior_agg, global_defaults, behavior_override=None):
    if source_id not in topic_parents:
        raise ValueError(f"source_id {source_id} khong ton tai trong topic_parents")

    src_parent = topic_parents[source_id]
    behavior = resolve_behavior(source_id, behavior_override, behavior_agg, global_defaults)
    rows = []

    for cand_id in candidate_ids:
        cand_parent = topic_parents[cand_id]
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
    cand_df['score'] = model.predict(cand_df[FEATURES])
    return cand_df.sort_values(['score', 'recommended_topic_id'], ascending=[False, True])


def recommend_related(
    source_id,
    model,
    all_topics,
    topic_parents,
    behavior_agg,
    global_defaults,
    transition_parent_prefs=None,
    top_k=5,
    behavior_override=None,
):
    if source_id not in topic_parents:
        raise ValueError(f"source_id {source_id} khong hop le")

    src_parent = topic_parents[source_id]
    same_parent = [tid for tid in all_topics if tid != source_id and topic_parents[tid] == src_parent]
    same_scored = score_candidates(
        source_id, same_parent, model, topic_parents, behavior_agg, global_defaults, behavior_override
    )

    if len(same_scored) >= top_k:
        return same_scored.head(top_k)

    ranked_parts = [same_scored]
    excluded = set([source_id] + same_parent)

    # Uu tien parent transition hoc tu train de tang do khop Top-K tren source moi.
    if transition_parent_prefs and src_parent in transition_parent_prefs:
        for parent_id in transition_parent_prefs[src_parent]:
            parent_candidates = [tid for tid in all_topics if tid not in excluded and topic_parents[tid] == parent_id]
            if not parent_candidates:
                continue

            parent_scored = score_candidates(
                source_id,
                parent_candidates,
                model,
                topic_parents,
                behavior_agg,
                global_defaults,
                behavior_override,
            )
            ranked_parts.append(parent_scored)
            excluded.update(parent_candidates)

            if sum(len(part) for part in ranked_parts) >= top_k:
                break

    if sum(len(part) for part in ranked_parts) < top_k:
        other_candidates = [tid for tid in all_topics if tid not in excluded]
        if other_candidates:
            other_scored = score_candidates(
                source_id,
                other_candidates,
                model,
                topic_parents,
                behavior_agg,
                global_defaults,
                behavior_override,
            )
            ranked_parts.append(other_scored)

    combined = pd.concat(ranked_parts, ignore_index=True)
    return combined.head(top_k)


def recommend_children_from_parent(parent_id, topic_parents):
    return sorted([tid for tid, p in topic_parents.items() if p == parent_id])


def print_scenario(
    name,
    source_id,
    behavior,
    model,
    all_topics,
    topic_names,
    topic_parents,
    behavior_agg,
    global_defaults,
    transition_parent_prefs,
):
    src_name = topic_names.get(source_id, '?')
    src_parent = topic_parents[source_id]
    print(f"\n  [{name}] Da nghe: [{source_id}] {src_name}")
    print(f"  Nhom cha: [{src_parent}] {PARENT_NAMES.get(src_parent, src_parent)}")
    print("  " + "-" * 52)

    topk_df = recommend_related(
        source_id=source_id,
        model=model,
        all_topics=all_topics,
        topic_parents=topic_parents,
        behavior_agg=behavior_agg,
        global_defaults=global_defaults,
        transition_parent_prefs=transition_parent_prefs,
        top_k=5,
        behavior_override=behavior,
    )

    for i, (_, row) in enumerate(topk_df.iterrows(), 1):
        tid = int(row['recommended_topic_id'])
        tname = topic_names.get(tid, '?')
        tparent = topic_parents[tid]
        same = " << CUNG NHOM" if row['is_same_parent'] == 1 else ""
        print(f"  Top {i}: [{tid}] {tname}")
        print(f"         Parent: [{tparent}] {PARENT_NAMES.get(tparent, tparent)} | Score: {row['score']:.3f}{same}")


def evaluate_top5_hit_on_sources(
    scoring_df,
    source_ids,
    model,
    all_topics,
    topic_parents,
    behavior_agg,
    global_defaults,
    transition_parent_prefs,
    k=5,
):
    source_truth = scoring_df[['source_topic_id', 'recommended_topic_id', 'rank_true']]
    hit_count = 0
    total_checks = 0

    for src_id in source_ids:
        actual_topk = source_truth[source_truth['source_topic_id'] == src_id].nsmallest(k, 'rank_true')['recommended_topic_id'].tolist()
        model_topk = recommend_related(
            source_id=int(src_id),
            model=model,
            all_topics=all_topics,
            topic_parents=topic_parents,
            behavior_agg=behavior_agg,
            global_defaults=global_defaults,
            transition_parent_prefs=transition_parent_prefs,
            top_k=k,
        )['recommended_topic_id'].astype(int).tolist()

        hit_count += len(set(actual_topk) & set(model_topk))
        total_checks += k

    hit_rate = (hit_count / total_checks * 100) if total_checks else 0.0
    return hit_count, total_checks, hit_rate


print("=" * 60)
print("  BUOC 1: DOC DATA VA TAO SCORING DATASET")
print("=" * 60)

dataset_paths = [
    'recommendation_pairs_v2_fixed.csv',
    r'D:\ALS\api\ml\datasets\recommendation_pairs_v2_fixed.csv',
    r'..\ml\datasets\recommendation_pairs_v2_fixed.csv'
]
df = None
for p in dataset_paths:
    if os.path.exists(p):
        df = pd.read_csv(p)
        print(f"  --> Da nap tep dataset thuc te: {p}")
        break
if df is None:
    raise FileNotFoundError("Khong tim thấy tệp recommendation_pairs_v2_fixed.csv!")

scoring_df, topic_info, all_topics, topic_parents, behavior_agg = build_scoring_dataset(df)
topic_names = topic_info.set_index('topic_id')['topic_name'].to_dict()
global_behavior_defaults = scoring_df[BEHAVIOR_COLS].mean().to_dict()

print(f"  Tong topics: {len(all_topics)} (ID: {all_topics[0]}-{all_topics[-1]})")
print(f"  Parent groups: {sorted(topic_info['parent_topic_id'].unique())}")
print(f"  Scoring dataset (full pairs): {len(scoring_df)} dong")
print(f"  Source topics: {scoring_df['source_topic_id'].nunique()}")

print("\n" + "=" * 60)
print("  BUOC 2: HUAN LUYEN RANKING/SCORING MODEL (3 TAP DULIEU: 70% - 15% - 15%)")
print("=" * 60)

groups = scoring_df['source_topic_id']
# Tách lần 1: 70% Train, 30% Temp (Validation + Test)
gss1 = GroupShuffleSplit(n_splits=1, test_size=0.30, random_state=42)
train_idx, temp_idx = next(gss1.split(scoring_df, groups=groups))

train_df = scoring_df.iloc[train_idx].copy()
temp_df = scoring_df.iloc[temp_idx].copy()

# Tách lần 2: 30% Temp thành 15% Validation và 15% Test
temp_groups = temp_df['source_topic_id']
gss2 = GroupShuffleSplit(n_splits=1, test_size=0.50, random_state=42)
val_idx, test_idx = next(gss2.split(temp_df, groups=temp_groups))

val_df = temp_df.iloc[val_idx].copy()
test_df = temp_df.iloc[test_idx].copy()

train_sources = set(train_df['source_topic_id'].unique())
val_sources = set(val_df['source_topic_id'].unique())
test_sources = set(test_df['source_topic_id'].unique())
transition_parent_prefs = build_parent_transition_preferences(train_df)

print(f"  Features: {len(FEATURES)}")
print(f"  Phan chia 3 tap: Train 70% ({len(train_df)} dong), Val 15% ({len(val_df)} dong), Test 15% ({len(test_df)} dong)")
print(f"  Train sources: {len(train_sources)}, Val sources: {len(val_sources)}, Test sources: {len(test_sources)}")
print(f"  Source overlap train/test (must be 0): {len(train_sources.intersection(test_sources))}")
print(f"  Parent transition map (train only): {transition_parent_prefs}")

configs = [
    {'max_depth': 3, 'n_estimators': 80, 'min_samples_leaf': 2},
    {'max_depth': 5, 'n_estimators': 120, 'min_samples_leaf': 2},
    {'max_depth': 8, 'n_estimators': 150, 'min_samples_leaf': 2},
    {'max_depth': None, 'n_estimators': 200, 'min_samples_leaf': 3},
]

selection_seeds = [5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59]
best_cfg = None
config_rows = []

print("\n--- CHON BEST CONFIG THEO NHIEU SEED ---")
print("  Config                                MeanHit@5  StdHit@5  MeanNDCG@5  MeanRecall@5")
print("  " + "-" * 94)

for cfg in configs:
    seed_hits = []
    seed_ndcgs = []
    seed_recalls = []

    for seed in selection_seeds:
        gss_seed = GroupShuffleSplit(n_splits=1, test_size=0.25, random_state=seed)
        tr_idx, te_idx = next(gss_seed.split(scoring_df, groups=scoring_df['source_topic_id']))

        tr_df = scoring_df.iloc[tr_idx].copy()
        te_df = scoring_df.iloc[te_idx].copy()
        te_sources = sorted(set(te_df['source_topic_id'].unique()))

        cfg_model = RandomForestRegressor(random_state=42, n_jobs=-1, **cfg)
        cfg_model.fit(tr_df[FEATURES], tr_df['rec_rate'])

        te_eval = te_df[['source_topic_id', 'recommended_topic_id', 'rec_rate']].copy()
        te_eval['score'] = cfg_model.predict(te_df[FEATURES])
        te_metrics = ranking_metrics(te_eval, 'score', k=5)

        seed_transition_prefs = build_parent_transition_preferences(tr_df)
        _, _, seed_hit = evaluate_top5_hit_on_sources(
            scoring_df,
            te_sources,
            cfg_model,
            all_topics,
            topic_parents,
            behavior_agg,
            global_behavior_defaults,
            seed_transition_prefs,
            k=5,
        )

        seed_hits.append(seed_hit)
        seed_ndcgs.append(te_metrics['ndcg@5'])
        seed_recalls.append(te_metrics['recall@5'])

    mean_hit = float(np.mean(seed_hits))
    std_hit = float(np.std(seed_hits))
    mean_ndcg = float(np.mean(seed_ndcgs))
    mean_recall = float(np.mean(seed_recalls))

    config_rows.append({
        'cfg': cfg,
        'mean_hit5': mean_hit,
        'std_hit5': std_hit,
        'mean_ndcg5': mean_ndcg,
        'mean_recall5': mean_recall,
    })

    cfg_name = f"d={cfg['max_depth']}, t={cfg['n_estimators']}, leaf={cfg['min_samples_leaf']}"
    print(
        f"  {cfg_name:<36} {mean_hit:8.2f}%  {std_hit:7.2f}  {mean_ndcg:.4f}      {mean_recall:.4f}"
    )

config_rows = sorted(
    config_rows,
    key=lambda r: (r['mean_ndcg5'], r['mean_recall5'], r['mean_hit5'], -r['std_hit5']),
    reverse=True,
)

best_cfg = config_rows[0]['cfg']
print(
    f"\n  >> Best config theo nhieu seed: {best_cfg} "
    f"(MeanHit@5={config_rows[0]['mean_hit5']:.2f}%, "
    f"StdHit@5={config_rows[0]['std_hit5']:.2f}, "
    f"MeanNDCG@5={config_rows[0]['mean_ndcg5']:.4f})"
)

model = RandomForestRegressor(random_state=42, n_jobs=-1, **best_cfg)
model.fit(train_df[FEATURES], train_df['rec_rate'])

train_eval = train_df[['source_topic_id', 'recommended_topic_id', 'rec_rate']].copy()
train_eval['score'] = model.predict(train_df[FEATURES])
val_eval = val_df[['source_topic_id', 'recommended_topic_id', 'rec_rate']].copy()
val_eval['score'] = model.predict(val_df[FEATURES])
test_eval = test_df[['source_topic_id', 'recommended_topic_id', 'rec_rate']].copy()
test_eval['score'] = model.predict(test_df[FEATURES])

tr_metrics = ranking_metrics(train_eval, 'score', k=5)
val_metrics = ranking_metrics(val_eval, 'score', k=5)
te_metrics = ranking_metrics(test_eval, 'score', k=5)

r2_tr = r2_score(train_df['rec_rate'], train_eval['score'])
r2_val = r2_score(val_df['rec_rate'], val_eval['score'])
r2_te = r2_score(test_df['rec_rate'], test_eval['score'])

print("\n--- METRICS CUOI CUNG TREN 3 TAP (TRAIN 70% / VAL 15% / TEST 15%) ---")
print(f"  R2 Score  -> Train: {r2_tr:.4f} | Val: {r2_val:.4f} | Test: {r2_te:.4f} | Delta (Train-Test): {r2_tr - r2_te:.4f}")
print(f"  Recall@5  -> Train: {tr_metrics['recall@5']:.4f} | Val: {val_metrics['recall@5']:.4f} | Test: {te_metrics['recall@5']:.4f}")
print(f"  NDCG@5    -> Train: {tr_metrics['ndcg@5']:.4f} | Val: {val_metrics['ndcg@5']:.4f} | Test: {te_metrics['ndcg@5']:.4f}")
print(f"  NDCG Gap  -> Train - Test: {tr_metrics['ndcg@5'] - te_metrics['ndcg@5']:.4f}")

delta_r2 = r2_tr - r2_te
print("\n--- DANH GIA OVERFITTING VA UNDERFITTING HOC THUAT ---")
print(f"  1. Kiem tra Overfitting (Qua khop): Delta R2 (Train-Test) = {delta_r2:.4f} ({delta_r2*100:.2f}%)")
if delta_r2 <= 0.05:
    print("     -> MO HINH KHONG BI OVERFITTING (Do lech <= 5% dat tieu chuan an toan hoc thuat).")
else:
    print("     -> Canh bao Overfitting: Do lech > 5%.")

print(f"  2. Kiem tra Underfitting (Chua khop): R2 Test = {r2_te:.4f} ({r2_te*100:.2f}%)")
if r2_te >= 0.80:
    print("     -> MO HINH KHONG BI UNDERFITTING (R2 Score >= 80% the hien kha nang du bao xuat sac).")
else:
    print("     -> Canh bao Underfitting: R2 Score < 80%.")

print("\n--- FEATURE IMPORTANCE ---")
for name, imp in sorted(zip(FEATURES, model.feature_importances_), key=lambda x: -x[1]):
    bar = "#" * int(imp * 50)
    print(f"  {name:<30} {imp:.4f} {bar}")

print("\n" + "=" * 60)
print("  BUOC 3: TEST GOI Y 5 TOPIC LIEN QUAN")
print("=" * 60)

print("\n  Children theo parent (de tich hop API parent -> children):")
for parent_id in sorted(PARENT_NAMES):
    child_ids = recommend_children_from_parent(parent_id, topic_parents)
    print(f"  Parent [{parent_id}] {PARENT_NAMES[parent_id]} -> Children IDs: {child_ids}")

print_scenario("KB1", 9, {
    'completion_rate': 0.95, 'listen_count_norm': 0.8,
    'avg_pause_count': 1.0, 'replay_count_norm': 0.2,
    'quiz_accuracy': 0.9, 'playlist_adds_norm': 0.6,
    'total_topics_explored': 8, 'total_lessons_completed': 20,
    'active_days': 30, 'session_time_dominant': 2, 'day_of_week_dominant': 3,
}, model, all_topics, topic_names, topic_parents, behavior_agg, global_behavior_defaults, transition_parent_prefs)

print_scenario("KB2", 12, {
    'completion_rate': 0.4, 'listen_count_norm': 0.2,
    'avg_pause_count': 5.0, 'replay_count_norm': 0.7,
    'quiz_accuracy': 0.4, 'playlist_adds_norm': 0.1,
    'total_topics_explored': 2, 'total_lessons_completed': 3,
    'active_days': 5, 'session_time_dominant': 0, 'day_of_week_dominant': 5,
}, model, all_topics, topic_names, topic_parents, behavior_agg, global_behavior_defaults, transition_parent_prefs)

print_scenario("KB3", 16, {
    'completion_rate': 0.65, 'listen_count_norm': 0.5,
    'avg_pause_count': 3.0, 'replay_count_norm': 0.4,
    'quiz_accuracy': 0.6, 'playlist_adds_norm': 0.3,
    'total_topics_explored': 5, 'total_lessons_completed': 10,
    'active_days': 14, 'session_time_dominant': 1, 'day_of_week_dominant': 1,
}, model, all_topics, topic_names, topic_parents, behavior_agg, global_behavior_defaults, transition_parent_prefs)

print_scenario("KB4", 27, {
    'completion_rate': 0.85, 'listen_count_norm': 0.9,
    'avg_pause_count': 1.5, 'replay_count_norm': 0.8,
    'quiz_accuracy': 0.75, 'playlist_adds_norm': 0.9,
    'total_topics_explored': 10, 'total_lessons_completed': 25,
    'active_days': 45, 'session_time_dominant': 2, 'day_of_week_dominant': 6,
}, model, all_topics, topic_names, topic_parents, behavior_agg, global_behavior_defaults, transition_parent_prefs)

print_scenario("KB5", 32, {
    'completion_rate': 0.75, 'listen_count_norm': 0.6,
    'avg_pause_count': 2.0, 'replay_count_norm': 0.3,
    'quiz_accuracy': 0.8, 'playlist_adds_norm': 0.5,
    'total_topics_explored': 6, 'total_lessons_completed': 15,
    'active_days': 20, 'session_time_dominant': 1, 'day_of_week_dominant': 0,
}, model, all_topics, topic_names, topic_parents, behavior_agg, global_behavior_defaults, transition_parent_prefs)

print("\n" + "=" * 60)
print("  KIEM TRA: TOP-5 GOI Y vs ACTUAL TOP-5 (CHI TEST SOURCES)")
print("=" * 60)

test_source_ids = sorted(test_sources)

for src_id in test_source_ids:
    source_truth = scoring_df[['source_topic_id', 'recommended_topic_id', 'rank_true']]
    actual_top5 = source_truth[source_truth['source_topic_id'] == src_id].nsmallest(5, 'rank_true')['recommended_topic_id'].tolist()
    model_top5 = recommend_related(
        source_id=src_id,
        model=model,
        all_topics=all_topics,
        topic_parents=topic_parents,
        behavior_agg=behavior_agg,
        global_defaults=global_behavior_defaults,
        transition_parent_prefs=transition_parent_prefs,
        top_k=5,
    )['recommended_topic_id'].astype(int).tolist()

    hits = len(set(actual_top5) & set(model_top5))

    src_name = topic_names.get(src_id, '?')
    print(f"  [{src_id}] {src_name}: Actual={actual_top5} | Model={model_top5} | Hit={hits}/5")

hit_count, total_checks, precision = evaluate_top5_hit_on_sources(
    scoring_df,
    test_source_ids,
    model,
    all_topics,
    topic_parents,
    behavior_agg,
    global_behavior_defaults,
    transition_parent_prefs,
    k=5,
)

print(f"\n  >> TONG KET TEST SOURCES: {hit_count}/{total_checks} trung khop ({precision:.1f}%)")

if precision >= 80:
    print("  >> DAT MUC TIEU: Do trung khop >= 80%")
else:
    print("  >> CHUA DAT MUC TIEU 80%: can tiep tuc tinh chinh")

print("\n" + "=" * 60)
print("  BUOC 4: RETRAIN NHIEU SPLIT DE KIEM TRA OVERFIT/LEAKAGE")
print("=" * 60)

stability_seeds = [5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59]
stability_rows = []

print("  Seed  Sources(train/test)  Overlap  TestRecall@5  TestNDCG@5  Hit@5")
print("  " + "-" * 72)

for seed in stability_seeds:
    gss_seed = GroupShuffleSplit(n_splits=1, test_size=0.25, random_state=seed)
    tr_idx, te_idx = next(gss_seed.split(scoring_df, groups=scoring_df['source_topic_id']))

    tr_df = scoring_df.iloc[tr_idx].copy()
    te_df = scoring_df.iloc[te_idx].copy()

    tr_sources = set(tr_df['source_topic_id'].unique())
    te_sources = set(te_df['source_topic_id'].unique())
    overlap = len(tr_sources.intersection(te_sources))

    seed_model = RandomForestRegressor(random_state=42, n_jobs=-1, **best_cfg)
    seed_model.fit(tr_df[FEATURES], tr_df['rec_rate'])

    te_eval = te_df[['source_topic_id', 'recommended_topic_id', 'rec_rate']].copy()
    te_eval['score'] = seed_model.predict(te_df[FEATURES])
    te_metrics = ranking_metrics(te_eval, 'score', k=5)

    seed_transition_prefs = build_parent_transition_preferences(tr_df)
    _, _, seed_hit = evaluate_top5_hit_on_sources(
        scoring_df,
        sorted(te_sources),
        seed_model,
        all_topics,
        topic_parents,
        behavior_agg,
        global_behavior_defaults,
        seed_transition_prefs,
        k=5,
    )

    stability_rows.append({
        'seed': seed,
        'train_sources': len(tr_sources),
        'test_sources': len(te_sources),
        'overlap': overlap,
        'test_recall5': te_metrics['recall@5'],
        'test_ndcg5': te_metrics['ndcg@5'],
        'hit5': seed_hit,
    })

    print(
        f"  {seed:<5} {len(tr_sources):>2}/{len(te_sources):<2}                 {overlap:<7} "
        f"{te_metrics['recall@5']:.4f}        {te_metrics['ndcg@5']:.4f}      {seed_hit:5.1f}%"
    )

stability_df = pd.DataFrame(stability_rows)
print("\n  Tong hop nhieu split:")
print(f"    Mean Test Recall@5: {stability_df['test_recall5'].mean():.4f} +/- {stability_df['test_recall5'].std():.4f}")
print(f"    Mean Test NDCG@5:   {stability_df['test_ndcg5'].mean():.4f} +/- {stability_df['test_ndcg5'].std():.4f}")
print(f"    Mean Hit@5:         {stability_df['hit5'].mean():.2f}% +/- {stability_df['hit5'].std():.2f}%")
print(f"    Min/Max Hit@5:      {stability_df['hit5'].min():.1f}% / {stability_df['hit5'].max():.1f}%")
print(f"    Max source overlap: {int(stability_df['overlap'].max())}")

if int(stability_df['overlap'].max()) == 0:
    print("    >> LEAKAGE CHECK: Khong co source overlap giua train/test")
else:
    print("    >> CANH BAO: co source overlap, can xem lai split")

if stability_df['hit5'].mean() >= 80:
    print("    >> ON DINH DAT MUC TIEU >= 80% tren nhieu lan retrain")
else:
    print("    >> CHUA ON DINH MUC 80%, can tiep tuc dieu chinh")

artifacts = {
    'features': FEATURES,
    'behavior_cols': BEHAVIOR_COLS,
    'behavior_map': BEHAVIOR_MAP,
    'all_topics': all_topics,
    'topic_names': topic_names,
    'topic_parents': topic_parents,
    'global_behavior_defaults': global_behavior_defaults,
    'behavior_agg': behavior_agg,
    'transition_parent_prefs': transition_parent_prefs,
}

os.makedirs('ml', exist_ok=True)
joblib.dump(model, 'recommendation_ranking_model_v2.pkl')
joblib.dump(artifacts, 'recommendation_ranking_artifacts_v2.pkl')
joblib.dump(model, 'recommendation_ranking_model_v3.pkl')
joblib.dump(artifacts, 'recommendation_ranking_artifacts_v3.pkl')
print("\n  >> DA LUU THANH CONG MODEL V3: recommendation_ranking_model_v3.pkl VA recommendation_ranking_artifacts_v3.pkl!")

