"""Write the synthetic seed dataset to data/processed/seed.csv."""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from scamshield.seedgen import generate  # noqa: E402


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--per-template", type=int, default=30)
    parser.add_argument("--out", default=str(ROOT / "data" / "processed" / "seed.csv"))
    args = parser.parse_args()

    df = pd.DataFrame(generate(per_template=args.per_template))
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    df.to_csv(args.out, index=False, encoding="utf-8")
    print(f"Wrote {len(df)} rows to {args.out}")
    print(df.groupby(["label", "lang"]).size().unstack(fill_value=0))


if __name__ == "__main__":
    main()
