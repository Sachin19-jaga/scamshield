"""Rule-based risk scoring for links (URLs).

Every signal carries a plain-language reason in English and Tamil, so the app can
explain *why* a link looks dangerous instead of only showing a number.
"""
from __future__ import annotations

import ipaddress
import re
from dataclasses import dataclass, field
from urllib.parse import urlsplit

OFFICIAL_DOMAINS = frozenset(
    {
        "sbi.co.in", "onlinesbi.sbi", "hdfcbank.com", "icicibank.com", "axisbank.com",
        "canarabank.com", "indianbank.in", "iob.in", "kotak.com", "paytm.com",
        "phonepe.com", "amazon.in", "amazon.com", "amzn.in", "flipkart.com",
        "indiapost.gov.in", "uidai.gov.in", "incometax.gov.in", "npci.org.in",
        "rbi.org.in", "tnebltd.gov.in",
    }
)
# Only government bodies can register these, so they are trusted as a group.
TRUSTED_SUFFIXES = (".gov.in", ".nic.in")

BRAND_KEYWORDS = (
    "sbi", "hdfc", "icici", "axis", "canara", "kotak", "paytm", "phonepe", "gpay",
    "googlepay", "amazon", "flipkart", "indiapost", "uidai", "aadhaar", "incometax",
    "rbi", "npci", "tneb",
)
SHORTENERS = frozenset(
    {"bit.ly", "tinyurl.com", "cutt.ly", "is.gd", "t.ly", "rb.gy", "shorturl.at", "tiny.cc"}
)
SUSPICIOUS_TLDS = frozenset(
    {"xyz", "top", "online", "site", "live", "click", "buzz", "shop", "info", "link"}
)
SUSPICIOUS_WORDS = (
    "kyc", "verify", "update", "secure", "login", "refund", "reward", "bonus", "claim",
    "blocked", "otp", "prize", "lucky",
)
SECOND_LEVEL_IN = frozenset({"co", "gov", "nic", "ac", "org", "net", "edu", "res", "gen", "firm", "ind"})
LEET = str.maketrans({"0": "o", "1": "l", "3": "e", "5": "s", "4": "a", "7": "t", "@": "a"})


@dataclass
class LinkReport:
    url: str
    host: str
    domain: str
    risk: float
    reasons: list[dict] = field(default_factory=list)

    def to_dict(self) -> dict:
        return {
            "url": self.url,
            "domain": self.domain,
            "risk": round(self.risk, 3),
            "reasons": self.reasons,
        }


def registered_domain(host: str) -> str:
    labels = host.split(".")
    if len(labels) >= 3 and labels[-1] == "in" and labels[-2] in SECOND_LEVEL_IN:
        return ".".join(labels[-3:])
    return ".".join(labels[-2:])


def _levenshtein(a: str, b: str) -> int:
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        cur = [i]
        for j, cb in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca != cb)))
        prev = cur
    return prev[-1]


def _lookalike_of(domain: str) -> str | None:
    """Return the official domain that `domain` imitates, if any."""
    name = domain.split(".")[0]
    # Check the whole name and each hyphen-separated part ("onlinesbl-kyc" -> "onlinesbl").
    candidates = {name, *name.split("-")}
    for part in candidates:
        cleaned = part.translate(LEET).replace("rn", "m").replace("vv", "w")
        for official in OFFICIAL_DOMAINS:
            o_name = official.split(".")[0]
            if len(o_name) < 4:
                continue
            if cleaned == o_name or (_levenshtein(cleaned, o_name) == 1 and len(cleaned) >= 5):
                return official
    return None


def _reason(rid: str, weight: float, en: str, ta: str) -> tuple[float, dict]:
    return weight, {"id": rid, "en": en, "ta": ta}


def check_url(url: str) -> LinkReport:
    raw = url.strip()
    parts = urlsplit(raw if "://" in raw else "http://" + raw)
    host = (parts.hostname or "").lower().removeprefix("www.")
    domain = registered_domain(host) if host else ""
    path = (parts.path or "").lower()
    signals: list[tuple[float, dict]] = []

    if domain in OFFICIAL_DOMAINS or host.endswith(TRUSTED_SUFFIXES):
        return LinkReport(raw, host, domain, 0.02, [
            {"id": "official", "en": "This is an official website.",
             "ta": "இது அதிகாரப்பூர்வ இணையதளம்."}
        ])

    try:
        ipaddress.ip_address(host)
        signals.append(_reason("ip_host", 0.6, "The link uses a bare IP address instead of a website name.",
                               "இணையதள பெயருக்கு பதிலாக IP முகவரியைப் பயன்படுத்துகிறது."))
    except ValueError:
        pass

    if domain in SHORTENERS:
        signals.append(_reason("shortener", 0.4, "Shortened link: it hides the real website.",
                               "சுருக்கப்பட்ட லிங்க்: உண்மையான இணையதளத்தை மறைக்கிறது."))
    if "xn--" in host:
        signals.append(_reason("punycode", 0.5, "The website name uses look-alike characters.",
                               "இணையதள பெயரில் ஏமாற்றும் எழுத்துகள் உள்ளன."))

    lookalike = _lookalike_of(domain) if domain not in SHORTENERS else None
    if lookalike:
        signals.append(_reason("lookalike", 0.75, f"Looks like {lookalike} but is a different website.",
                               f"{lookalike} போல் தெரிகிறது, ஆனால் வேறு இணையதளம்."))
    else:
        brand = next((b for b in BRAND_KEYWORDS if b in host), None)
        if brand:
            signals.append(_reason("brand_misuse", 0.6,
                                   f"Uses the name '{brand.upper()}' but is not its official website.",
                                   f"'{brand.upper()}' பெயரைப் பயன்படுத்துகிறது, ஆனால் அதிகாரப்பூர்வ இணையதளம் அல்ல."))

    if domain.rsplit(".", 1)[-1] in SUSPICIOUS_TLDS:
        signals.append(_reason("suspicious_tld", 0.3, "The website ending is often used by scam sites.",
                               "இந்த இணையதள முடிவு மோசடி தளங்களில் அதிகம் பயன்படுகிறது."))
    if any(w in host or w in path for w in SUSPICIOUS_WORDS):
        signals.append(_reason("bait_words", 0.2, "The link contains bait words like KYC, verify or refund.",
                               "லிங்கில் KYC, verify, refund போன்ற தூண்டில் சொற்கள் உள்ளன."))
    if host.count("-") >= 2:
        signals.append(_reason("many_hyphens", 0.15, "The website name has many hyphens.",
                               "இணையதள பெயரில் பல இணைப்புக்குறிகள் உள்ளன."))
    if parts.scheme == "http" and "://" in raw:
        signals.append(_reason("no_https", 0.1, "The link is not secure (no https).",
                               "லிங்க் பாதுகாப்பானது அல்ல (https இல்லை)."))

    safe = 1.0
    for weight, _ in signals:
        safe *= 1 - weight
    return LinkReport(raw, host, domain, 1 - safe, [r for _, r in signals])
