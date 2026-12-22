import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'engine/engine.dart';

/// Call Guard: turns speech into text and checks it with the scam detector.
///
/// Android gives ordinary apps silence from the microphone while a call is active
/// (only accessibility services and pre-installed apps are exempt). So Call Guard
/// is used on a second phone near the speaker, or after the call to say what the
/// caller said. Nothing is recorded or saved.
class CallGuardPage extends StatefulWidget {
  const CallGuardPage({super.key, required this.engine, required this.t, required this.tamil});

  final ScamEngine engine;
  final String Function(String) t;
  final bool tamil;

  @override
  State<CallGuardPage> createState() => _CallGuardPageState();
}

class _CallGuardPageState extends State<CallGuardPage> {
  static const _protection = MethodChannel('scamshield/protection');
  final _speech = SpeechToText();
  bool _available = true;
  bool _wantListening = false;
  bool _inCall = false;
  late bool _tamilSpeech = widget.tamil;
  String _finalText = '';
  String _partial = '';
  Analysis? _worst; // the most dangerous result so far stays on screen
  Timer? _restart;

  String t(String k) => widget.t(k);
  String get _transcript => '$_finalText $_partial'.trim();

  @override
  void initState() {
    super.initState();
    _checkCall();
  }

  Future<void> _checkCall() async {
    try {
      final inCall = await _protection.invokeMethod<bool>('isInCall') ?? false;
      if (mounted) setState(() => _inCall = inCall);
    } catch (_) {}
  }

  Future<void> _start() async {
    await _checkCall();
    if (!await _speech.initialize(onStatus: _onStatus, onError: (_) => _scheduleRestart())) {
      setState(() => _available = false);
      return;
    }
    setState(() {
      _wantListening = true;
      _finalText = '';
      _partial = '';
      _worst = null;
    });
    await _listen();
  }

  Future<void> _listen() async {
    if (!_wantListening || _speech.isListening) return;
    await _speech.listen(
      onResult: (r) {
        setState(() {
          if (r.finalResult) {
            _finalText = '$_finalText ${r.recognizedWords}'.trim();
            _partial = '';
          } else {
            _partial = r.recognizedWords;
          }
        });
        _analyze();
      },
      listenOptions: SpeechListenOptions(
        localeId: _tamilSpeech ? 'ta_IN' : 'en_IN',
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
        listenFor: const Duration(minutes: 1),
        pauseFor: const Duration(seconds: 8),
      ),
    );
  }

  // Android's recognizer stops after a pause or about a minute; keep it going.
  void _onStatus(String status) {
    if (status == 'done' || status == 'notListening') _scheduleRestart();
  }

  void _scheduleRestart() {
    if (!_wantListening) return;
    _restart?.cancel();
    _restart = Timer(const Duration(milliseconds: 400), _listen);
  }

  void _analyze() {
    final text = _transcript;
    if (text.isEmpty) return;
    // Check the latest part of the conversation; scam lines are local.
    final window = text.length > 600 ? text.substring(text.length - 600) : text;
    final result = widget.engine.analyze(window);
    if (_worst == null || result.risk > _worst!.risk) {
      final escalated = result.verdict.index > (_worst?.verdict.index ?? 0);
      setState(() => _worst = result);
      // Vibrate instead of speaking: the caller would hear a spoken warning.
      if (escalated) HapticFeedback.heavyImpact();
    }
  }

  Future<void> _stop() async {
    _restart?.cancel();
    setState(() => _wantListening = false);
    await _speech.stop();
  }

  @override
  void dispose() {
    _restart?.cancel();
    _wantListening = false;
    _speech.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = _worst;
    final (color, message) = switch (r?.verdict) {
      Verdict.scam => (const Color(0xFFC62828), t('cg_scam')),
      Verdict.suspicious => (const Color(0xFFEF8F00), t('cg_suspicious')),
      _ => (const Color(0xFF2E7D32), t('cg_safe')),
    };
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(t('call_guard'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(t('cg_help')),
        if (_inCall)
          Card(
            color: const Color(0xFFFFF3E0),
            margin: const EdgeInsets.only(top: 12),
            child: Padding(padding: const EdgeInsets.all(12), child: Text(t('cg_in_call'))),
          ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('தமிழ்')),
            ButtonSegment(value: false, label: Text('English')),
          ],
          selected: {_tamilSpeech},
          onSelectionChanged: _wantListening ? null : (s) => setState(() => _tamilSpeech = s.first),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _wantListening ? _stop : _start,
          icon: Icon(_wantListening ? Icons.stop : Icons.hearing),
          label: Text(t(_wantListening ? 'cg_stop' : 'cg_start')),
        ),
        if (!_available)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(t('cg_unavailable'))),
        if (_wantListening) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          Text(t('cg_listening'), textAlign: TextAlign.center),
        ],
        if (r != null || _wantListening) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
            child: Text(message,
                style: textTheme.titleMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
          if (r != null)
            for (final reason in r.reasons)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.report_gmailerrorred, color: color),
                title: Text(_tamilSpeech ? reason.ta : reason.en),
              ),
          if (r != null && r.verdict != Verdict.safe)
            Card(
              color: const Color(0xFFFFF3E0),
              child: Padding(padding: const EdgeInsets.all(12), child: Text(t('helpline'))),
            ),
        ],
        if (_transcript.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(t('cg_heard'), style: textTheme.titleSmall),
          Text(_transcript, maxLines: 8, overflow: TextOverflow.ellipsis),
        ],
        const SizedBox(height: 16),
        Text(t('cg_privacy'), style: textTheme.bodySmall),
      ]),
    );
  }
}
