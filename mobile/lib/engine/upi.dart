/// Checks UPI payment QR codes (upi://pay?pa=...&pn=...&am=...).
///
/// The key fact for users: scanning a UPI QR code and entering a PIN always SENDS
/// money. Scammers say "scan to receive your refund / prize" to make people pay.
library;

import 'engine.dart';

class UpiPayment {
  UpiPayment({required this.payeeAddress, required this.payeeName, required this.amount, required this.note});
  final String payeeAddress; // pa
  final String payeeName; // pn
  final double? amount; // am
  final String note; // tn
}

/// Parse a `upi://pay` URI. Returns null for anything else.
UpiPayment? parseUpi(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.scheme.toLowerCase() != 'upi') return null;
  final q = {for (final e in uri.queryParameters.entries) e.key.toLowerCase(): e.value};
  final pa = q['pa'] ?? '';
  if (pa.isEmpty) return null;
  return UpiPayment(
    payeeAddress: pa,
    payeeName: q['pn'] ?? '',
    amount: double.tryParse(q['am'] ?? ''),
    note: q['tn'] ?? '',
  );
}

// Words must start at a word boundary, so "won" does not match "wonderful".
final _receiveBait = RegExp(
  r'(^|[^a-z])(refund|prize|reward|cashback|lottery|receiv|winning|won\b|bonus|kyc|claim|gift|lucky)'
  r'|திருப்பி|பரிசு',
);
final _officialNames = RegExp(r'(^|[^a-z])(sbi|hdfc|icici|axis|rbi|npci|customer ?care|helpdesk|support|police|cyber)');

/// Risk report for a UPI QR code, using the same Analysis type as messages.
Analysis checkUpi(UpiPayment p) {
  // Name, note and the part before "@". The handle after "@" (e.g. okaxis, oksbi)
  // is the payment app's bank, not a claim by the payee, so it is left out.
  final user = p.payeeAddress.split('@').first;
  final text = '${p.payeeName} ${p.note} $user'.toLowerCase();
  final nameAndNote = '${p.payeeName} ${p.note}'.toLowerCase();
  final reasons = <Reason>[
    const Reason(
      source: 'upi',
      id: 'qr_sends_money',
      en: 'Scanning a UPI QR code and entering your PIN always SENDS money. You never need to scan a QR code to receive money.',
      ta: 'UPI QR குறியீட்டை ஸ்கேன் செய்து PIN உள்ளிட்டால் பணம் எப்போதும் உங்கள் கணக்கிலிருந்து போகும். பணம் பெற QR ஸ்கேன் செய்ய தேவையில்லை.',
    ),
  ];
  var safe = 1.0;

  if (_receiveBait.hasMatch(text)) {
    safe *= 1 - 0.85;
    reasons.add(const Reason(
      source: 'upi',
      id: 'receive_bait',
      en: 'The QR code talks about a refund, prize or reward, but paying it takes money from you. This is a common scam.',
      ta: 'இந்த QR குறியீடு திருப்பி செலுத்துதல் அல்லது பரிசு பற்றி கூறுகிறது, ஆனால் இது உங்களிடமிருந்து பணம் எடுக்கும். இது பொதுவான மோசடி.',
    ));
  }
  if (_officialNames.hasMatch(nameAndNote)) {
    safe *= 1 - 0.5;
    reasons.add(const Reason(
      source: 'upi',
      id: 'official_name',
      en: 'The payee uses a bank, police or customer-care name. Real banks and police never collect money through a QR code.',
      ta: 'பெறுநர் வங்கி, காவல்துறை அல்லது வாடிக்கையாளர் சேவை பெயரைப் பயன்படுத்துகிறார். உண்மையான வங்கிகள் QR மூலம் பணம் வசூலிப்பதில்லை.',
    ));
  }
  if ((p.amount ?? 0) >= 10000) {
    safe *= 1 - 0.3;
    reasons.add(Reason(
      source: 'upi',
      id: 'large_amount',
      en: 'A large amount (Rs.${p.amount!.toStringAsFixed(0)}) is already filled in.',
      ta: 'பெரிய தொகை (ரூ.${p.amount!.toStringAsFixed(0)}) முன்பே நிரப்பப்பட்டுள்ளது.',
    ));
  }

  final risk = 1 - safe;
  return Analysis(
    verdict: risk >= 0.75 ? Verdict.scam : (risk >= 0.45 ? Verdict.suspicious : Verdict.safe),
    risk: risk,
    language: '',
    mlScore: 0,
    reasons: reasons,
    links: const [],
    upi: p,
  );
}

/// Decide what a scanned QR code contains and check it.
Analysis checkQr(String raw, ScamEngine engine) {
  final upi = parseUpi(raw);
  if (upi != null) return checkUpi(upi);
  return engine.analyze(raw); // a link or text: same path as messages
}
