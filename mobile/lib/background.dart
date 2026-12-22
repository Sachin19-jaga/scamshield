import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'engine/engine.dart';

/// Loads the detector from the app's bundled assets.
Future<ScamEngine> loadEngine() async {
  Future<String> a(String name) => rootBundle.loadString('assets/$name');
  return ScamEngine.fromJson(
    modelJson: await a('model.json'),
    rulesJson: await a('rules.json'),
    linksJson: await a('links.json'),
    normalizeJson: await a('normalize.json'),
    graphJson: await a('graph.json'),
  );
}

/// Turn a result into the small map the Android notification needs.
Map<String, Object?> summarize(Analysis r) => {
      'verdict': r.verdict.name,
      'risk': r.risk,
      'reason_ta': r.reasons.isEmpty ? null : r.reasons.first.ta,
      'reason_en': r.reasons.isEmpty ? null : r.reasons.first.en,
      'type_ta': r.scamTypes.isEmpty ? null : r.scamTypes.first.ta,
      'type_en': r.scamTypes.isEmpty ? null : r.scamTypes.first.en,
    };

/// Runs the detector for the background engine started by ScamNotificationListener.kt.
/// It checks message texts from notifications and answers with [summarize].
/// Called from `notificationMain` in main.dart: Android looks the entry point up in main.dart.
Future<void> runNotificationEngine() async {
  WidgetsFlutterBinding.ensureInitialized();
  final engine = await loadEngine();
  const channel = MethodChannel('scamshield/background');
  channel.setMethodCallHandler((call) async {
    if (call.method == 'analyze' && call.arguments is String) {
      return summarize(engine.analyze(call.arguments as String));
    }
    return null;
  });
  await channel.invokeMethod<void>('ready');
}
