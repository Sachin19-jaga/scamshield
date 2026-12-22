// Checks that the Dart engine gives the same answers as the Python package.
// The expected values in assets/golden.json come from scripts/export_mobile.py.
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:scamshield/engine/engine.dart';
import 'package:scamshield/engine/py_regex.dart';

String _asset(String name) => File('assets/$name').readAsStringSync();

void main() {
  final engine = ScamEngine.fromJson(
    modelJson: _asset('model.json'),
    rulesJson: _asset('rules.json'),
    linksJson: _asset('links.json'),
    normalizeJson: _asset('normalize.json'),
    graphJson: _asset('graph.json'),
  );
  final cases = (jsonDecode(_asset('golden.json')) as List).cast<Map<String, dynamic>>();

  test('python \\b treats Tamil letters as word characters', () {
    // "எண்9876543210": Python sees no word boundary before the 9, so no phone match.
    expect(pyRegExp(r'\b[6-9]\d{9}\b').hasMatch('எண9876543210'), isFalse);
    expect(pyRegExp(r'\b[6-9]\d{9}\b').hasMatch('call 9876543210'), isTrue);
  });

  for (final (i, c) in cases.indexed) {
    final text = c['text'] as String;
    test('golden #$i: ${text.length > 40 ? text.substring(0, 40) : text}', () {
      final norm = engine.normalizer.normalize(text);
      expect(norm, c['normalized'], reason: 'normalisation');
      expect(engine.normalizer.detectLanguage(text), c['language'], reason: 'language');
      expect(engine.matchRules(norm), c['rules'], reason: 'rules');

      final result = engine.analyze(text);
      expect(result.mlScore, closeTo((c['ml_score'] as num).toDouble(), 1e-9), reason: 'ml score');
      final links = c['links'] as List;
      expect(result.links.map((l) => l.domain).toList(), links.map((l) => l['domain']).toList(), reason: 'link domains');
      for (final (j, l) in links.indexed) {
        expect(result.links[j].risk, closeTo((l['risk'] as num).toDouble(), 6e-4), reason: 'link risk');
        expect(result.links[j].reasons.map((r) => r.id).toList(), l['reasons'], reason: 'link reasons');
      }
      expect(result.risk, closeTo((c['risk'] as num).toDouble(), 6e-4), reason: 'risk');
      expect(result.verdict.name, c['verdict'], reason: 'verdict');
      final types = c['scam_types'] as List;
      expect(result.scamTypes.map((t) => t.type).toList(), types.map((t) => t['type']).toList(), reason: 'scam types');
      for (final (j, t) in types.indexed) {
        expect(result.scamTypes[j].score, closeTo((t['score'] as num).toDouble(), 1e-4), reason: 'scam type score');
      }
    });
  }
}
