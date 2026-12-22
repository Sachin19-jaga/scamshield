import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';

import 'engine/engine.dart';
import 'engine/ocr_choice.dart';
import 'engine/upi.dart';
import 'scan_page.dart';

Future<ScamEngine> loadEngine() async {
  Future<String> a(String name) => rootBundle.loadString('assets/$name');
  return ScamEngine.fromJson(
    modelJson: await a('model.json'),
    rulesJson: await a('rules.json'),
    linksJson: await a('links.json'),
    normalizeJson: await a('normalize.json'),
  );
}

void main() => runApp(const ScamShieldApp());

class ScamShieldApp extends StatelessWidget {
  const ScamShieldApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ScamShield',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1E5AA8), useMaterial3: true),
      home: const HomePage(),
    );
  }
}

/// UI text in English and Tamil.
const _strings = <String, (String, String)>{
  'title': ('ScamShield', 'ஸ்கேம்ஷீல்ட்'),
  'hint': ('Paste or type a message to check', 'சரிபார்க்க செய்தியை ஒட்டவும் அல்லது தட்டச்சு செய்யவும்'),
  'check': ('Check message', 'சரிபார்'),
  'paste': ('Paste', 'ஒட்டு'),
  'clear': ('Clear', 'அழி'),
  'try': ('Try an example', 'உதாரணம்'),
  'scam': ('Scam! Do not reply, open links or pay.',
      'மோசடி! பதில் அளிக்க வேண்டாம், லிங்கை திறக்க வேண்டாம், பணம் அனுப்ப வேண்டாம்.'),
  'suspicious': ('Suspicious. Check with your bank or family before you act.',
      'சந்தேகத்திற்குரியது. செயல்படும் முன் வங்கி அல்லது குடும்பத்தினரிடம் சரிபார்க்கவும்.'),
  'safe': ('Looks safe. Still, never share your OTP or PIN.',
      'பாதுகாப்பானதாகத் தெரிகிறது. இருந்தாலும் OTP அல்லது PIN ஐ பகிர வேண்டாம்.'),
  'why': ('Why?', 'ஏன்?'),
  'links': ('Links in this message', 'இந்த செய்தியில் உள்ள லிங்குகள்'),
  'risk': ('Risk', 'அபாயம்'),
  'speak': ('Read aloud', 'சத்தமாக படி'),
  'helpline': ('Lost money? Call 1930 (National Cyber Crime Helpline) at once, or report at cybercrime.gov.in',
      'பணம் இழந்தீர்களா? உடனே 1930 ஐ அழைக்கவும் (தேசிய சைபர் குற்ற உதவி எண்) அல்லது cybercrime.gov.in இல் புகார் செய்யவும்'),
  'screenshot': ('Screenshot', 'ஸ்கிரீன்ஷாட்'),
  'scan': ('Scan QR', 'QR ஸ்கேன்'),
  'scan_title': ('Point the camera at a QR code', 'QR குறியீட்டை நோக்கி கேமராவை காட்டவும்'),
  'reading': ('Reading the image…', 'படத்தை படிக்கிறது…'),
  'no_text': ('No text or QR code found in this image.', 'இந்த படத்தில் உரை அல்லது QR குறியீடு இல்லை.'),
  'image_failed': ('Could not read this image.', 'இந்த படத்தை படிக்க முடியவில்லை.'),
  'ocr_note': ('Text read from the image. Reading can make mistakes: check it matches the screenshot.',
      'படத்திலிருந்து உரை படிக்கப்பட்டது. படிப்பதில் பிழை இருக்கலாம்: ஸ்கிரீன்ஷாட்டுடன் சரிபார்க்கவும்.'),
  'qr_note': ('Checked the QR code.', 'QR குறியீடு சரிபார்க்கப்பட்டது.'),
  'upi_title': ('UPI payment in this QR code', 'இந்த QR குறியீட்டில் உள்ள UPI கட்டணம்'),
  'payee': ('Pays to', 'பணம் செல்லும் நபர்'),
  'upi_id': ('UPI ID', 'UPI ஐடி'),
  'amount': ('Amount', 'தொகை'),
  'note': ('Note', 'குறிப்பு'),
  'private': ('Checked on your phone. Nothing was sent anywhere.',
      'உங்கள் போனிலேயே சரிபார்க்கப்பட்டது. எதுவும் வெளியே அனுப்பப்படவில்லை.'),
};

const _examples = [
  'Dear customer, your SBI account will be blocked today. Update KYC: http://sbi-kyc-update.xyz',
  'உங்களுக்கு ரூ.5,000 திருப்பி அனுப்பப்பட்டுள்ளது. பணத்தைப் பெற உங்கள் UPI PIN ஐ உள்ளிடவும்.',
  'Amma idhu en puthu number. Avasarama Rs.3000 help12@ybl ku anuppunga',
  '482913 is your OTP for Rs.499 at Swiggy. Do not share this OTP with anyone. -HDFC',
];

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _controller = TextEditingController();
  final _tts = FlutterTts();
  late final Future<ScamEngine> _engine = loadEngine();
  Analysis? _result;
  bool _tamil = true;
  bool _busy = false;
  String? _sourceNote; // which _strings key explains where the checked text came from

  String t(String key) => _tamil ? _strings[key]!.$2 : _strings[key]!.$1;

  /// Text shared from another app, or selected there via "ScamShield" (see MainActivity.kt).
  static const _share = MethodChannel('scamshield/share');

  @override
  void initState() {
    super.initState();
    _share.setMethodCallHandler((call) async {
      if (call.method == 'shared') _handleShare(call.arguments);
    });
    _share.invokeMethod<Object?>('getInitialShare').then(_handleShare).catchError((_) {
      // No Android host (e.g. tests): nothing shared.
    });
  }

  /// [share] is {"kind": "text" | "image", "value": text or image file path}.
  void _handleShare(Object? share) {
    if (share is! Map) return;
    final value = share['value'];
    if (value is! String || value.isEmpty) return;
    if (share['kind'] == 'image') {
      _checkImage(value);
    } else {
      _checkText(value);
    }
  }

  void _checkText(String text) {
    _controller.text = text;
    _check();
  }

  Future<void> _check({String? sourceNote}) async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final engine = await _engine;
    setState(() {
      _result = engine.analyze(text);
      _sourceNote = sourceNote;
    });
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> _showQrResult(String raw) async {
    final engine = await _engine;
    setState(() {
      _controller.text = raw;
      _result = checkQr(raw, engine);
      _sourceNote = 'qr_note';
    });
  }

  Future<void> _scanQr() async {
    final raw = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => ScanPage(title: t('scan_title'))),
    );
    if (raw != null) await _showQrResult(raw);
  }

  Future<void> _pickScreenshot() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file != null) await _checkImage(file.path);
  }

  /// A QR code in the image wins; otherwise read the text with on-device OCR.
  Future<void> _checkImage(String path) async {
    setState(() => _busy = true);
    final scanner = MobileScannerController(autoStart: false, formats: const [BarcodeFormat.qrCode]);
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final capture = await scanner.analyzeImage(path);
      final qr = capture?.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
      if (qr != null && qr.isNotEmpty) {
        await _showQrResult(qr);
        return;
      }
      final mlkit = (await recognizer.processImage(InputImage.fromFilePath(path))).text;
      final (text, _) = chooseOcrText(mlkit: mlkit, tesseract: await _tesseract(path));
      if (text.isEmpty) {
        _snack(t('no_text'));
        return;
      }
      _controller.text = text;
      await _check(sourceNote: 'ocr_note');
    } catch (_) {
      _snack(t('image_failed'));
    } finally {
      await recognizer.close();
      await scanner.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Tamil-capable OCR. Returns '' if Tesseract fails, so ML Kit's result is still used.
  Future<String> _tesseract(String path) async {
    try {
      return await TesseractOcr.extractText(
        path,
        config: const OCRConfig(
          language: 'tam+eng',
          engine: OCREngine.tesseract,
          options: {TesseractConfig.preserveInterwordSpaces: '1'},
        ),
      );
    } catch (_) {
      return '';
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      _controller.text = data!.text!;
      await _check();
    }
  }

  Future<void> _speak() async {
    final r = _result;
    if (r == null) return;
    final parts = [t(r.verdict.name), for (final reason in r.reasons.take(3)) _tamil ? reason.ta : reason.en];
    await _tts.setLanguage(_tamil ? 'ta-IN' : 'en-IN');
    await _tts.setSpeechRate(0.45);
    await _tts.speak(parts.join('. '));
  }

  @override
  void dispose() {
    _controller.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('title')),
        actions: [
          TextButton(
            onPressed: () => setState(() => _tamil = !_tamil),
            child: Text(_tamil ? 'English' : 'தமிழ்'),
          ),
        ],
      ),
      body: FutureBuilder<ScamEngine>(
        future: _engine,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Could not load the detector: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _controller,
                minLines: 4,
                maxLines: 8,
                decoration: InputDecoration(hintText: t('hint'), border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _check,
                    icon: const Icon(Icons.shield_outlined),
                    label: Text(t('check')),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(onPressed: _paste, icon: const Icon(Icons.content_paste), label: Text(t('paste'))),
                IconButton(
                  tooltip: t('clear'),
                  onPressed: () => setState(() {
                    _controller.clear();
                    _result = null;
                    _sourceNote = null;
                  }),
                  icon: const Icon(Icons.clear),
                ),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _pickScreenshot,
                    icon: const Icon(Icons.image_search),
                    label: Text(t('screenshot')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _scanQr,
                    icon: const Icon(Icons.qr_code_scanner),
                    label: Text(t('scan')),
                  ),
                ),
              ]),
              if (_busy) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                Text(t('reading'), textAlign: TextAlign.center),
              ],
              const SizedBox(height: 16),
              if (_sourceNote != null && _result != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(t(_sourceNote!), style: Theme.of(context).textTheme.bodySmall),
                ),
              if (_result != null) _ResultCard(result: _result!, t: t, tamil: _tamil, onSpeak: _speak),
              if (_result == null) ...[
                Text(t('try'), style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                for (final ex in _examples)
                  Card(
                    child: ListTile(
                      dense: true,
                      title: Text(ex, maxLines: 2, overflow: TextOverflow.ellipsis),
                      onTap: () {
                        _controller.text = ex;
                        _check();
                      },
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.t, required this.tamil, required this.onSpeak});

  final Analysis result;
  final String Function(String) t;
  final bool tamil;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (result.verdict) {
      Verdict.scam => (const Color(0xFFC62828), Icons.dangerous),
      Verdict.suspicious => (const Color(0xFFEF8F00), Icons.warning_amber_rounded),
      Verdict.safe => (const Color(0xFF2E7D32), Icons.verified_user),
    };
    final textTheme = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(icon, color: Colors.white, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Text(t(result.verdict.name),
                style: textTheme.titleMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Text('${t('risk')}: ${(result.risk * 100).round()}%'),
        const SizedBox(width: 12),
        Expanded(
          child: LinearProgressIndicator(
            value: result.risk,
            color: color,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        IconButton(tooltip: t('speak'), onPressed: onSpeak, icon: const Icon(Icons.volume_up)),
      ]),
      if (result.upi case final upi?) ...[
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('upi_title'), style: textTheme.titleSmall),
              const SizedBox(height: 6),
              if (upi.payeeName.isNotEmpty) Text('${t('payee')}: ${upi.payeeName}'),
              Text('${t('upi_id')}: ${upi.payeeAddress}'),
              if (upi.amount != null) Text('${t('amount')}: ₹${upi.amount!.toStringAsFixed(2)}'),
              if (upi.note.isNotEmpty) Text('${t('note')}: ${upi.note}'),
            ]),
          ),
        ),
      ],
      if (result.reasons.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(t('why'), style: textTheme.titleSmall),
        for (final r in result.reasons)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(r.source == 'link' ? Icons.link : Icons.report_gmailerrorred, color: color),
            title: Text(tamil ? r.ta : r.en),
          ),
      ],
      if (result.links.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(t('links'), style: textTheme.titleSmall),
        for (final l in result.links)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(l.domain.isEmpty ? l.url : l.domain),
            subtitle: Text(l.url, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Text('${(l.risk * 100).round()}%'),
          ),
      ],
      if (result.verdict != Verdict.safe)
        Card(
          color: const Color(0xFFFFF3E0),
          margin: const EdgeInsets.only(top: 12),
          child: Padding(padding: const EdgeInsets.all(12), child: Text(t('helpline'))),
        ),
      const SizedBox(height: 12),
      Text(t('private'), style: textTheme.bodySmall, textAlign: TextAlign.center),
    ]);
  }
}
