"""Synthetic seed dataset: scam and safe message templates in English, Tamil and Tanglish.

IMPORTANT: this data is generated from templates written for this project. It is
only for bootstrapping the pipeline. Every row has source="synthetic". Scores
measured on it are NOT real-world accuracy; report results on real collected
messages (data/real/) instead.

Training is evaluated with templates held out (grouped by template_id), so the
model is always tested on wordings it never saw during training.
"""
from __future__ import annotations

import random
import string

# (template_id, label, category, lang, text)
SCAM = [
    # ---- English ----
    ("s_en_kyc1", "kyc", "en", "Dear customer, your {bank} account will be blocked today due to incomplete KYC. Update your PAN immediately: {link}"),
    ("s_en_kyc2", "kyc", "en", "{bank} ALERT: Your KYC has expired. Click {link} to avoid suspension of your account within {hours} hours."),
    ("s_en_upi1", "upi_refund", "en", "You have received a refund of Rs.{amount}. To accept, open the collect request and enter your UPI PIN. Ref {ref}"),
    ("s_en_eb1", "electricity", "en", "Dear consumer, your electricity power will be disconnected tonight at 9.30 PM because your previous month bill was not updated. Please immediately contact our officer {phone}"),
    ("s_en_arrest1", "digital_arrest", "en", "This is Mumbai Cyber Crime. A parcel in your name with illegal drugs was seized by customs. You are under digital arrest. Do not disconnect the video call or tell your family. Call {phone}"),
    ("s_en_job1", "job_task", "en", "Hi, we are hiring part-time. Earn Rs.{amount} daily by liking YouTube videos. Contact HR on WhatsApp {phone}"),
    ("s_en_lottery1", "lottery", "en", "Congratulations! Your mobile number has won Rs.{amount} in the {scheme}. To claim, pay processing fee Rs.{small} to {upi}"),
    ("s_en_courier1", "courier", "en", "{courier}: Your package could not be delivered due to incomplete address. Update details and pay Rs.{small} redelivery fee: {link}"),
    ("s_en_loan1", "loan", "en", "Pre-approved instant loan of Rs.{amount} without documents! Download app now {link}. Offer valid {hours} hours only."),
    ("s_en_otp1", "otp_theft", "en", "Hello sir, I am calling from {bank} card department. An OTP has been sent to your number for reward points activation, please share it with me to avoid card blocking."),
    ("s_en_invest1", "investment", "en", "Join our VIP stock tips group and get 300% returns in 1 month. Guaranteed profit. Limited seats: {link}"),
    ("s_en_family1", "family_impersonation", "en", "Hi Amma, this is my new number. My phone broke. Urgently send Rs.{amount} to {upi}, I will explain later."),
    ("s_en_arrest2", "digital_arrest", "en", "Sir this is {name} from CBI. Your Aadhaar is linked to a money laundering case. Stay on this video call and do not tell anyone. Transfer your savings to the RBI verification account for checking, it will be returned."),
    ("s_en_screen1", "screen_share", "en", "Dear {bank} customer, your net banking is blocked. Install AnyDesk from Play Store and share the 9 digit code with our support team to unblock now."),
    # ---- Tamil ----
    ("s_ta_kyc1", "kyc", "ta", "அன்புள்ள வாடிக்கையாளரே, உங்கள் {bank} கணக்கு KYC புதுப்பிக்கப்படாததால் இன்று முடக்கப்படும். உடனே இந்த லிங்கில் PAN விவரங்களை புதுப்பிக்கவும்: {link}"),
    ("s_ta_eb1", "electricity", "ta", "மின் நுகர்வோரே, உங்கள் கடந்த மாத மின் கட்டணம் புதுப்பிக்கப்படவில்லை. இன்று இரவு 9.30 மணிக்கு மின் இணைப்பு துண்டிக்கப்படும். உடனே அதிகாரியை அழைக்கவும் {phone}"),
    ("s_ta_lottery1", "lottery", "ta", "வாழ்த்துக்கள்! உங்கள் எண்ணுக்கு ரூ.{amount} பரிசு விழுந்துள்ளது. பரிசைப் பெற செயலாக்க கட்டணம் ரூ.{small} ஐ {upi} க்கு அனுப்பவும்."),
    ("s_ta_job1", "job_task", "ta", "வீட்டிலிருந்தே பகுதி நேர வேலை! தினமும் ரூ.{amount} சம்பாதிக்கலாம். வாட்ஸ்அப்பில் தொடர்பு கொள்ளவும் {phone}"),
    ("s_ta_arrest1", "digital_arrest", "ta", "நாங்கள் சைபர் கிரைம் காவல்துறையிலிருந்து பேசுகிறோம். உங்கள் பெயரில் போதைப்பொருள் பார்சல் பிடிபட்டுள்ளது. நீங்கள் டிஜிட்டல் கைதில் உள்ளீர்கள். வீடியோ அழைப்பை துண்டிக்க வேண்டாம், குடும்பத்தினரிடம் சொல்ல வேண்டாம்."),
    ("s_ta_upi1", "upi_refund", "ta", "உங்களுக்கு ரூ.{amount} திருப்பி அனுப்பப்பட்டுள்ளது. பணத்தைப் பெற கலெக்ட் கோரிக்கையைத் திறந்து உங்கள் UPI PIN ஐ உள்ளிடவும்."),
    ("s_ta_otp1", "otp_theft", "ta", "வணக்கம், நான் {bank} வங்கியிலிருந்து பேசுகிறேன். உங்கள் கார்டு முடக்கப்படாமல் இருக்க உங்களுக்கு வந்த OTP ஐ என்னிடம் சொல்லுங்கள்."),
    ("s_ta_loan1", "loan", "ta", "ஆவணங்கள் இல்லாமல் உடனடி கடன் ரூ.{amount}! இப்போதே செயலியைப் பதிவிறக்கவும் {link}"),
    ("s_ta_courier1", "courier", "ta", "உங்கள் பார்சல் முகவரி தவறாக உள்ளதால் டெலிவரி செய்ய முடியவில்லை. ரூ.{small} கட்டணம் செலுத்தி விவரங்களை புதுப்பிக்கவும்: {link}"),
    ("s_ta_family1", "family_impersonation", "ta", "அம்மா, இது என் புது நம்பர். என் போன் உடைந்துவிட்டது. அவசரமாக ரூ.{amount} {upi} க்கு அனுப்புங்கள், பிறகு சொல்கிறேன்."),
    ("s_ta_arrest2", "digital_arrest", "ta", "நான் சிபிஐ அதிகாரி பேசுகிறேன். உங்கள் ஆதார் பண மோசடி வழக்கில் தவறாக பயன்படுத்தப்பட்டுள்ளது. இந்த அழைப்பை துண்டிக்க வேண்டாம். உங்கள் பணத்தை பாதுகாப்பான கணக்குக்கு மாற்றவும்."),
    # ---- Tanglish ----
    ("s_tg_kyc1", "kyc", "tanglish", "Ungal {bank} account KYC update pannala, inniku block aagidum. Udane intha link la PAN update pannunga {link}"),
    ("s_tg_eb1", "electricity", "tanglish", "Ungal current bill update aagala. Inniku night 9.30 ku current cut panniduvom. Udane officer ku call pannunga {phone}"),
    ("s_tg_job1", "job_task", "tanglish", "Veetla irunthe part time job! Daily Rs.{amount} sambathikalam. WhatsApp la contact pannunga {phone}"),
    ("s_tg_lottery1", "lottery", "tanglish", "Congrats! Ungal number ku Rs.{amount} prize vizhunthirukku. Prize vaanga processing fee Rs.{small} {upi} ku anuppunga"),
    ("s_tg_upi1", "upi_refund", "tanglish", "Ungalukku Rs.{amount} refund vanthirukku. Panam vaanga collect request open panni UPI PIN podunga"),
    ("s_tg_otp1", "otp_theft", "tanglish", "Sir naan {bank} card department la irunthu pesuren. Card block aagama irukka ungalukku vantha OTP sollunga"),
    ("s_tg_family1", "family_impersonation", "tanglish", "Amma idhu en puthu number. Phone odanjuduchu. Avasarama Rs.{amount} {upi} ku anuppunga, apram solren"),
    ("s_tg_screen1", "screen_share", "tanglish", "Sir ungal {bank} net banking block aagiduchu. Play Store la AnyDesk install panni code sollunga, naanga udane unblock panrom"),
    ("s_tg_arrest1", "digital_arrest", "tanglish", "Naanga cyber crime police. Ungal per la drugs parcel pudichirukkom. Neenga digital arrest la irukeenga. Video call cut pannatheenga, family kitta sollatheenga"),
]

# Safe messages, including "hard negatives": genuine bank / OTP / KYC / bill messages
# that share words with scams but are not scams.
SAFE = [
    # ---- English ----
    ("h_en_otp1", "bank_otp", "en", "{otp} is your OTP for transaction of Rs.{amount} at {merchant}. Valid for 10 mins. Do not share this OTP with anyone. -{bank}"),
    ("h_en_debit1", "bank_alert", "en", "Rs.{amount} debited from your {bank} A/c XX{last4} on {date}. Not you? Call {tollfree} to block. -{bank}"),
    ("h_en_kyc1", "bank_notice", "en", "Dear customer, as per RBI guidelines please update your KYC by visiting your nearest {bank} branch. Never share your OTP or PIN with anyone."),
    ("h_en_delivery1", "delivery", "en", "Your {merchant} order has been shipped and will be delivered by {date}. Track: {link}"),
    ("h_en_family1", "personal", "en", "Hi, I reached home safely. Will call you after dinner."),
    ("h_en_appt1", "reminder", "en", "Reminder: Your appointment with Dr. {name} is on {date} at 10:30 AM. Reply C to cancel."),
    ("h_en_college1", "college", "en", "Dear students, the internal assessment for CS3401 will be held on {date}. Bring your ID card."),
    ("h_en_eb1", "bill", "en", "EB bill of Rs.{amount} for service number {svc} is due on {date}. Pay via the official app or nearest EB office. Ignore if already paid."),
    ("h_en_credit1", "bank_alert", "en", "Rs.{amount} credited to your A/c XX{last4} by UPI from {name}. UPI Ref {ref}. -{bank}"),
    ("h_en_job1", "job_genuine", "en", "Hi {name}, thank you for applying to the Software Engineer role. Your interview is scheduled on {date}. Please find details in your email."),
    ("h_en_friend1", "personal", "en", "Da, I sent you Rs.{amount} for the trip, check GPay."),
    ("h_en_promo1", "promotion", "en", "Get 10% off on your next order at {merchant}. T&C apply."),
    # ---- Tamil ----
    ("h_ta_family1", "personal", "ta", "நான் வீட்டுக்கு வந்துவிட்டேன். சாப்பிட்ட பிறகு அழைக்கிறேன்."),
    ("h_ta_debit1", "bank_alert", "ta", "உங்கள் {bank} கணக்கில் ரூ.{amount} {date} அன்று பற்று வைக்கப்பட்டது. நீங்கள் இல்லையெனில் {tollfree} ஐ அழைக்கவும்."),
    ("h_ta_appt1", "reminder", "ta", "நாளை காலை 10 மணிக்கு மருத்துவர் {name} உடன் உங்கள் சந்திப்பு உள்ளது."),
    ("h_ta_otp1", "bank_otp", "ta", "உங்கள் OTP {otp}. இதை யாருடனும் பகிர வேண்டாம். - {bank}"),
    ("h_ta_family2", "personal", "ta", "அம்மா, இன்று மாலை தாமதமாக வருவேன். கவலைப்பட வேண்டாம்."),
    ("h_ta_eb1", "bill", "ta", "உங்கள் மின் கட்டணம் ரூ.{amount} {date} க்குள் செலுத்தவும். ஏற்கனவே செலுத்தியிருந்தால் புறக்கணிக்கவும்."),
    ("h_ta_college1", "college", "ta", "மாணவர்களே, {date} அன்று உள் தேர்வு நடைபெறும். அடையாள அட்டையை கொண்டு வரவும்."),
    ("h_ta_credit1", "bank_alert", "ta", "உங்கள் கணக்கில் ரூ.{amount} {name} இடமிருந்து UPI மூலம் வரவு வைக்கப்பட்டது."),
    # ---- Tanglish ----
    ("h_tg_family1", "personal", "tanglish", "Da veetuku vanthutten, saapittu call panren"),
    ("h_tg_friend1", "personal", "tanglish", "Trip ku Rs.{amount} GPay panniten, check pannu"),
    ("h_tg_college1", "college", "tanglish", "Naalaiku class 9 manikku start aagum, late aagatha"),
    ("h_tg_family2", "personal", "tanglish", "Amma inniku evening late aagum, kavalai padatheenga"),
    ("h_tg_friend2", "personal", "tanglish", "Machan nalaiku exam ku notes anuppu da"),
    ("h_tg_bill1", "personal", "tanglish", "Hotel bill Rs.{amount} split panniten, un share Rs.{small}"),
    ("h_tg_job1", "job_genuine", "tanglish", "Interview {date} ku confirm aagiduchu, wish me luck da"),
    ("h_tg_eb1", "bill", "tanglish", "Current bill Rs.{amount} kattiten, receipt WhatsApp la anuppiren"),
]

BANKS = ["SBI", "HDFC", "ICICI", "Axis", "Canara", "Indian Bank", "IOB", "Kotak"]
COURIERS = ["India Post", "BlueDart", "Delhivery", "DTDC"]
MERCHANTS = ["Amazon", "Flipkart", "Swiggy", "Zomato", "BigBasket"]
NAMES = ["Priya", "Karthik", "Meena", "Arun", "Divya", "Suresh", "Lakshmi", "Vijay"]
SCHEMES = ["Lucky Draw 2026", "Mega Prize Scheme", "Diwali Bumper Offer", "Customer Reward Draw"]

SCAM_LINK_BRANDS = ["sbi", "hdfc", "icici", "axis", "kyc", "indiapost", "tneb", "bank", "refund", "amaz0n"]
SCAM_LINK_WORDS = ["kyc-update", "verify", "secure", "login", "refund", "help", "support"]
SCAM_TLDS = ["xyz", "top", "in", "com", "online", "site", "live", "click"]
SAFE_LINKS = [
    "https://www.amazon.in/gp/your-orders/{r}", "https://www.indiapost.gov.in",
    "https://www.flipkart.com/account/orders/{r}", "https://bit.ly/{r}", "https://www.onlinesbi.sbi",
]


def _rand_id(rng: random.Random, n: int = 6) -> str:
    return "".join(rng.choice(string.ascii_letters + string.digits) for _ in range(n))


def _digits(rng: random.Random, n: int) -> str:
    return "".join(rng.choice(string.digits) for _ in range(n))


def _scam_link(rng: random.Random) -> str:
    brand, word, tld = rng.choice(SCAM_LINK_BRANDS), rng.choice(SCAM_LINK_WORDS), rng.choice(SCAM_TLDS)
    return rng.choice([
        f"http://{brand}-{word}.{tld}/{_rand_id(rng, 4)}",
        f"https://{brand}{word.replace('-', '')}.{tld}",
        f"bit.ly/{_rand_id(rng)}",
        f"www.{brand}-{word}-{_digits(rng, 2)}.{tld}",
    ])


def _fill(template: str, label: str, rng: random.Random) -> str:
    slots = {
        "bank": rng.choice(BANKS),
        "courier": rng.choice(COURIERS),
        "merchant": rng.choice(MERCHANTS),
        "name": rng.choice(NAMES),
        "scheme": rng.choice(SCHEMES),
        "amount": f"{rng.choice([499, 1250, 2999, 5000, 9999, 15000, 25000, 50000, 125000, 2500000]):,}",
        "small": str(rng.choice([49, 99, 150, 299, 499, 999, 1999])),
        "hours": str(rng.choice([2, 12, 24, 48])),
        "ref": _digits(rng, 12),
        "otp": _digits(rng, 6),
        "last4": _digits(rng, 4),
        "svc": _digits(rng, 11),
        "tollfree": f"1800-{_digits(rng, 3)}-{_digits(rng, 4)}",
        "phone": rng.choice(["", "+91 "]) + rng.choice("6789") + _digits(rng, 9),
        "upi": rng.choice(["refund", "prize", "help", "kumar", "agent", "claim"]) + _digits(rng, 3)
        + "@" + rng.choice(["ybl", "okaxis", "paytm", "ibl", "axl"]),
        "date": rng.choice([f"{rng.randint(1, 28):02d}-{rng.randint(1, 12):02d}-2027",
                            f"{rng.randint(1, 28)} {rng.choice(['Jan', 'Feb', 'Mar', 'Apr', 'May'])}"]),
        "link": _scam_link(rng) if label == "scam" else rng.choice(SAFE_LINKS).format(r=_rand_id(rng)),
    }
    return template.format(**slots)


def _perturb(text: str, lang: str, rng: random.Random) -> str:
    """Light, label-independent noise so the model cannot key on exact formatting."""
    if lang != "ta" and rng.random() < 0.15:
        text = text.lower()
    if rng.random() < 0.15:
        text = text + rng.choice([" 🙏", " !!", " 👍", " ..", " pls"])
    if rng.random() < 0.1:
        text = text.replace(". ", ".  ", 1)
    return text


def generate(per_template: int = 30, seed: int = 42) -> list[dict]:
    rng = random.Random(seed)
    rows, seen = [], set()
    for label, templates in (("scam", SCAM), ("safe", SAFE)):
        for template_id, category, lang, template in templates:
            for _ in range(per_template):
                text = _perturb(_fill(template, label, rng), lang, rng)
                if text in seen:
                    continue
                seen.add(text)
                rows.append({
                    "text": text, "label": label, "category": category, "lang": lang,
                    "template_id": template_id, "source": "synthetic",
                })
    return rows
