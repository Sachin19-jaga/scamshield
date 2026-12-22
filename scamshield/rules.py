"""Explainable scam-tactic rules in English, Tamil and Tanglish.

The rules run on *normalised* text (see `normalize.normalize`), so amounts, phone
numbers and links already appear as <money>, <phone> and <url>.
A rule fires when every pattern in `all_of` matches and nothing in `none_of` does.
"""
from __future__ import annotations

import re
from dataclasses import dataclass


@dataclass(frozen=True)
class Rule:
    id: str
    all_of: tuple[str, ...]
    en: str
    ta: str
    none_of: tuple[str, ...] = ()

    def matches(self, text: str) -> bool:
        return all(re.search(p, text) for p in self.all_of) and not any(
            re.search(p, text) for p in self.none_of
        )


NEVER_SHARE = r"(do not|don't|dont|never) share|பகிர வேண்டாம்"

RULES: tuple[Rule, ...] = (
    Rule(
        "pin_to_receive",
        (r"upi pin", r"receive|refund|accept|vaanga|பெற|திருப்பி"),
        "Asks you to enter your UPI PIN to receive money. A UPI PIN is only needed to send money, never to receive it.",
        "பணம் பெற UPI PIN கேட்கிறது. பணம் அனுப்ப மட்டுமே PIN தேவை, பெற ஒருபோதும் தேவையில்லை.",
    ),
    Rule(
        "asks_otp",
        (r"\b(share|tell|send|give)\b.{0,30}\botp\b|\botp\b.{0,80}(sollunga|சொல்லுங்கள்|share it|with me)",),
        "Asks you to share an OTP. No bank or company will ever ask for your OTP.",
        "OTP ஐ பகிரச் சொல்கிறது. எந்த வங்கியும் OTP கேட்காது.",
        none_of=(NEVER_SHARE,),
    ),
    Rule(
        "secrecy",
        (r"(do not|don't|dont)\b.{0,40}\btell\b|sollatheenga|sollatha|சொல்ல வேண்டாம்|சொல்லாதீ|சொல்லாதே|யாரிடமும் சொல்ல|யாருகிட்டயும்",),
        "Tells you to keep it secret from your family or others.",
        "குடும்பத்தினரிடம் சொல்ல வேண்டாம் என்று கூறுகிறது.",
    ),
    Rule(
        "stay_on_call",
        (r"(do not|don't|dont) (disconnect|hang up|cut)|cut pannatheenga|துண்டிக்க வேண்டாம்|கட் பண்ணாதீ|போனை வைக்காதீ|துண்டிக்காதீ",),
        "Pressures you to stay on the call.",
        "அழைப்பை துண்டிக்க வேண்டாம் என்று அழுத்தம் கொடுக்கிறது.",
    ),
    Rule(
        "authority_arrest",
        (r"cyber ?crime|\bcbi\b|customs|narcotics|police|சைபர் கிரைம்|காவல்துறை|போலீஸ்|போலிஸ்|சிபிஐ|கஸ்டம்ஸ்|நார்கோடிக்ஸ்",
         r"arrest|parcel|drugs|கைது|போதை|பார்சல்|அரெஸ்ட்"),
        "Claims to be police or customs and threatens arrest. Real police never arrest anyone over a video call.",
        "காவல்துறை என்று கூறி கைது செய்வதாக மிரட்டுகிறது. உண்மையான காவல்துறை வீடியோ அழைப்பில் கைது செய்வதில்லை.",
    ),
    Rule(
        "account_block_threat",
        (r"block|suspend|disconnect|\bcut\b|முடக்க|துண்டிக்க",
         r"today|tonight|immediately|within|inniku|udane|இன்று|உடனே"),
        "Threatens to block your account or cut a service very soon.",
        "உங்கள் கணக்கு அல்லது சேவையை உடனே நிறுத்துவதாக மிரட்டுகிறது.",
        none_of=(r"not you\?|if not you|நீங்கள் இல்லையெனில்",),
    ),
    Rule(
        "upfront_fee",
        (r"\bfee\b|கட்டணம்",
         r"prize|\bwon\b|lottery|lucky draw|parisu|பரிசு|parcel|package|பார்சல்|deliver|டெலிவரி"),
        "Asks you to pay a fee before you get a prize, parcel or service.",
        "பரிசு அல்லது பார்சல் பெற முன்கூட்டியே கட்டணம் கேட்கிறது.",
    ),
    Rule(
        "new_number_money",
        (r"new number|puthu number|புது நம்பர்", r"send|anupp|அனுப்ப|transfer"),
        "Someone claims to be family on a new number and asks for money.",
        "புது நம்பரிலிருந்து குடும்பத்தினர் போல பணம் கேட்கிறது.",
    ),
    Rule(
        "easy_money",
        (r"(earn|sambathikalam|சம்பாதிக்கலாம்).{0,40}(daily|per day|தினமும்)"
         r"|(daily|தினமும்).{0,40}(earn|sambathikalam|சம்பாதிக்கலாம்)"
         r"|guaranteed (profit|return)|\d{2,}% returns?|double your money",),
        "Promises easy daily earnings or guaranteed returns.",
        "எளிதான தினசரி வருமானம் அல்லது உறுதியான லாபம் தருவதாக கூறுகிறது.",
    ),
    Rule(
        "call_officer",
        (r"\b(contact|call)\b.{0,25}officer|officer ku call|அதிகாரியை அழைக்கவும்",),
        "Asks you to call an 'officer' on a personal number.",
        "ஒரு தனிப்பட்ட எண்ணில் 'அதிகாரியை' அழைக்கச் சொல்கிறது.",
    ),
    # ---- Spoken scam-call lines (used by Call Guard, also seen in messages) ----
    Rule(
        "remote_access_app",
        (r"anydesk|any desk|teamviewer|team viewer|எனி ?டெஸ்க்|டீம் ?வியூவர்|rustdesk|quick ?support|screen ?shar|ஸ்கிரீன் ஷேர்",),
        "Asks you to install a screen-sharing app or share your screen. This gives them control of your phone and bank.",
        "திரை பகிர்வு செயலியை நிறுவச் சொல்கிறது. இதனால் உங்கள் போனும் வங்கியும் அவர்கள் கட்டுப்பாட்டில் போகும்.",
    ),
    Rule(
        "safe_account_transfer",
        (r"(safe|secure|verification|rbi|government|escrow) account|பாதுகாப்பான (கணக்கு|அக்கவுண்ட்)|(சேஃப்|சேப்) அக்கவுண்ட்|safe account ku",),
        "Asks you to move money to a 'safe' or 'verification' account. No police, RBI or bank ever asks for this.",
        "பணத்தை 'பாதுகாப்பான' அல்லது 'சரிபார்ப்பு' கணக்குக்கு மாற்றச் சொல்கிறது. காவல்துறை, RBI அல்லது வங்கி இதை ஒருபோதும் கேட்காது.",
    ),
    Rule(
        "fake_case_threat",
        (r"money laundering|hawala|மணி லாண்டரிங்|ஹவாலா|aadhaa?r\b.{0,40}(misuse|linked|used)|பண மோசடி வழக்கு|ஆதார்.{0,30}(தவறாக|பயன்படுத்த)",),
        "Claims your Aadhaar or account is linked to a crime such as money laundering. This is a common 'digital arrest' script.",
        "உங்கள் ஆதார் அல்லது கணக்கு பண மோசடி போன்ற குற்றத்துடன் தொடர்புடையது என்று கூறுகிறது. இது பொதுவான 'டிஜிட்டல் கைது' மோசடி.",
    ),
    Rule(
        "no_documents_loan",
        (r"loan|கடன்", r"without documents|no documents|ஆவணங்கள் இல்லாமல்|instant|உடனடி"),
        "Offers an instant loan without documents, a common loan-app trap.",
        "ஆவணங்கள் இல்லாமல் உடனடி கடன் தருவதாக கூறுகிறது.",
    ),
)


def match_rules(normalized_text: str) -> list[Rule]:
    return [r for r in RULES if r.matches(normalized_text)]
