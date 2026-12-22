import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'engine/engine.dart';
import 'theme.dart';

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
    final (color, message, icon) = switch (r?.verdict) {
      Verdict.scam => (Silk.scam, t('cg_scam'), Icons.call_end),
      Verdict.suspicious => (Silk.suspicious, t('cg_suspicious'), Icons.warning_amber_rounded),
      _ => (Silk.safe, t('cg_safe'), Icons.hearing),
    };
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: SilkAppBar(title: t('call_guard')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 28), children: [
        OrnateCard(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.record_voice_over, color: Silk.gold),
            const SizedBox(width: 12),
            Expanded(child: Text(t('cg_help'))),
          ]),
        ),
        if (_inCall)
          OrnateCard(
            color: const Color(0xFFFFF4E0),
            margin: const EdgeInsets.only(top: 12),
            child: Text(t('cg_in_call')),
          ),
        const SizedBox(height: 16),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('தமிழ்')),
            ButtonSegment(value: false, label: Text('English')),
          ],
          selected: {_tamilSpeech},
          onSelectionChanged: _wantListening ? null : (s) => setState(() => _tamilSpeech = s.first),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _wantListening ? _stop : _start,
          icon: Icon(_wantListening ? Icons.stop_circle_outlined : Icons.hearing, color: Silk.goldLight),
          label: Text(t(_wantListening ? 'cg_stop' : 'cg_start')),
        ),
        if (!_available)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text(t('cg_unavailable'))),
        if (_wantListening) ...[
          const SizedBox(height: 14),
          const LinearProgressIndicator(),
          const SizedBox(height: 6),
          Text(t('cg_listening'), textAlign: TextAlign.center, style: Silk.heading(14, color: Silk.maroon)),
        ],
        if (r != null || _wantListening) ...[
          const SizedBox(height: 16),
          VerdictBanner(color: color, icon: icon, message: message),
          if (r != null && r.reasons.isNotEmpty) ...[
            const SizedBox(height: 12),
            OrnateCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final reason in r.reasons)
                  ReasonLine(text: _tamilSpeech ? reason.ta : reason.en, color: color),
              ]),
            ),
          ],
          if (r != null && r.verdict != Verdict.safe)
            OrnateCard(
              color: const Color(0xFFFFF4E0),
              margin: const EdgeInsets.only(top: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.support_agent, color: Silk.maroon),
                const SizedBox(width: 12),
                Expanded(child: Text(t('helpline'))),
              ]),
            ),
        ],
        if (_transcript.isNotEmpty) ...[
          const SizedBox(height: 8),
          SectionTitle(t('cg_heard')),
          OrnateCard(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.format_quote, color: Silk.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Text(_transcript,
                    maxLines: 8,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontStyle: FontStyle.italic, height: 1.45)),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lock_outline, size: 14, color: Silk.inkSoft),
          const SizedBox(width: 6),
          Expanded(child: Text(t('cg_privacy'), style: textTheme.bodySmall)),
        ]),
      ]),
    );
  }
}
