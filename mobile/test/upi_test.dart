import 'dart:io';

import 'package:scamshield/engine/engine.dart';
import 'package:scamshield/engine/upi.dart';
import 'package:test/test.dart';

String _asset(String name) => File('assets/$name').readAsStringSync();

void main() {
  test('parses a UPI payment link', () {
    final p = parseUpi('upi://pay?pa=refund123@ybl&pn=SBI%20Refund&am=4999.00&tn=Refund%20of%20KYC&cu=INR')!;
    expect(p.payeeAddress, 'refund123@ybl');
    expect(p.payeeName, 'SBI Refund');
    expect(p.amount, 4999.0);
    expect(p.note, 'Refund of KYC');
  });

  test('returns null for non-UPI content', () {
    expect(parseUpi('https://example.com'), isNull);
    expect(parseUpi('upi://pay?pn=NoAddress'), isNull);
    expect(parseUpi('hello'), isNull);
  });

  test('refund QR from a "bank" is a scam', () {
    final a = checkUpi(parseUpi('upi://pay?pa=help99@ybl&pn=SBI%20Customer%20Care&tn=Refund&am=2000')!);
    expect(a.verdict, Verdict.scam);
    expect(a.reasons.map((r) => r.id), containsAll(['qr_sends_money', 'receive_bait', 'official_name']));
  });

  test('ordinary shop QR is safe but still explains that scanning pays', () {
    final a = checkUpi(parseUpi('upi://pay?pa=murugantea@okaxis&pn=Murugan%20Tea%20Stall')!);
    expect(a.verdict, Verdict.safe);
    expect(a.reasons.single.id, 'qr_sends_money');
  });

  test('non-UPI QR content goes through the message detector', () {
    final engine = ScamEngine.fromJson(
      modelJson: _asset('model.json'),
      rulesJson: _asset('rules.json'),
      linksJson: _asset('links.json'),
      normalizeJson: _asset('normalize.json'),
    );
    final a = checkQr('http://sbi-kyc-update.xyz/login', engine);
    expect(a.upi, isNull);
    expect(a.links.single.domain, 'sbi-kyc-update.xyz');
    expect(a.verdict, isNot(Verdict.safe));
  });
}
