# ScamShield roadmap (about 12 weeks)

## Phase 1: Data and baseline (weeks 1–3)
- [x] Project structure, tests, REST API
- [x] Normalisation and Tamil / Tanglish / English detection
- [x] Link checker (lookalike, brand misuse, shortener, IP, punycode, suspicious endings)
- [x] Scam-tactic rules with Tamil and English explanations
- [x] Synthetic seed data (58 templates) and a TF-IDF + logistic regression baseline
- [x] Evaluation with templates held out, per language and per scam type
- [ ] **Collect 300+ real scam and 300+ real safe messages** into `data/real/` (main task now)
- [ ] Report baseline accuracy on the real messages

## Phase 2: Fine-tuned model and Flutter app (weeks 4–6)
- [x] Install Flutter and Android Studio
- [x] Fixed Tamil word tokenization (Tamil F1 0.69 → 0.81)
- [x] Dart port of the detector, checked against Python on 72 golden messages
- [x] Flutter app: paste a message → verdict, Tamil/English reasons, read aloud, 1930 helpline
- [x] Colab notebook: MuRIL vs multilingual MiniLM vs baseline, ONNX int8 export
- [ ] Run the notebook on Colab and record the results
- [ ] Run the int8 model in the app (onnxruntime) and measure size (MB) and speed (ms) on a real phone
- [x] Receive text shared from WhatsApp / SMS, and from the text selection menu
- [x] APK built by GitHub Actions (Smart App Control blocks local Flutter builds)
- [x] Automatic protection: checks WhatsApp / SMS / Telegram notifications on the phone and posts a Tamil/English warning

## Phase 3: Links, screenshots, voice (weeks 7–8)
- [x] UPI QR checker: decodes upi://pay, warns that scanning always pays, flags refund/prize bait
- [x] QR scanning with the camera, or from a screenshot
- [x] Screenshot checker with on-device OCR (ML Kit, English and Tanglish); share screenshots to the app
- [x] Tamil OCR for screenshots: Tesseract `tam+eng` (tessdata_fast) next to ML Kit, choosing by Tamil share
- [ ] Measure OCR accuracy on real Tamil / dark-mode WhatsApp screenshots (CER, as in KisanSaathi)
- [x] Tamil voice warning (text-to-speech)

## Phase 4: Call guard and scam-pattern graph (weeks 9–10)
- [x] Spoken scam-call rules (remote-access apps, "safe account", fake money-laundering case)
- [x] Call Guard: speech to text → live scam check (Tamil / English), vibrates instead of speaking
- [x] Finding: Android gives ordinary apps silence from the mic during a call, so the original
      "same phone on speaker" plan cannot work. Call Guard is used on a second phone or after the call.
- [x] Scam-pattern graph (scam type → tactics, weighted): names the scam type in the app, API and alerts.
      Held-out-template accuracy on synthetic data: top-1 0.82, top-2 0.86
- [x] Neo4j loader, Docker Compose and example Cypher queries (docs/GRAPH.md)
- [ ] Load the graph into Neo4j and take screenshots for the report (needs Docker Desktop running)

## Phase 5: Trial and write-up (weeks 11–12)
- [x] Family alert: "Tell family" opens a ready SMS to a saved contact (the user presses Send)
- [ ] Rule and domain updates served from FastAPI on Azure
- [ ] Trial with 20–30 users; record false alarms and misses
- [ ] Final report, demo video, paper draft
