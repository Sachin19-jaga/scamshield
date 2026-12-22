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
- [ ] Receive messages shared from WhatsApp and SMS (Android share sheet)
- [ ] Read incoming SMS and WhatsApp notifications (NotificationListenerService)

## Phase 3: Links, screenshots, voice (weeks 7–8)
- [ ] Screenshot checker using the Tamil OCR pipeline from KisanSaathi
- [ ] QR code check (decode → link checker)
- [ ] Tamil voice warning (text-to-speech)

## Phase 4: Call guard and scam-pattern graph (weeks 9–10)
- [ ] Speakerphone listening with faster-whisper → flag scam scripts as they happen
- [ ] Neo4j graph of scam types, tactics and domains, used to explain matches

## Phase 5: Trial and write-up (weeks 11–12)
- [ ] Family alert for high-risk messages
- [ ] Rule and domain updates served from FastAPI on Azure
- [ ] Trial with 20–30 users; record false alarms and misses
- [ ] Final report, demo video, paper draft
