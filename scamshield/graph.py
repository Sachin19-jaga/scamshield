"""Scam-pattern graph: which tactics and link tricks each scam type uses.

Nodes: ScamType (e.g. digital_arrest), Tactic (a rule id or a link signal id).
Edges: ScamType -USES-> Tactic, weighted by the share of that type's labelled scam
messages in which the tactic was seen.

`explain()` uses the graph to name the most likely scam type for a result.
`scripts/load_neo4j.py` loads the same graph into Neo4j for exploration.
Weights come from the labelled data, so with only synthetic data they reflect the
templates; they become meaningful once real messages are added to data/real/.
"""
from __future__ import annotations

import math
from collections import Counter, defaultdict

import pandas as pd

from .links import check_url
from .normalize import extract_urls, normalize
from .rules import RULES, match_rules

SCAM_TYPES = {
    "kyc": ("Fake KYC update", "போலி KYC புதுப்பிப்பு மோசடி"),
    "upi_refund": ("UPI refund trap", "UPI திருப்பி செலுத்தும் மோசடி"),
    "electricity": ("Electricity disconnection threat", "மின் இணைப்பு துண்டிப்பு மிரட்டல்"),
    "digital_arrest": ("Digital arrest", "டிஜிட்டல் கைது மோசடி"),
    "job_task": ("Fake part-time job", "போலி பகுதி நேர வேலை மோசடி"),
    "lottery": ("Lottery / prize fee", "பரிசு / லாட்டரி மோசடி"),
    "courier": ("Fake courier fee", "போலி கூரியர் கட்டண மோசடி"),
    "loan": ("Instant loan app", "உடனடி கடன் செயலி மோசடி"),
    "otp_theft": ("OTP theft", "OTP திருட்டு"),
    "investment": ("Investment / stock tips", "முதலீடு / பங்கு ஆலோசனை மோசடி"),
    "family_impersonation": ("Family member on a new number", "புது நம்பரில் குடும்பத்தினர் போல் மோசடி"),
    "screen_share": ("Screen-sharing bank fraud", "திரை பகிர்வு வங்கி மோசடி"),
}
MIN_WEIGHT = 0.2  # ignore tactics seen in fewer than 20% of a type's messages
MIN_SCORE = 0.35  # below this, do not name a scam type


def tactics_of(text: str) -> set[str]:
    """Rule ids plus risky link signal ids found in a message."""
    found = {r.id for r in match_rules(normalize(text))}
    for url in extract_urls(text):
        report = check_url(url)
        if report.risk >= 0.3:
            found |= {r["id"] for r in report.reasons}
    return found


def build(df: pd.DataFrame) -> dict:
    """Build the graph from labelled messages (scam rows with a known category)."""
    scams = df[(df["label"] == "scam") & df["category"].isin(SCAM_TYPES)]
    counts: dict[str, Counter] = defaultdict(Counter)
    totals: Counter = Counter()
    for category, text in zip(scams["category"], scams["text"]):
        totals[category] += 1
        counts[category].update(tactics_of(text))

    edges = []
    for category, c in counts.items():
        for tactic, n in c.items():
            w = n / totals[category]
            if w >= MIN_WEIGHT:
                edges.append({"type": category, "tactic": tactic, "weight": round(w, 4)})
    rule_text = {r.id: (r.en, r.ta) for r in RULES}
    return {
        "types": {k: {"en": v[0], "ta": v[1], "messages": totals[k]} for k, v in SCAM_TYPES.items() if totals[k]},
        "tactics": sorted({e["tactic"] for e in edges}),
        "tactic_text": {t: {"en": rule_text[t][0], "ta": rule_text[t][1]} for t in sorted({e["tactic"] for e in edges})
                        if t in rule_text},
        "edges": sorted(edges, key=lambda e: (e["type"], -e["weight"], e["tactic"])),
    }


def explain(graph: dict, found: set[str], top: int = 2) -> list[dict]:
    """Rank scam types by cosine similarity between `found` tactics and each type's profile."""
    profiles: dict[str, dict[str, float]] = defaultdict(dict)
    for e in graph["edges"]:
        profiles[e["type"]][e["tactic"]] = e["weight"]
    if not found:
        return []
    ranked = []
    for t, prof in profiles.items():
        shared = sorted(found & prof.keys())
        if not shared:
            continue
        dot = sum(prof[x] for x in shared)
        score = dot / (math.sqrt(sum(w * w for w in prof.values())) * math.sqrt(len(found)))
        if score >= MIN_SCORE:
            ranked.append({"type": t, "en": graph["types"][t]["en"], "ta": graph["types"][t]["ta"],
                           "score": round(score, 4), "shared": shared})
    ranked.sort(key=lambda r: (-r["score"], r["type"]))
    return ranked[:top]
