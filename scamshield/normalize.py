"""Text normalisation and language detection for Tamil, English and Tanglish messages.

The classifier never sees raw links, phone numbers, amounts or UPI IDs. They are
replaced with placeholder tokens so the model learns the *wording* of a scam and
cannot memorise one fake domain or phone number. Links are judged separately by
`scamshield.links`.
"""
from __future__ import annotations

import re
import unicodedata

URL_RE = re.compile(
    r"(?:https?://|www\.)[^\s]+"
    r"|\b(?:[a-z0-9](?:[a-z0-9\-]*[a-z0-9])?\.)+"
    r"(?:com|in|net|org|info|xyz|top|online|site|live|click|ly|co|io|app|shop|buzz|sbi|gd|at|cc|to|me|link)\b"
    r"(?:/[^\s]*)?",
    re.IGNORECASE,
)
EMAIL_RE = re.compile(r"\b[\w.\-]+@[\w\-]+\.[\w.]+\b")
UPI_RE = re.compile(r"\b[a-z0-9][a-z0-9.\-_]{1,}@[a-z]{2,}\b", re.IGNORECASE)
MONEY_RE = re.compile(r"(?:rs\.?|inr|₹|ரூ\.?)\s*[\d,]+(?:\.\d+)?", re.IGNORECASE)
PHONE_RE = re.compile(r"(?:\+91[\-\s]?)?\b[6-9]\d{9}\b|\b1800[\-\s]?\d{3}[\-\s]?\d{4}\b")
NUM_RE = re.compile(r"\b\d{4,}\b")
SPACE_RE = re.compile(r"\s+")

TAMIL_RE = re.compile(r"[\u0B80-\u0BFF]")
LATIN_RE = re.compile(r"[A-Za-z]")
WORD_RE = re.compile(r"[a-z]+")

# Common Tamil words written in Latin script. Two or more hits => Tanglish.
TANGLISH_WORDS = frozenset(
    """
    unga ungal ungalukku ungaluku pannunga pannu panna panren panniten panniduvom
    illa irukku iruku irukkom irukeenga sollunga sollu solren sollatheenga anuppunga
    anuppu anuppiren vanthutten vanthirukku vantha da machan enna inniku naalaiku
    nalaiku udane avasarama aagidum aagala aagum aagama aagiduchu kitta naanga neenga
    vaanga podunga kattiten kavalai padatheenga veetla veetuku irunthe sambathikalam
    vizhunthirukku odanjuduchu apram pudichirukkom pannatheenga saapittu intha idhu
    puthu per pesuren aagatha
    """.split()
)


def detect_language(text: str) -> str:
    """Return 'ta' (Tamil script), 'tanglish' or 'en'."""
    tamil = len(TAMIL_RE.findall(text))
    latin = len(LATIN_RE.findall(text))
    if tamil and tamil / (tamil + latin) >= 0.3:
        return "ta"
    words = WORD_RE.findall(text.lower())
    if sum(w in TANGLISH_WORDS for w in words) >= 2:
        return "tanglish"
    return "en"


def extract_urls(text: str) -> list[str]:
    return [m.group(0).rstrip(".,!?)\"'") for m in URL_RE.finditer(text)]


def normalize(text: str) -> str:
    """Lower-case, Unicode-normalise and replace entities with placeholder tokens."""
    text = unicodedata.normalize("NFC", text)
    text = URL_RE.sub(" <url> ", text)
    text = EMAIL_RE.sub(" <email> ", text)
    text = UPI_RE.sub(" <upi> ", text)
    text = MONEY_RE.sub(" <money> ", text)
    text = PHONE_RE.sub(" <phone> ", text)
    text = NUM_RE.sub(" <num> ", text)
    return SPACE_RE.sub(" ", text.lower()).strip()


def normalize_batch(texts) -> list[str]:
    """Picklable helper for the scikit-learn pipeline."""
    return [normalize(t) for t in texts]
