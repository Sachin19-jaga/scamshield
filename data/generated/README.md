# Generated messages (training only)

Messages in this folder were **written by an AI assistant (Claude)** to give the model more
Tamil and Tanglish examples, especially Tamil Nadu scam styles and genuine messages that look
alarming (hard negatives).

Rules:
- Used for **training only**. They are never used to measure accuracy: a model tested on text
  from the same writer only learns that writer's style.
- Accuracy is reported only on real messages in `data/real/`.
- Links, UPI IDs and numbers here are made up (masked numbers like 98XXXXXXXX, fake domains).

Columns are the same as `data/real/`: `text,label,lang,category,source` (`source` = `generated_claude`).
