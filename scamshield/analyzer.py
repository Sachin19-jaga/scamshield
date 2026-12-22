"""Combine the ML model, scam-tactic rules and link checks into one explained verdict."""
from __future__ import annotations

from .links import check_url
from .normalize import detect_language, extract_urls, normalize
from .rules import match_rules

SCAM_THRESHOLD = 0.75
SUSPICIOUS_THRESHOLD = 0.45
RULE_WEIGHT = 0.35   # each matched scam tactic
LINK_WEIGHT = 0.8    # scaling of the riskiest link's score


def analyze(text: str, model=None) -> dict:
    norm = normalize(text)
    ml_score = float(model.predict_proba([text])[0][1]) if model is not None else None
    rules = match_rules(norm)
    links = [check_url(u) for u in extract_urls(text)]
    link_risk = max((l.risk for l in links), default=0.0)

    # Noisy-OR: each source of evidence independently pushes the risk up.
    safe = 1.0 - (ml_score if ml_score is not None else 0.0)
    safe *= 1.0 - LINK_WEIGHT * link_risk
    safe *= (1.0 - RULE_WEIGHT) ** len(rules)
    risk = 1.0 - safe

    if risk >= SCAM_THRESHOLD:
        verdict = "scam"
    elif risk >= SUSPICIOUS_THRESHOLD:
        verdict = "suspicious"
    else:
        verdict = "safe"

    reasons = [{"source": "tactic", "id": r.id, "en": r.en, "ta": r.ta} for r in rules]
    for link in links:
        if link.risk >= 0.3:
            reasons += [{"source": "link", **r} for r in link.reasons]

    return {
        "verdict": verdict,
        "risk": round(risk, 3),
        "language": detect_language(text),
        "ml_score": None if ml_score is None else round(ml_score, 3),
        "reasons": reasons,
        "links": [l.to_dict() for l in links],
    }
