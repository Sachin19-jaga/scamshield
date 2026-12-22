"""Build the scam-pattern graph from seed + real data and save it to models/scam_graph.json.

Also checks, with templates held out, how often the graph names the right scam
type for scam messages (top-1 and top-2 accuracy) and saves that to reports/.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import pandas as pd
from sklearn.model_selection import GroupKFold

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from scamshield.graph import SCAM_TYPES, build, explain, tactics_of  # noqa: E402
from scripts.train_baseline import load_real  # noqa: E402


def main() -> None:
    seed = pd.read_csv(ROOT / "data" / "processed" / "seed.csv", encoding="utf-8")
    real = load_real(ROOT / "data" / "real")
    data = pd.concat([seed, real], ignore_index=True) if len(real) else seed

    scams = data[(data["label"] == "scam") & data["category"].isin(SCAM_TYPES)].reset_index(drop=True)
    top1 = top2 = none = 0
    for train_idx, test_idx in GroupKFold(n_splits=5).split(scams, groups=scams["template_id"]):
        graph = build(scams.iloc[train_idx])
        for i in test_idx:
            ranked = [r["type"] for r in explain(graph, tactics_of(scams.at[i, "text"]))]
            top1 += bool(ranked) and ranked[0] == scams.at[i, "category"]
            top2 += scams.at[i, "category"] in ranked
            none += not ranked
    n = len(scams)
    report = {"scam_messages": n, "top1_accuracy": round(top1 / n, 4), "top2_accuracy": round(top2 / n, 4),
              "no_type_named": round(none / n, 4),
              "note": "templates held out; synthetic data only unless data/real/ has messages"}

    graph = build(data)
    (ROOT / "models").mkdir(exist_ok=True)
    (ROOT / "models" / "scam_graph.json").write_text(json.dumps(graph, ensure_ascii=False, indent=1), encoding="utf-8")
    (ROOT / "reports" / "graph_metrics.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"Graph: {len(graph['types'])} scam types, {len(graph['tactics'])} tactics, {len(graph['edges'])} edges")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
