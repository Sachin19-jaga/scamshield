/// On-device scam detection: a Dart port of the Python `scamshield` package.
///
/// Every list, rule and model weight comes from the JSON files that
/// `scripts/export_mobile.py` writes, so Python stays the single source of truth.
/// `test/engine_golden_test.dart` checks that this port gives the same answers.
library;

import 'dart:convert';
import 'dart:io' show InternetAddress;
import 'dart:math' as math;

import 'py_regex.dart';
import 'upi.dart' show UpiPayment;

enum Verdict { safe, suspicious, scam }

class Reason {
  const Reason({required this.source, required this.id, required this.en, required this.ta});
  final String source; // "tactic" or "link"
  final String id;
  final String en;
  final String ta;
}

class LinkReport {
  LinkReport(this.url, this.domain, this.risk, this.reasons);
  final String url;
  final String domain;
  final double risk;
  final List<Reason> reasons;
}

class Analysis {
  Analysis({
    required this.verdict,
    required this.risk,
    required this.language,
    required this.mlScore,
    required this.reasons,
    required this.links,
    this.upi,
    this.scamTypes = const [],
  });
  final Verdict verdict;
  final double risk;
  final String language;
  final double mlScore;
  final List<Reason> reasons;
  final List<LinkReport> links;

  /// Set when the input was a UPI payment QR code.
  final UpiPayment? upi;

  /// Known scam types this result looks like, best first (from the scam-pattern graph).
  final List<ScamTypeMatch> scamTypes;
}

class ScamTypeMatch {
  const ScamTypeMatch({required this.type, required this.en, required this.ta, required this.score, required this.shared});
  final String type, en, ta;
  final double score;
  final List<String> shared;
}

/// Port of scamshield/graph.py `explain`: cosine similarity between the tactics
/// found in a message and each scam type's weighted tactic profile.
class ScamGraph {
  ScamGraph(Map<String, dynamic> g)
      : _names = {
          for (final e in (g['types'] as Map<String, dynamic>).entries)
            e.key: ((e.value['en'] as String), (e.value['ta'] as String)),
        } {
    for (final e in g['edges'] as List) {
      (_profiles[e['type'] as String] ??= {})[e['tactic'] as String] = (e['weight'] as num).toDouble();
    }
  }

  static const minScore = 0.35;
  final Map<String, (String, String)> _names;
  final Map<String, Map<String, double>> _profiles = {};

  List<ScamTypeMatch> explain(Set<String> found, {int top = 2}) {
    if (found.isEmpty) return const [];
    final ranked = <ScamTypeMatch>[];
    _profiles.forEach((type, profile) {
      final shared = found.where(profile.containsKey).toList()..sort();
      if (shared.isEmpty) return;
      final dot = shared.fold<double>(0, (sum, t) => sum + profile[t]!);
      final norm = math.sqrt(profile.values.fold<double>(0, (sum, w) => sum + w * w));
      final score = dot / (norm * math.sqrt(found.length));
      if (score >= minScore) {
        final (en, ta) = _names[type]!;
        ranked.add(ScamTypeMatch(type: type, en: en, ta: ta, score: score, shared: shared));
      }
    });
    ranked.sort((a, b) => b.score != a.score ? b.score.compareTo(a.score) : a.type.compareTo(b.type));
    return ranked.take(top).toList();
  }
}

// ---------------------------------------------------------------- normalise

class Normalizer {
  Normalizer(Map<String, dynamic> cfg)
      : _replacements = [
          for (final r in cfg['replacements'] as List)
            (pyRegExp(r['pattern'] as String, ignoreCase: r['ignore_case'] as bool), r['token'] as String),
        ],
        urlRe = pyRegExp(cfg['url_pattern'] as String, ignoreCase: true),
        _tanglish = {for (final w in cfg['tanglish_words'] as List) w as String};

  final List<(RegExp, String)> _replacements;
  final RegExp urlRe;
  final Set<String> _tanglish;

  static final _space = RegExp(r'\s+', unicode: true);
  static final _tamil = RegExp(r'[\u0B80-\u0BFF]', unicode: true);
  static final _latin = RegExp(r'[A-Za-z]');
  static final _latinWord = RegExp(r'[a-z]+');
  static const _urlTrailing = '.,!?)"\'';

  String normalize(String text) {
    var t = text;
    for (final (re, token) in _replacements) {
      t = t.replaceAll(re, token);
    }
    return t.toLowerCase().replaceAll(_space, ' ').trim();
  }

  String detectLanguage(String text) {
    final tamil = _tamil.allMatches(text).length;
    final latin = _latin.allMatches(text).length;
    if (tamil > 0 && tamil / (tamil + latin) >= 0.3) return 'ta';
    final hits = _latinWord.allMatches(text.toLowerCase()).where((m) => _tanglish.contains(m[0])).length;
    return hits >= 2 ? 'tanglish' : 'en';
  }

  List<String> extractUrls(String text) => [
        for (final m in urlRe.allMatches(text)) _rstrip(m[0]!, _urlTrailing),
      ];

  static String _rstrip(String s, String chars) {
    var end = s.length;
    while (end > 0 && chars.contains(s[end - 1])) {
      end--;
    }
    return s.substring(0, end);
  }
}

// ---------------------------------------------------------------- classifier

/// TF-IDF (sublinear tf, L2 norm) + logistic regression, matching scikit-learn.
class TfidfLogReg {
  TfidfLogReg(Map<String, dynamic> cfg)
      : _char = _vocab(cfg['char']),
        _charRange = _range(cfg['char']),
        _word = _vocab(cfg['word']),
        _wordRange = _range(cfg['word']),
        _intercept = (cfg['intercept'] as num).toDouble();

  final Map<String, (double, double)> _char;
  final (int, int) _charRange;
  final Map<String, (double, double)> _word;
  final (int, int) _wordRange;
  final double _intercept;

  static const _w = r'\p{L}\p{N}_';
  static final _token = RegExp('<[$_w]+>|[$_w\\u0B80-\\u0BFF]{2,}', unicode: true);
  static final _multiSpace = RegExp(r'\s\s+', unicode: true);
  static final _split = RegExp(r'\s+', unicode: true);

  static Map<String, (double, double)> _vocab(dynamic section) => {
        for (final e in (section['terms'] as Map<String, dynamic>).entries)
          e.key: ((e.value[0] as num).toDouble(), (e.value[1] as num).toDouble()),
      };

  static (int, int) _range(dynamic section) {
    final r = section['ngram_range'] as List;
    return (r[0] as int, r[1] as int);
  }

  /// scikit-learn's `char_wb` analyzer. Works on Unicode code points (runes),
  /// as Python does, so emoji count as one character.
  List<String> charWbNgrams(String text) {
    final (minN, maxN) = _charRange;
    final grams = <String>[];
    final cleaned = text.replaceAll(_multiSpace, ' ');
    for (final word in cleaned.split(_split).where((w) => w.isNotEmpty)) {
      final w = [32, ...word.runes, 32];
      for (var n = minN; n <= maxN; n++) {
        var offset = 0;
        grams.add(String.fromCharCodes(w.sublist(offset, math.min(offset + n, w.length))));
        while (offset + n < w.length) {
          offset++;
          grams.add(String.fromCharCodes(w.sublist(offset, math.min(offset + n, w.length))));
        }
        if (offset == 0) break; // short word: counted once
      }
    }
    return grams;
  }

  List<String> wordNgrams(String text) {
    final (minN, maxN) = _wordRange;
    final tokens = [for (final m in _token.allMatches(text)) m[0]!];
    return [
      for (var n = minN; n <= maxN; n++)
        for (var i = 0; i + n <= tokens.length; i++) tokens.sublist(i, i + n).join(' '),
    ];
  }

  static double _score(List<String> grams, Map<String, (double, double)> vocab) {
    final counts = <String, int>{};
    for (final g in grams) {
      if (vocab.containsKey(g)) counts[g] = (counts[g] ?? 0) + 1;
    }
    var norm = 0.0, dot = 0.0;
    counts.forEach((term, count) {
      final (idf, coef) = vocab[term]!;
      final v = (1 + math.log(count)) * idf;
      norm += v * v;
      dot += v * coef;
    });
    return norm == 0 ? 0 : dot / math.sqrt(norm);
  }

  /// Probability that [normalized] text is a scam.
  double predict(String normalized) {
    final text = normalized.toLowerCase();
    final z = _score(charWbNgrams(text), _char) + _score(wordNgrams(text), _word) + _intercept;
    return 1 / (1 + math.exp(-z));
  }
}

// ---------------------------------------------------------------- rules

class Rule {
  Rule(Map<String, dynamic> j)
      : id = j['id'] as String,
        en = j['en'] as String,
        ta = j['ta'] as String,
        allOf = [for (final p in j['all_of'] as List) pyRegExp(p as String)],
        noneOf = [for (final p in j['none_of'] as List) pyRegExp(p as String)];
  final String id, en, ta;
  final List<RegExp> allOf, noneOf;

  bool matches(String text) => allOf.every((r) => r.hasMatch(text)) && !noneOf.any((r) => r.hasMatch(text));
}

// ---------------------------------------------------------------- links

class LinkChecker {
  LinkChecker(Map<String, dynamic> c)
      : _official = _set(c['official_domains']),
        _trustedSuffixes = _list(c['trusted_suffixes']),
        _brands = _list(c['brand_keywords']),
        _shorteners = _set(c['shorteners']),
        _badTlds = _set(c['suspicious_tlds']),
        _baitWords = _list(c['suspicious_words']),
        _secondLevelIn = _set(c['second_level_in']);

  final Set<String> _official, _shorteners, _badTlds, _secondLevelIn;
  final List<String> _trustedSuffixes, _brands, _baitWords;

  static Set<String> _set(dynamic l) => {for (final x in l as List) x as String};
  static List<String> _list(dynamic l) => [for (final x in l as List) x as String];
  static const _leet = {'0': 'o', '1': 'l', '3': 'e', '5': 's', '4': 'a', '7': 't', '@': 'a'};

  String registeredDomain(String host) {
    final labels = host.split('.');
    if (labels.length >= 3 && labels.last == 'in' && _secondLevelIn.contains(labels[labels.length - 2])) {
      return labels.sublist(labels.length - 3).join('.');
    }
    return labels.sublist(math.max(0, labels.length - 2)).join('.');
  }

  static int _levenshtein(String a, String b) {
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = [i];
      for (var j = 1; j <= b.length; j++) {
        cur.add(math.min(math.min(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)));
      }
      prev = cur;
    }
    return prev.last;
  }

  String? _lookalikeOf(String domain) {
    final name = domain.split('.').first;
    for (final part in {name, ...name.split('-')}) {
      final cleaned = part.split('').map((ch) => _leet[ch] ?? ch).join().replaceAll('rn', 'm').replaceAll('vv', 'w');
      for (final official in _official) {
        final oName = official.split('.').first;
        if (oName.length < 4) continue;
        if (cleaned == oName || (_levenshtein(cleaned, oName) == 1 && cleaned.length >= 5)) return official;
      }
    }
    return null;
  }

  LinkReport check(String url) {
    final raw = url.trim();
    final hasScheme = raw.contains('://');
    final uri = Uri.tryParse(hasScheme ? raw : 'http://$raw');
    var host = (uri?.host ?? '').toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);
    final domain = host.isEmpty ? '' : registeredDomain(host);
    final path = (uri?.path ?? '').toLowerCase();
    final signals = <(double, Reason)>[];
    Reason r(String id, String en, String ta) => Reason(source: 'link', id: id, en: en, ta: ta);

    if (_official.contains(domain) || _trustedSuffixes.any(host.endsWith)) {
      return LinkReport(raw, domain, 0.02,
          [r('official', 'This is an official website.', 'இது அதிகாரப்பூர்வ இணையதளம்.')]);
    }
    if (InternetAddress.tryParse(host) != null) {
      signals.add((0.6, r('ip_host', 'The link uses a bare IP address instead of a website name.',
          'இணையதள பெயருக்கு பதிலாக IP முகவரியைப் பயன்படுத்துகிறது.')));
    }
    if (_shorteners.contains(domain)) {
      signals.add((0.4, r('shortener', 'Shortened link: it hides the real website.',
          'சுருக்கப்பட்ட லிங்க்: உண்மையான இணையதளத்தை மறைக்கிறது.')));
    }
    if (host.contains('xn--')) {
      signals.add((0.5, r('punycode', 'The website name uses look-alike characters.',
          'இணையதள பெயரில் ஏமாற்றும் எழுத்துகள் உள்ளன.')));
    }
    final lookalike = _shorteners.contains(domain) ? null : _lookalikeOf(domain);
    if (lookalike != null) {
      signals.add((0.75, r('lookalike', 'Looks like $lookalike but is a different website.',
          '$lookalike போல் தெரிகிறது, ஆனால் வேறு இணையதளம்.')));
    } else {
      final brand = _brands.where(host.contains).firstOrNull;
      if (brand != null) {
        final b = brand.toUpperCase();
        signals.add((0.6, r('brand_misuse', "Uses the name '$b' but is not its official website.",
            "'$b' பெயரைப் பயன்படுத்துகிறது, ஆனால் அதிகாரப்பூர்வ இணையதளம் அல்ல.")));
      }
    }
    if (_badTlds.contains(domain.split('.').last)) {
      signals.add((0.3, r('suspicious_tld', 'The website ending is often used by scam sites.',
          'இந்த இணையதள முடிவு மோசடி தளங்களில் அதிகம் பயன்படுகிறது.')));
    }
    if (_baitWords.any((w) => host.contains(w) || path.contains(w))) {
      signals.add((0.2, r('bait_words', 'The link contains bait words like KYC, verify or refund.',
          'லிங்கில் KYC, verify, refund போன்ற தூண்டில் சொற்கள் உள்ளன.')));
    }
    if ('-'.allMatches(host).length >= 2) {
      signals.add((0.15, r('many_hyphens', 'The website name has many hyphens.',
          'இணையதள பெயரில் பல இணைப்புக்குறிகள் உள்ளன.')));
    }
    if (hasScheme && uri?.scheme == 'http') {
      signals.add((0.1, r('no_https', 'The link is not secure (no https).', 'லிங்க் பாதுகாப்பானது அல்ல (https இல்லை).')));
    }
    var safe = 1.0;
    for (final (w, _) in signals) {
      safe *= 1 - w;
    }
    return LinkReport(raw, domain, 1 - safe, [for (final (_, reason) in signals) reason]);
  }
}

// ---------------------------------------------------------------- analyzer

class ScamEngine {
  ScamEngine._(this.normalizer, this.model, this.rules, this.links, this._cfg, this.graph);

  /// Build from the JSON asset contents.
  factory ScamEngine.fromJson({
    required String modelJson,
    required String rulesJson,
    required String linksJson,
    required String normalizeJson,
    String? graphJson,
  }) {
    final model = jsonDecode(modelJson) as Map<String, dynamic>;
    return ScamEngine._(
      Normalizer(jsonDecode(normalizeJson) as Map<String, dynamic>),
      TfidfLogReg(model),
      [for (final r in jsonDecode(rulesJson) as List) Rule(r as Map<String, dynamic>)],
      LinkChecker(jsonDecode(linksJson) as Map<String, dynamic>),
      model['analyzer'] as Map<String, dynamic>,
      graphJson == null ? null : ScamGraph(jsonDecode(graphJson) as Map<String, dynamic>),
    );
  }

  final Normalizer normalizer;
  final TfidfLogReg model;
  final List<Rule> rules;
  final LinkChecker links;
  final Map<String, dynamic> _cfg;
  final ScamGraph? graph;

  double _c(String k) => (_cfg[k] as num).toDouble();

  List<String> matchRules(String normalized) => [for (final r in rules) if (r.matches(normalized)) r.id];

  Analysis analyze(String text) {
    final norm = normalizer.normalize(text);
    final ml = model.predict(norm);
    final hit = [for (final r in rules) if (r.matches(norm)) r];
    final reports = [for (final u in normalizer.extractUrls(text)) links.check(u)];
    final linkRisk = reports.fold<double>(0, (m, l) => math.max(m, l.risk));

    var safe = 1 - ml;
    safe *= 1 - _c('link_weight') * linkRisk;
    safe *= math.pow(1 - _c('rule_weight'), hit.length);
    final risk = 1 - safe;

    final verdict = risk >= _c('scam_threshold')
        ? Verdict.scam
        : risk >= _c('suspicious_threshold')
            ? Verdict.suspicious
            : Verdict.safe;

    // Same tactics as graph.py `tactics_of`: rule ids + signals of risky links.
    final tactics = {
      for (final r in hit) r.id,
      for (final l in reports)
        if (l.risk >= 0.3) ...l.reasons.map((r) => r.id),
    };

    return Analysis(
      verdict: verdict,
      risk: risk,
      language: normalizer.detectLanguage(text),
      mlScore: ml,
      scamTypes: graph?.explain(tactics) ?? const [],
      reasons: [
        for (final r in hit) Reason(source: 'tactic', id: r.id, en: r.en, ta: r.ta),
        for (final l in reports)
          if (l.risk >= 0.3) ...l.reasons,
      ],
      links: reports,
    );
  }
}
