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

## Public web data (committed)

`web_*.csv` hold messages copied word for word from public sources, each row with its `url`:

| File | Rows | From |
|---|---|---|
| `web_scam_en.csv` | 75 scam | Indian news reports, consumer forums, PIB Fact Check, police and bank advisories |
| `web_scam_ta.csv` | 28 scam (25 Tamil script) | Tamil fact-check sites (Fact Crescendo, YouTurn, Newschecker, Newsmeter) and news |
| `web_safe.csv` | 345 safe | PennyWise tracker test SMS (AGPL-3.0, real Indian bank formats, anonymised), India Spam SMS Classification (MIT), UCI SMS Spam Collection (CC BY 4.0) |

Limits to state with any result: few scam messages (31 in the 30% test split), no real
Tanglish scams anywhere on the web, scam types skewed to KYC/jobs/lottery/EB bill, and the
bank alerts are developer-anonymised samples rather than raw inbox messages.
