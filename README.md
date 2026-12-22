# ScamShield: Tamil–English scam protection for phones

ScamShield detects scam messages (fake KYC, UPI-PIN refund traps, "digital arrest" calls, fake jobs,
lottery fees, lookalike bank links) in **English, Tamil and Tanglish**, and explains *why* in plain
Tamil and English. The goal is an Android app that runs fully on the phone, so messages never
leave the device.

## How it decides

```
message ──► normalise (links, phones, amounts → tokens) ──► ML classifier ──┐
        ├─► scam-tactic rules (OTP request, PIN-to-receive, secrecy…) ─────┼─► noisy-OR risk ─► safe / suspicious / scam
        └─► link checker (lookalike domains, brand misuse, shorteners…) ───┘        + reasons in Tamil & English
```

| Part | File |
|---|---|
| Normalisation and language detection | [scamshield/normalize.py](scamshield/normalize.py) |
| Link risk scoring | [scamshield/links.py](scamshield/links.py) |
| Scam-tactic rules | [scamshield/rules.py](scamshield/rules.py) |
| Classifier and evaluation | [scamshield/model.py](scamshield/model.py) |
| Combined verdict | [scamshield/analyzer.py](scamshield/analyzer.py) |
| Synthetic seed data | [scamshield/seedgen.py](scamshield/seedgen.py) |
| REST API | [backend/main.py](backend/main.py) |

## Quick start (Windows, from this folder)

```bash
python -m venv .venv
.venv/Scripts/python -m pip install -r requirements.txt
.venv/Scripts/python scripts/generate_seed.py      # synthetic seed data
.venv/Scripts/python scripts/train_baseline.py     # train and evaluate, saves models/baseline.joblib
.venv/Scripts/python -m pytest                     # tests
.venv/Scripts/python -m uvicorn backend.main:app --reload   # API at http://127.0.0.1:8000/docs
```

## Current results (baseline, synthetic data only, 22 Dec 2026)

5-fold cross-validation with **whole templates held out**, so test messages use wordings the model
never saw. The data is 1,399 synthetic messages from 62 templates (after adding call-script templates).

| Setup | Precision | Recall | F1 |
|---|---|---|---|
| ML classifier alone | 0.84 | 0.88 | 0.86 |
| Full system, verdict "scam" | 0.94 | 0.91 | 0.93 |
| Full system, verdict "suspicious" or "scam" | 0.85 | 1.00 | 0.92 |

Fixing the word tokenizer so it no longer splits Tamil words at vowel signs raised the
classifier's Tamil F1 from 0.69 to 0.81 (overall 0.74 → 0.80). Adding four templates and three
rules then changed the numbers above; part of that change comes from different template groups
landing in each fold, so do not read it as a clean improvement.

**Read these carefully:** the data is synthetic, and the rules were written while looking at the
same templates, so the full-system recall is optimistic. The ML model alone fails on scam types
with few templates (electricity, courier) and raises false alarms on genuine bill and family
messages. Real-world numbers come from `data/real/` (see [data/real/README.md](data/real/README.md)).

## Android app ([mobile/](mobile/))

The app runs the same detector **on the phone**, with no internet. `scripts/export_mobile.py` exports
the model weights, rules and link lists to `mobile/assets/`, and the Dart engine
([mobile/lib/engine/engine.dart](mobile/lib/engine/engine.dart)) reproduces Python's results.
The golden test checks this on 72 messages.

```bash
.venv/Scripts/python scripts/export_mobile.py   # after every retrain
cd mobile
dart test test/engine_golden_test.dart          # Dart must match Python
flutter run                                     # phone connected with USB debugging on
```

Smart App Control on this PC blocks Flutter's shader compiler, so `flutter test` fails; use `dart test`
for the engine tests.

## Fine-tuning (Google Colab)

`python scripts/make_colab_notebook.py` writes [notebooks/finetune_colab.ipynb](notebooks/finetune_colab.ipynb)
and `dist/scamshield_colab.zip`. The notebook compares MuRIL and multilingual MiniLM with the baseline
on the same held-out templates, then exports MiniLM to ONNX int8 for the phone.

## Scam-pattern graph

[scamshield/graph.py](scamshield/graph.py) links scam types to the tactics they use and names the
likely scam type for a message ("Digital arrest", "UPI refund trap"…), in the API, the app and the
automatic alerts. See [docs/GRAPH.md](docs/GRAPH.md) for building it, its accuracy and Neo4j queries.

## App features

| Feature | Notes |
|---|---|
| Check a message (paste, share, select text in any app) | On the phone, Tamil/English reasons, read aloud |
| Automatic protection | Checks new WhatsApp / SMS / Telegram notifications; needs Notification access |
| Screenshot check | ML Kit (English) + Tesseract (Tamil), on the phone |
| UPI QR check | Camera or screenshot; warns that scanning a QR always pays |
| Call Guard | Speech → live check. Android silences other apps' mic during calls, so use a second phone or check after the call |
| Family alert | Opens a ready SMS to a saved contact; the user presses Send |
| Scam type | "This looks like: Digital arrest" from the scam-pattern graph |

## Roadmap

See [docs/ROADMAP.md](docs/ROADMAP.md).
