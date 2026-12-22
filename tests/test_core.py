import pytest
from fastapi.testclient import TestClient

from scamshield import model as m
from scamshield.analyzer import analyze
from scamshield.links import check_url, registered_domain
from scamshield.normalize import detect_language, extract_urls, normalize
from scamshield.rules import match_rules
from scamshield.seedgen import generate

import pandas as pd


# ---------- normalisation ----------

@pytest.mark.parametrize("text,lang", [
    ("Your account will be blocked today", "en"),
    ("உங்கள் கணக்கு இன்று முடக்கப்படும்", "ta"),
    ("Ungal account inniku block aagidum, udane pannunga", "tanglish"),
])
def test_detect_language(text, lang):
    assert detect_language(text) == lang


def test_normalize_replaces_entities():
    out = normalize("Pay Rs.1,250 to refund123@ybl or call +91 9876543210, see http://sbi-kyc.xyz/a")
    assert "<money>" in out and "<upi>" in out and "<phone>" in out and "<url>" in out
    assert "9876543210" not in out and "sbi-kyc" not in out


def test_extract_urls_ignores_amounts_and_times():
    assert extract_urls("Rs.500 due at 9.30 PM, A/c XX1234") == []
    assert extract_urls("Track: bit.ly/abc12.") == ["bit.ly/abc12"]


# ---------- links ----------

def test_registered_domain_handles_indian_second_level():
    assert registered_domain("retail.onlinesbi.sbi") == "onlinesbi.sbi"
    assert registered_domain("www.indiapost.gov.in") == "indiapost.gov.in"
    assert registered_domain("sbi-kyc.co.in") == "sbi-kyc.co.in"


@pytest.mark.parametrize("url", ["https://www.onlinesbi.sbi", "https://www.indiapost.gov.in/track",
                                 "https://anything.tn.gov.in"])
def test_official_links_are_low_risk(url):
    assert check_url(url).risk < 0.1


@pytest.mark.parametrize("url,reason", [
    ("http://sbi-kyc-update.xyz/login", "brand_misuse"),
    ("https://hdfcbamk.com", "lookalike"),
    ("https://arnazon.in/offer", "lookalike"),
    ("http://onlinesbl-kyc.top/a", "lookalike"),
    ("http://192.168.4.20/pay", "ip_host"),
    ("bit.ly/x1y2z3", "shortener"),
])
def test_scam_links_are_flagged(url, reason):
    report = check_url(url)
    assert reason in {r["id"] for r in report.reasons}
    assert report.risk >= 0.3


def test_unknown_plain_domain_is_not_flagged():
    assert check_url("https://www.swiggy.com").risk < 0.1


# ---------- rules ----------

@pytest.mark.parametrize("text,rule", [
    ("To receive Rs.500 refund enter your UPI PIN", "pin_to_receive"),
    ("Please share the OTP with me to avoid blocking", "asks_otp"),
    ("Video call cut pannatheenga, family kitta sollatheenga", "stay_on_call"),
    ("சைபர் கிரைம் காவல்துறை: உங்கள் பெயரில் போதை பார்சல்", "authority_arrest"),
    ("Hi Amma this is my new number, send money urgently", "new_number_money"),
    # spoken call-script lines, as a speech recognizer writes them (no punctuation)
    ("sir please install anydesk app so we can verify your account", "remote_access_app"),
    ("you must transfer the amount to rbi verification account for checking", "safe_account_transfer"),
    ("your aadhaar number is linked to a money laundering case in mumbai", "fake_case_threat"),
    ("உங்கள் ஆதார் எண் பண மோசடி வழக்கில் தவறாக பயன்படுத்தப்பட்டுள்ளது", "fake_case_threat"),
    # everyday spoken Tamil, as heard by Call Guard on a real phone
    ("நான் போலீஸ் பேசுறேன் உங்க பேர்ல போதை பொருள் பார்சல் வந்திருக்கு", "authority_arrest"),
    ("இந்த பத்தி யாருகிட்டயும் சொல்லாதீங்க", "secrecy"),
    ("போனை வைக்காதீங்க லைன்லயே இருங்க", "stay_on_call"),
    ("எனி டெஸ்க் ஆப் இன்ஸ்டால் பண்ணுங்க", "remote_access_app"),
    ("பணத்தை பாதுகாப்பான அக்கவுண்ட்க்கு அனுப்புங்க", "safe_account_transfer"),
])
def test_rules_fire_on_scam_tactics(text, rule):
    assert rule in {r.id for r in match_rules(normalize(text))}


@pytest.mark.parametrize("text", [
    "123456 is your OTP. Do not share this OTP with anyone. -SBI",
    "Rs.500 debited from A/c XX1234. Not you? Call 1800-425-3800 to block.",
    "உங்கள் OTP 123456. இதை யாருடனும் பகிர வேண்டாம்.",
])
def test_rules_stay_quiet_on_genuine_bank_messages(text):
    assert match_rules(normalize(text)) == []


# ---------- model + analyzer + API ----------

@pytest.fixture(scope="module")
def trained():
    return m.train(pd.DataFrame(generate(per_template=10)))


def test_analyzer_flags_obvious_scam_with_tamil_reason(trained):
    result = analyze("Your SBI account will be blocked today. Update KYC now: http://sbi-kyc-update.xyz", trained)
    assert result["verdict"] == "scam"
    assert all(r["ta"] for r in result["reasons"])


def test_analyzer_passes_genuine_otp(trained):
    result = analyze("482913 is your OTP for Rs.499 at Swiggy. Do not share this OTP with anyone. -HDFC", trained)
    assert result["verdict"] == "safe"


def test_api(trained, monkeypatch):
    from backend import main
    with TestClient(main.app) as client:
        main.state["model"] = trained
        assert client.get("/health").json()["model_loaded"] is True
        body = client.post("/analyze", json={"text": "Enter UPI PIN to receive Rs.5000 refund"}).json()
        assert body["verdict"] in {"suspicious", "scam"}
        assert client.post("/check-link", json={"url": "http://sbi-kyc.xyz"}).json()["risk"] >= 0.3
        assert client.post("/analyze", json={"text": ""}).status_code == 422


# ---------- scam-pattern graph ----------

def test_graph_names_the_scam_type():
    from scamshield.graph import build, explain, tactics_of
    graph = build(pd.DataFrame(generate(per_template=10)))
    text = "This is cyber crime police. A parcel with drugs in your name. Do not disconnect the call or tell your family."
    ranked = explain(graph, tactics_of(text))
    assert ranked and ranked[0]["type"] == "digital_arrest"
    assert ranked[0]["ta"] and set(ranked[0]["shared"]) <= tactics_of(text)


def test_graph_stays_quiet_without_tactics():
    from scamshield.graph import build, explain
    assert explain(build(pd.DataFrame(generate(per_template=5))), set()) == []


def test_api_returns_scam_types(trained):
    from backend import main
    from scamshield.graph import build
    with TestClient(main.app) as client:
        main.state["model"] = trained
        main.state["graph"] = build(pd.DataFrame(generate(per_template=10)))
        body = client.post("/analyze", json={"text": "Install AnyDesk and share the code so we can unblock your net banking"}).json()
        assert body["scam_types"][0]["type"] == "screen_share"
