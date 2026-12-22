# Real messages: the most important folder in this project

Synthetic data only gets the pipeline running. **Accuracy on real messages is the only number
worth reporting.** Put real scam and genuine messages here as CSV files (UTF-8).

## Format

| column   | required | values |
|----------|----------|--------|
| text     | yes | the message exactly as received |
| label    | yes | `scam` or `safe` |
| lang     | yes | `en`, `ta` or `tanglish` |
| category | no  | e.g. `kyc`, `upi_refund`, `digital_arrest`, `bank_alert`, `personal` |
| source   | no  | where it came from, e.g. `family_phone`, `news_report`, `cybercrime_advisory` |

See `TEMPLATE.csv.example`. Copy it to a new `.csv` file. The trainer reads every `*.csv` here.

## Where to get messages

- **Scam:** messages your family and friends have received (ask them to forward screenshots),
  examples quoted in news articles and police / bank / cyber-crime awareness posts.
- **Safe (just as important):** genuine bank OTPs, debit/credit alerts, EB bill reminders,
  delivery updates, college notices and everyday chats. These hard negatives are what the
  current model gets wrong most often.

Target: at least 300 scam + 300 safe, spread across all three languages.

## Privacy rules (follow these strictly)

- Remove real names, account numbers, phone numbers of private people and addresses
  (replace them with something like `Priya` / `XX1234`).
- Get permission before using anyone's messages.
- This folder's CSVs are git-ignored: don't publish raw personal messages.
