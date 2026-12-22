"""Train and evaluate the baseline classifier.

1. Cross-validates on all data with whole templates held out.
2. If real messages exist in data/real/*.csv, 30% of them are held out as the test set
   (scamshield.model.real_holdout_split). It reports a model trained without real data
   ("before") and one trained with the other 70% ("after"). Only these are real numbers.
   Generated messages in data/generated/*.csv (written by an AI assistant) are used
   for training only, never as test data.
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


def load_real(folder: Path, prefix: str = "real") -> pd.DataFrame:
    frames = []
    for path in sorted(folder.glob("*.csv")):
        df = pd.read_csv(path, encoding="utf-8")
        missing = [c for c in REQUIRED if c not in df.columns]
        if missing:
            raise SystemExit(f"{path.name} is missing columns {missing}")
        df["category"] = df.get("category", pd.Series(["unknown"] * len(df))).fillna("unknown")
        df["source"] = df.get("source", pd.Series(["real"] * len(df))).fillna("real")
        # Each real message is its own group: it has no template siblings.
        df["template_id"] = [f"{prefix}_{path.stem}_{i}" for i in range(len(df))]
        frames.append(df)
    return pd.concat(frames, ignore_index=True) if frames else pd.DataFrame()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seed-data", default=str(ROOT / "data" / "processed" / "seed.csv"))
    parser.add_argument("--real-dir", default=str(ROOT / "data" / "real"))
    parser.add_argument("--generated-dir", default=str(ROOT / "data" / "generated"))
    parser.add_argument("--model-out", default=str(ROOT / "models" / "baseline.joblib"))
    parser.add_argument("--report-out", default=str(ROOT / "reports" / "baseline_metrics.json"))
    args = parser.parse_args()

    seed = pd.read_csv(args.seed_data, encoding="utf-8")
    gen = load_real(Path(args.generated_dir), prefix="gen")
    if len(gen):
        seed = pd.concat([seed, gen], ignore_index=True)  # training-only data
    real = load_real(Path(args.real_dir))
    data = pd.concat([seed, real], ignore_index=True) if len(real) else seed
    bad = set(data["label"]) - {"scam", "safe"}
    if bad:
        raise SystemExit(f"Unknown labels {bad}: use 'scam' or 'safe'")

    print(f"Data: {len(seed)} synthetic/generated ({len(gen)} generated) + {len(real)} real messages")
    report = {"cv_held_out_templates": m.cross_validate(data)}

    if len(real) and real["label"].nunique() == 2:
        # Accuracy is measured ONLY on held-out real messages (same split as the Colab notebook).
        real_train, real_test = m.real_holdout_split(real)
        truth = (real_test["label"] == "scam").astype(int).to_numpy()
        langs = real_test["lang"].to_numpy()

        def on_real_test(pipe) -> dict:
            preds = pipe.predict(real_test["text"].tolist())
            out = m._scores(truth, preds)
            out["per_language_f1"] = {
                lang: round(float(m.f1_score(truth[langs == lang], preds[langs == lang], zero_division=0)), 3)
                for lang in ("en", "ta", "tanglish") if (langs == lang).any()
            }
            out["test_messages"] = {"scam": int(truth.sum()), "safe": int(len(truth) - truth.sum())}
            return out

        report["real_test_before"] = on_real_test(m.train(seed))
        report["real_test_after"] = on_real_test(m.train(pd.concat([seed, real_train], ignore_index=True)))
        report["real_split"] = {"train": len(real_train), "test": len(real_test)}
    else:
        report["real_test_before"] = "no real messages yet: add CSVs to data/real/"

    pipe = m.train(data)
    Path(args.model_out).parent.mkdir(parents=True, exist_ok=True)
    m.save(pipe, args.model_out)
    Path(args.report_out).parent.mkdir(parents=True, exist_ok=True)
    Path(args.report_out).write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")

    print(json.dumps(report, indent=2, ensure_ascii=False))
    print(f"\nModel saved to {args.model_out}\nReport saved to {args.report_out}")


if __name__ == "__main__":
    main()
