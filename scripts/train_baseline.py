"""Train and evaluate the baseline classifier.

1. Cross-validates on all data with whole templates held out.
2. If real messages exist in data/real/*.csv, it also trains on synthetic data only
   and tests on the real messages. That number is the one to trust and report.
3. Trains the final model on everything and saves it to models/baseline.joblib.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from scamshield import model as m  # noqa: E402

REQUIRED = ["text", "label", "lang"]


def load_real(folder: Path) -> pd.DataFrame:
    frames = []
    for path in sorted(folder.glob("*.csv")):
        df = pd.read_csv(path, encoding="utf-8")
        missing = [c for c in REQUIRED if c not in df.columns]
        if missing:
            raise SystemExit(f"{path.name} is missing columns {missing}")
        df["category"] = df.get("category", pd.Series(["unknown"] * len(df))).fillna("unknown")
        df["source"] = df.get("source", pd.Series(["real"] * len(df))).fillna("real")
        # Each real message is its own group: it has no template siblings.
        df["template_id"] = [f"real_{path.stem}_{i}" for i in range(len(df))]
        frames.append(df)
    return pd.concat(frames, ignore_index=True) if frames else pd.DataFrame()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seed-data", default=str(ROOT / "data" / "processed" / "seed.csv"))
    parser.add_argument("--real-dir", default=str(ROOT / "data" / "real"))
    parser.add_argument("--model-out", default=str(ROOT / "models" / "baseline.joblib"))
    parser.add_argument("--report-out", default=str(ROOT / "reports" / "baseline_metrics.json"))
    args = parser.parse_args()

    seed = pd.read_csv(args.seed_data, encoding="utf-8")
    real = load_real(Path(args.real_dir))
    data = pd.concat([seed, real], ignore_index=True) if len(real) else seed
    bad = set(data["label"]) - {"scam", "safe"}
    if bad:
        raise SystemExit(f"Unknown labels {bad}: use 'scam' or 'safe'")

    print(f"Data: {len(seed)} synthetic + {len(real)} real messages")
    report = {"cv_held_out_templates": m.cross_validate(data)}

    if len(real) and real["label"].nunique() == 2:
        synth_only = m.train(seed)
        preds = synth_only.predict(real["text"].tolist())
        truth = (real["label"] == "scam").astype(int).to_numpy()
        report["synthetic_trained_on_real"] = m._scores(truth, preds)
    else:
        report["synthetic_trained_on_real"] = "no real messages yet: add CSVs to data/real/"

    pipe = m.train(data)
    Path(args.model_out).parent.mkdir(parents=True, exist_ok=True)
    m.save(pipe, args.model_out)
    Path(args.report_out).parent.mkdir(parents=True, exist_ok=True)
    Path(args.report_out).write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")

    print(json.dumps(report, indent=2, ensure_ascii=False))
    print(f"\nModel saved to {args.model_out}\nReport saved to {args.report_out}")


if __name__ == "__main__":
    main()
