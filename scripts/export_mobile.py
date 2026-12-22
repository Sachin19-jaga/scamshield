"""Export the trained baseline, rules and link lists for the Flutter app.

Writes to mobile/assets/:
  model.json   TF-IDF vocabularies (idf + weight per term) and the intercept
  rules.json   scam-tactic rules (regex patterns + Tamil/English explanations)
  links.json   official domains, brand words, shorteners, etc.
  golden.json  messages with Python's exact outputs; the Dart tests must reproduce them

Python stays the single source of truth: edit rules or lists there, then re-run this script.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from scamshield import analyzer, links, model as m  # noqa: E402
from scamshield import normalize as nz  # noqa: E402
from scamshield.normalize import detect_language, normalize  # noqa: E402
from scamshield.rules import RULES, match_rules  # noqa: E402
from scamshield.graph import explain, tactics_of  # noqa: E402

OUT = ROOT / "mobile" / "assets"

EXTRA_GOLDEN = [
    "Your SBI account will be blocked today. Update KYC now: http://sbi-kyc-update.xyz 🙏",
    "அன்புள்ள வாடிக்கையாளரே, உங்கள் SBI கணக்கு இன்று முடக்கப்படும். உடனே புதுப்பிக்கவும்: http://onlinesbl-kyc.top/a",
    "உங்கள் OTP 591024. இதை யாருடனும் பகிர வேண்டாம். - SBI",
    "Machan naalaiku movie ku poalama? 6 manikku theatre la meet pannalam",
    "To receive Rs.5,000 refund enter your UPI PIN. Ref 123456789012",
    "Hi Amma this is my new number, send Rs.2000 to help99@ybl urgently",
    "Track your order: https://www.amazon.in/gp/your-orders/abc and bit.ly/x1y2z3",
    "Pay at http://192.168.4.20/pay or https://hdfcbamk.com/login now!!",
    "Rs.500 debited from A/c XX1234 on 12-01-2027. Not you? Call 1800-425-3800 to block.",
    "Video call cut pannatheenga, family kitta sollatheenga. Naanga cyber crime police.",
    "Meeting at 9.30 PM, Dr. Meena said bring reports. A/c details later.",
    "   lots   of    spaces\tand\nnew lines   ",
    "Earn ₹3000 daily from home!! WhatsApp +91 9876543210",
    "Café résumé naïve — accents and emoji 😀👍 test",
    # Call Guard: speech-recognizer style text (no punctuation)
    "sir this is from mumbai police your aadhaar is linked to money laundering do not disconnect the call",
    "please install anydesk and share screen then transfer the money to rbi verification account",
    "நாங்கள் சைபர் கிரைம் காவல்துறை உங்கள் ஆதார் பண மோசடி வழக்கில் தவறாக பயன்படுத்தப்பட்டுள்ளது அழைப்பை துண்டிக்க வேண்டாம்",
    "hello amma i will reach home by seven do you need anything from the shop",
    "சோ நான் நான் போலீஸ் பேசுறேன் உங்க பேர்ல போதை பொருள் பார்சல் வந்திருக்கு இந்த பத்தி யாருகிட்டயும் சொல்லாதீங்க என்னோட அக்கவுண்ட்ல மட்டும் பணம் அனுப்புறீங்களா",
    "போனை வைக்காதீங்க எனி டெஸ்க் இன்ஸ்டால் பண்ணி பணத்தை பாதுகாப்பான அக்கவுண்ட்க்கு அனுப்புங்க",
]


def export_model(pipe, path: Path) -> None:
    feats = pipe.named_steps["features"].transformer_list
    coef = pipe.named_steps["clf"].coef_[0]
    out, offset = {}, 0
    for name, vec in feats:
        terms = {}
        for term, idx in vec.vocabulary_.items():
            terms[term] = [float(vec.idf_[idx]), float(coef[offset + idx])]
        out[name] = {"ngram_range": list(vec.ngram_range), "terms": terms}
        offset += len(vec.vocabulary_)
    out["word"]["token_pattern"] = m.TOKEN_PATTERN
    out["intercept"] = float(pipe.named_steps["clf"].intercept_[0])
    out["analyzer"] = {
        "scam_threshold": analyzer.SCAM_THRESHOLD,
        "suspicious_threshold": analyzer.SUSPICIOUS_THRESHOLD,
        "rule_weight": analyzer.RULE_WEIGHT,
        "link_weight": analyzer.LINK_WEIGHT,
    }
    path.write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    pipe = m.load(ROOT / "models" / "baseline.joblib")
    export_model(pipe, OUT / "model.json")

    rules = [{"id": r.id, "all_of": list(r.all_of), "none_of": list(r.none_of), "en": r.en, "ta": r.ta}
             for r in RULES]
    (OUT / "rules.json").write_text(json.dumps(rules, ensure_ascii=False, indent=1), encoding="utf-8")

    link_cfg = {
        "official_domains": sorted(links.OFFICIAL_DOMAINS),
        "trusted_suffixes": list(links.TRUSTED_SUFFIXES),
        "brand_keywords": list(links.BRAND_KEYWORDS),
        "shorteners": sorted(links.SHORTENERS),
        "suspicious_tlds": sorted(links.SUSPICIOUS_TLDS),
        "suspicious_words": list(links.SUSPICIOUS_WORDS),
        "second_level_in": sorted(links.SECOND_LEVEL_IN),
    }
    (OUT / "links.json").write_text(json.dumps(link_cfg, ensure_ascii=False, indent=1), encoding="utf-8")

    norm_cfg = {
        # Applied in this order, each replaced by its token.
        "replacements": [
            {"pattern": nz.URL_RE.pattern, "ignore_case": True, "token": " <url> "},
            {"pattern": nz.EMAIL_RE.pattern, "ignore_case": False, "token": " <email> "},
            {"pattern": nz.UPI_RE.pattern, "ignore_case": True, "token": " <upi> "},
            {"pattern": nz.MONEY_RE.pattern, "ignore_case": True, "token": " <money> "},
            {"pattern": nz.PHONE_RE.pattern, "ignore_case": False, "token": " <phone> "},
            {"pattern": nz.NUM_RE.pattern, "ignore_case": False, "token": " <num> "},
        ],
        "url_pattern": nz.URL_RE.pattern,
        "tanglish_words": sorted(nz.TANGLISH_WORDS),
    }
    (OUT / "normalize.json").write_text(json.dumps(norm_cfg, ensure_ascii=False, indent=1), encoding="utf-8")

    graph_path = ROOT / "models" / "scam_graph.json"
    if not graph_path.exists():
        raise SystemExit("Run `python -m scripts.build_graph` first")
    graph = json.loads(graph_path.read_text(encoding="utf-8"))
    (OUT / "graph.json").write_text(json.dumps(graph, ensure_ascii=False, indent=1), encoding="utf-8")

    seed = pd.read_csv(ROOT / "data" / "processed" / "seed.csv", encoding="utf-8")
    sample = seed.groupby("template_id").head(1)["text"].tolist()
    cases = []
    for text in sample + EXTRA_GOLDEN:
        res = analyzer.analyze(text, pipe)
        cases.append({
            "text": text,
            "normalized": normalize(text),
            "language": detect_language(text),
            "ml_score": float(pipe.predict_proba([text])[0][1]),
            "rules": [r.id for r in match_rules(normalize(text))],
            "links": [{"domain": l["domain"], "risk": l["risk"], "reasons": [r["id"] for r in l["reasons"]]}
                      for l in res["links"]],
            "risk": res["risk"],
            "verdict": res["verdict"],
            "scam_types": [{"type": r["type"], "score": r["score"]} for r in explain(graph, tactics_of(text))],
        })
    (OUT / "golden.json").write_text(json.dumps(cases, ensure_ascii=False, indent=1), encoding="utf-8")

    size = (OUT / "model.json").stat().st_size / 1e6
    print(f"Exported model ({size:.1f} MB), {len(rules)} rules, link lists, {len(cases)} golden cases to {OUT}")


if __name__ == "__main__":
    main()
