"""Baseline scam classifier: character + word TF-IDF features with logistic regression.

Character n-grams work across Tamil script, Tanglish spelling variation and English
in one model. This baseline is the bar the fine-tuned MuRIL/IndicBERT model must beat.
"""
from __future__ import annotations

from collections import defaultdict

import joblib
import numpy as np
import pandas as pd
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import confusion_matrix, f1_score, precision_score, recall_score
from sklearn.model_selection import StratifiedGroupKFold
from sklearn.pipeline import FeatureUnion, Pipeline
from sklearn.preprocessing import FunctionTransformer

from .normalize import normalize_batch

# Python's \w excludes Tamil vowel signs (ா ு ் …), which cuts Tamil words into pieces.
# Adding the whole Tamil block keeps words intact. The Dart port uses the same rule.
TOKEN_PATTERN = r"(?u)<\w+>|[\w\u0B80-\u0BFF]{2,}"


def build_pipeline() -> Pipeline:
    return Pipeline([
        ("norm", FunctionTransformer(normalize_batch)),
        ("features", FeatureUnion([
            ("char", TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 5), min_df=2, sublinear_tf=True)),
            ("word", TfidfVectorizer(analyzer="word", ngram_range=(1, 2), min_df=1, sublinear_tf=True,
                                     token_pattern=TOKEN_PATTERN)),
        ])),
        ("clf", LogisticRegression(C=4.0, max_iter=3000, class_weight="balanced")),
    ])


def _scores(y_true, y_pred) -> dict:
    return {
        "n": int(len(y_true)),
        "precision": round(float(precision_score(y_true, y_pred, zero_division=0)), 4),
        "recall": round(float(recall_score(y_true, y_pred, zero_division=0)), 4),
        "f1": round(float(f1_score(y_true, y_pred, zero_division=0)), 4),
    }


def cross_validate(df: pd.DataFrame, n_splits: int = 5, seed: int = 42) -> dict:
    """Out-of-fold evaluation where whole templates are held out together.

    Grouping by template_id means a test message is never just a re-filled copy of
    a training message, which would make the scores meaninglessly high.
    """
    X, y = df["text"].tolist(), (df["label"] == "scam").astype(int).to_numpy()
    groups = df["template_id"].to_numpy()
    from .analyzer import analyze  # local import: analyzer does not depend on this module

    oof = np.zeros(len(df), dtype=int)
    sys_flag = np.zeros(len(df), dtype=int)   # full system says "suspicious" or "scam"
    sys_scam = np.zeros(len(df), dtype=int)   # full system says "scam"
    cv = StratifiedGroupKFold(n_splits=n_splits, shuffle=True, random_state=seed)
    for train_idx, test_idx in cv.split(X, y, groups):
        pipe = build_pipeline().fit([X[i] for i in train_idx], y[train_idx])
        oof[test_idx] = pipe.predict([X[i] for i in test_idx])
        for i in test_idx:
            verdict = analyze(X[i], pipe)["verdict"]
            sys_flag[i] = verdict != "safe"
            sys_scam[i] = verdict == "scam"

    report = {"overall": _scores(y, oof),
              "system_flagged_suspicious_or_scam": _scores(y, sys_flag),
              "system_verdict_scam": _scores(y, sys_scam),
              "by_language": {}, "missed_scam_categories": {}, "false_alarm_categories": {}}
    tn, fp, fn, tp = confusion_matrix(y, oof, labels=[0, 1]).ravel()
    report["overall"]["confusion"] = {"tn": int(tn), "fp": int(fp), "fn": int(fn), "tp": int(tp)}
    for lang, idx in df.groupby("lang").indices.items():
        report["by_language"][lang] = _scores(y[idx], oof[idx])

    per_cat = defaultdict(lambda: [0, 0])
    for cat, truth, pred in zip(df["category"], y, oof):
        if truth != pred:
            per_cat[(truth, cat)][0] += 1
        per_cat[(truth, cat)][1] += 1
    for (truth, cat), (wrong, total) in sorted(per_cat.items()):
        if wrong:
            key = "missed_scam_categories" if truth == 1 else "false_alarm_categories"
            report[key][cat] = f"{wrong}/{total}"
    return report


def train(df: pd.DataFrame) -> Pipeline:
    return build_pipeline().fit(df["text"].tolist(), (df["label"] == "scam").astype(int).to_numpy())


def save(pipe: Pipeline, path) -> None:
    joblib.dump(pipe, path)


def load(path) -> Pipeline:
    return joblib.load(path)


def real_holdout_split(real: pd.DataFrame, test_frac: float = 0.3, seed: int = 42):
    """Split real messages into (train, test), stratified by label and language.

    The test part is the only data used to report accuracy: it never trains a model.
    Same seed everywhere (local trainer and Colab notebook), so every model is scored
    on exactly the same real messages.
    """
    rng = np.random.default_rng(seed)
    test_idx = []
    for _, group in real.groupby(["label", "lang"], sort=True):
        idx = group.index.to_numpy().copy()
        rng.shuffle(idx)
        n_test = int(round(len(idx) * test_frac))
        test_idx.extend(idx[:n_test].tolist())
    test_mask = real.index.isin(test_idx)
    return real[~test_mask].reset_index(drop=True), real[test_mask].reset_index(drop=True)
