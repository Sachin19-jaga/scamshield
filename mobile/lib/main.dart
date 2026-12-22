import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';
import 'package:url_launcher/url_launcher.dart';

import 'background.dart';
import 'call_guard.dart';

import 'engine/engine.dart';
import 'engine/ocr_choice.dart';
import 'engine/upi.dart';
import 'scan_page.dart';
import 'theme.dart';

void main() => runApp(const ScamShieldApp());

/// Entry point for automatic protection (ScamNotificationListener.kt starts it by name).
/// It must live in main.dart: the engine resolves a named entry point in the main library.
@pragma('vm:entry-point')
Future<void> notificationMain() => runNotificationEngine();

class ScamShieldApp extends StatelessWidget {
  const ScamShieldApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ScamShield',
      debugShowCheckedModeBanner: false,
      theme: Silk.theme(),
      home: const HomePage(),
    );
  }
}

/// UI text in English and Tamil.
const _strings = <String, (String, String)>{
  'title': ('ScamShield', 'ஸ்கேம்ஷீல்ட்'),
  'tagline': ('Your shield against scams · மோசடிக்கு எதிரான கவசம்', 'மோசடிக்கு எதிரான உங்கள் கவசம் · ScamShield'),
  'check_title': ('Check a message', 'செய்தியைச் சரிபார்க்கவும்'),
  'protect_on_title': ('Protected', 'பாதுகாப்பு இயங்குகிறது'),
  'protect_off_title': ('Protection is off', 'பாதுகாப்பு முடக்கத்தில்'),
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
  'looks_like': ('This looks like', 'இது இதைப் போல் தெரிகிறது'),
  'links': ('Links in this message', 'இந்த செய்தியில் உள்ள லிங்குகள்'),
  'risk': ('Risk', 'அபாயம்'),
  'speak': ('Read aloud', 'சத்தமாக படி'),
  'helpline': ('Lost money? Call 1930 (National Cyber Crime Helpline) at once, or report at cybercrime.gov.in',
      'பணம் இழந்தீர்களா? உடனே 1930 ஐ அழைக்கவும் (தேசிய சைபர் குற்ற உதவி எண்) அல்லது cybercrime.gov.in இல் புகார் செய்யவும்'),
  'screenshot': ('Screenshot', 'படம்'),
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
  'protect_on': ('Automatic protection is on. New WhatsApp and SMS messages are checked on your phone.',
      'தானியங்கி பாதுகாப்பு இயங்குகிறது. புதிய WhatsApp, SMS செய்திகள் உங்கள் போனிலேயே சரிபார்க்கப்படுகின்றன.'),
  'protect_off': ('Turn on automatic protection to check new WhatsApp and SMS messages as they arrive.',
      'புதிய WhatsApp, SMS செய்திகளை வந்தவுடன் சரிபார்க்க தானியங்கி பாதுகாப்பை இயக்கவும்.'),
  'turn_on': ('Turn on', 'இயக்கு'),
  'restricted_help': ('Still off? Android blocks this for apps installed from a file ("Restricted setting"). '
          'Open App info, tap ⋮ at the top right, choose "Allow restricted settings", then tap Turn on again.',
      'இன்னும் இயங்கவில்லையா? கோப்பிலிருந்து நிறுவிய செயலிகளுக்கு Android இதைத் தடுக்கிறது ("Restricted setting"). '
          'App info திறந்து, மேலே வலதுபுறம் ⋮ அழுத்தி, "Allow restricted settings" தேர்வு செய்து, மீண்டும் இயக்கு அழுத்தவும்.'),
  'open_app_info': ('Open App info', 'App info திற'),
  'protect_help': ('On the next screen, allow "Notification access" for ScamShield.',
      'அடுத்த திரையில் ScamShield க்கு "Notification access" அனுமதி கொடுக்கவும்.'),
  'family': ('Family contact', 'குடும்பத் தொடர்பு'),
  'family_help': ('Who should you tell when you get a scam message?', 'மோசடி செய்தி வந்தால் யாரிடம் சொல்ல வேண்டும்?'),
  'family_name': ('Name', 'பெயர்'),
  'family_phone': ('Phone number', 'தொலைபேசி எண்'),
  'save': ('Save', 'சேமி'),
  'cancel': ('Cancel', 'ரத்து'),
  'tell_family': ('Tell family', 'குடும்பத்தினரிடம் சொல்'),
  'family_sms': ('ScamShield: I got a message that looks like a scam. Please call me before I do anything.',
      'ஸ்கேம்ஷீல்ட்: எனக்கு மோசடி போன்ற ஒரு செய்தி வந்துள்ளது. நான் எதுவும் செய்யும் முன் என்னை அழைக்கவும்.'),
  'call_guard': ('Call Guard', 'அழைப்பு பாதுகாவலர்'),
  'cg_help': ('Use this on a second phone or tablet next to a call on speaker, or after a call: say what the caller told you. '
          'ScamShield listens for scam lines and warns you here.',
      'ஸ்பீக்கரில் உள்ள அழைப்பின் அருகே இன்னொரு போனில் பயன்படுத்தவும், அல்லது அழைப்பு முடிந்ததும் அழைத்தவர் சொன்னதை சொல்லவும். '
          'மோசடி வார்த்தைகளைக் கேட்டு இங்கே எச்சரிக்கும்.'),
  'cg_in_call': ('A call is active on this phone. Android does not let other apps hear the microphone during a call, '
          'so use Call Guard on another phone, or after the call.',
      'இந்த போனில் அழைப்பு நடக்கிறது. அழைப்பின் போது மற்ற செயலிகள் மைக்ரோஃபோனைக் கேட்க Android அனுமதிப்பதில்லை. '
          'எனவே இன்னொரு போனில் அல்லது அழைப்புக்குப் பிறகு பயன்படுத்தவும்.'),
  'cg_start': ('Start listening', 'கேட்கத் தொடங்கு'),
  'cg_stop': ('Stop', 'நிறுத்து'),
  'cg_listening': ('Listening…', 'கேட்கிறது…'),
  'cg_heard': ('Heard', 'கேட்டது'),
  'cg_unavailable': ('Speech recognition is not available on this phone.', 'இந்த போனில் பேச்சு அறிதல் இல்லை.'),
  'cg_scam': ('HANG UP NOW. This call sounds like a scam.', 'உடனே அழைப்பைத் துண்டிக்கவும். இது மோசடி அழைப்பு போல் தெரிகிறது.'),
  'cg_suspicious': ('Be careful. Do not share any OTP or PIN, and do not send money.',
      'கவனம். OTP, PIN எதையும் பகிர வேண்டாம், பணம் அனுப்ப வேண்டாம்.'),
  'cg_safe': ('No scam lines heard so far.', 'இதுவரை மோசடி வார்த்தைகள் கேட்கவில்லை.'),
  'cg_privacy': ("Nothing is recorded or saved. Your phone's speech service turns speech into text and may use the internet.",
      'எதுவும் பதிவு செய்யப்படுவதில்லை. உங்கள் போனின் பேச்சு சேவை பேச்சை உரையாக மாற்றுகிறது; இணையத்தைப் பயன்படுத்தலாம்.'),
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

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _controller = TextEditingController();
  final _tts = FlutterTts();
  late final Future<ScamEngine> _engine = loadEngine();
  Analysis? _result;
  bool _tamil = true;
  bool _busy = false;
  String? _sourceNote; // which _strings key explains where the checked text came from
  bool? _protectionOn; // null until known (or not on Android)
  bool _triedProtection = false; // the user went to the settings at least once
  String _familyName = '';
  String _familyPhone = '';

  static const _protection = MethodChannel('scamshield/protection');

  String t(String key) => _tamil ? _strings[key]!.$2 : _strings[key]!.$1;

  /// Text shared from another app, or selected there via "ScamShield" (see MainActivity.kt).
  static const _share = MethodChannel('scamshield/share');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshProtection();
    _loadFamily();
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

  // ---- automatic protection

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The user may have just come back from the Notification access settings.
    if (state == AppLifecycleState.resumed) _refreshProtection();
  }

  Future<void> _refreshProtection() async {
    try {
      final on = await _protection.invokeMethod<bool>('isEnabled');
      if (mounted) setState(() => _protectionOn = on);
    } catch (_) {
      // Not running on Android.
    }
  }

  Future<void> _turnOnProtection() async {
    setState(() => _triedProtection = true);
    _snack(t('protect_help'));
    await _protection.invokeMethod<void>('requestNotificationPermission');
    await _protection.invokeMethod<void>('openSettings');
  }

  // ---- family alert

  Future<void> _loadFamily() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _familyName = prefs.getString('family_name') ?? '';
      _familyPhone = prefs.getString('family_phone') ?? '';
    });
  }

  Future<bool> _editFamily() async {
    final name = TextEditingController(text: _familyName);
    final phone = TextEditingController(text: _familyPhone);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t('family')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t('family_help')),
          TextField(controller: name, decoration: InputDecoration(labelText: t('family_name'))),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(labelText: t('family_phone')),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t('save'))),
        ],
      ),
    );
    if (saved != true || phone.text.trim().isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('family_name', name.text.trim());
    await prefs.setString('family_phone', phone.text.trim());
    await _loadFamily();
    return true;
  }

  /// Opens the SMS app with a ready message. The user presses Send themselves.
  Future<void> _tellFamily() async {
    if (_familyPhone.isEmpty && !await _editFamily()) return;
    final message = _controller.text.trim();
    final quoted = message.length > 300 ? '${message.substring(0, 300)}…' : message;
    // Encode by hand: Uri(queryParameters:) turns spaces into "+", which SMS apps show as is.
    final body = Uri.encodeComponent('${t('family_sms')}\n\n"$quoted"');
    final uri = Uri.parse('sms:${Uri.encodeComponent(_familyPhone)}?body=$body');
    if (!await launchUrl(uri)) _snack(t('image_failed'));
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
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SilkAppBar(
        title: t('title'),
        subtitle: t('tagline'),
        actions: [
          IconButton(
            tooltip: t('family'),
            onPressed: _editFamily,
            icon: const Icon(Icons.family_restroom, color: Silk.goldLight),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Silk.goldLight,
                side: const BorderSide(color: Silk.gold),
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: const StadiumBorder(),
              ),
              onPressed: () => setState(() => _tamil = !_tamil),
              child: Text(_tamil ? 'English' : 'தமிழ்'),
            ),
          ),
        ],
      ),
      body: FutureBuilder<ScamEngine>(
        future: _engine,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Could not load the detector: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final textTheme = Theme.of(context).textTheme;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              if (_protectionOn != null) _protectionCard(context),
              const SizedBox(height: 14),
              SectionTitle(t('check_title')),
              OrnateCard(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TextField(
                    controller: _controller,
                    minLines: 4,
                    maxLines: 8,
                    decoration: InputDecoration(hintText: t('hint')),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _check,
                        icon: const Icon(Icons.shield, color: Silk.goldLight),
                        label: Text(t('check')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _paste,
                      style: OutlinedButton.styleFrom(minimumSize: const Size(52, 52), padding: EdgeInsets.zero),
                      child: Tooltip(message: t('paste'), child: const Icon(Icons.content_paste)),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _controller.clear();
                        _result = null;
                        _sourceNote = null;
                      }),
                      style: OutlinedButton.styleFrom(minimumSize: const Size(52, 52), padding: EdgeInsets.zero),
                      child: Tooltip(message: t('clear'), child: const Icon(Icons.close)),
                    ),
                  ]),
                ]),
              ),
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Medallion(
                    icon: Icons.image_search,
                    label: t('screenshot'),
                    onTap: _busy ? null : _pickScreenshot,
                  ),
                ),
                Expanded(
                  child: Medallion(
                    icon: Icons.qr_code_scanner,
                    label: t('scan'),
                    onTap: _busy ? null : _scanQr,
                  ),
                ),
                Expanded(
                  child: Medallion(
                    icon: Icons.phone_in_talk,
                    label: t('call_guard'),
                    onTap: () async {
                      final engine = await _engine;
                      if (!context.mounted) return;
                      await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => CallGuardPage(engine: engine, t: t, tamil: _tamil),
                      ));
                    },
                  ),
                ),
              ]),
              if (_busy) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
                const SizedBox(height: 6),
                Text(t('reading'), textAlign: TextAlign.center),
              ],
              const SizedBox(height: 16),
              if (_sourceNote != null && _result != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(t(_sourceNote!), style: textTheme.bodySmall),
                ),
              if (_result != null)
                _ResultCard(
                  result: _result!,
                  t: t,
                  tamil: _tamil,
                  onSpeak: _speak,
                  onTellFamily: _tellFamily,
                  familyName: _familyName,
                ),
              if (_result == null) ...[
                SectionTitle(t('try')),
                for (final ex in _examples)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          _controller.text = ex;
                          _check();
                        },
                        child: OrnateCard(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                          child: Row(children: [
                            const Icon(Icons.format_quote, color: Silk.gold),
                            const SizedBox(width: 10),
                            Expanded(child: Text(ex, maxLines: 2, overflow: TextOverflow.ellipsis)),
                            const Icon(Icons.chevron_right, color: Silk.gold),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _protectionCard(BuildContext context) {
    final on = _protectionOn!;
    final accent = on ? Silk.safe : Silk.maroon;
    return OrnateCard(
      padding: const EdgeInsets.all(14),
      // Button under the text, so long Tamil text gets the full width.
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.1),
              border: Border.all(color: Silk.gold),
            ),
            child: Icon(on ? Icons.verified_user : Icons.shield_outlined, color: accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t(on ? 'protect_on_title' : 'protect_off_title'), style: Silk.heading(16, color: accent)),
              const SizedBox(height: 2),
              Text(t(on ? 'protect_on' : 'protect_off')),
            ]),
          ),
        ]),
        if (!on) ...[
          const SizedBox(height: 12),
          FilledButton(onPressed: _turnOnProtection, child: Text(t('turn_on'))),
        ],
        if (!on && _triedProtection) ...[
          const SizedBox(height: 12),
          Text(t('restricted_help'), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 6),
          OutlinedButton(
            onPressed: () => _protection.invokeMethod<void>('openAppInfo'),
            child: Text(t('open_app_info')),
          ),
        ],
      ]),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    required this.t,
    required this.tamil,
    required this.onSpeak,
    required this.onTellFamily,
    required this.familyName,
  });

  final Analysis result;
  final String Function(String) t;
  final bool tamil;
  final VoidCallback onSpeak;
  final VoidCallback onTellFamily;
  final String familyName;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (result.verdict) {
      Verdict.scam => (Silk.scam, Icons.gpp_bad),
      Verdict.suspicious => (Silk.suspicious, Icons.warning_amber_rounded),
      Verdict.safe => (Silk.safe, Icons.verified_user),
    };
    final textTheme = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      VerdictBanner(color: color, icon: icon, message: t(result.verdict.name), risk: result.risk),
      const SizedBox(height: 14),
      OrnateCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: result.verdict != Verdict.safe && result.scamTypes.isNotEmpty
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(t('looks_like'), style: textTheme.bodySmall),
                      const SizedBox(height: 2),
                      Text(tamil ? result.scamTypes.first.ta : result.scamTypes.first.en,
                          style: Silk.heading(17, color: color)),
                    ])
                  : Text('${t('risk')}: ${(result.risk * 100).round()}%', style: Silk.heading(16, color: color)),
            ),
            IconButton.outlined(
              tooltip: t('speak'),
              onPressed: onSpeak,
              style: IconButton.styleFrom(side: const BorderSide(color: Silk.gold), foregroundColor: Silk.maroon),
              icon: const Icon(Icons.volume_up),
            ),
          ]),
          if (result.reasons.isNotEmpty) ...[
            const SizedBox(height: 6),
            SectionTitle(t('why')),
            for (final r in result.reasons)
              ReasonLine(
                text: tamil ? r.ta : r.en,
                color: color,
                icon: r.source == 'link' ? Icons.link : null,
              ),
          ],
          if (result.links.isNotEmpty) ...[
            const SizedBox(height: 6),
            SectionTitle(t('links')),
            for (final l in result.links)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  const Icon(Icons.public, size: 18, color: Silk.gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l.domain.isEmpty ? l.url : l.domain, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(l.url, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodySmall),
                    ]),
                  ),
                  Text('${(l.risk * 100).round()}%',
                      style: TextStyle(color: Silk.verdictColor(l.risk >= 0.6 ? 'scam' : l.risk >= 0.3 ? 'suspicious' : 'safe'),
                          fontWeight: FontWeight.w700)),
                ]),
              ),
          ],
        ]),
      ),
      if (result.upi case final upi?) ...[
        const SizedBox(height: 12),
        OrnateCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.currency_rupee, color: Silk.gold),
              const SizedBox(width: 8),
              Expanded(child: Text(t('upi_title'), style: Silk.heading(16, color: Silk.maroon))),
            ]),
            const SizedBox(height: 8),
            if (upi.payeeName.isNotEmpty) _kv(t('payee'), upi.payeeName),
            _kv(t('upi_id'), upi.payeeAddress),
            if (upi.amount != null) _kv(t('amount'), '₹${upi.amount!.toStringAsFixed(2)}'),
            if (upi.note.isNotEmpty) _kv(t('note'), upi.note),
          ]),
        ),
      ],
      if (result.verdict != Verdict.safe) ...[
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onTellFamily,
          icon: const Icon(Icons.sms_outlined),
          label: Text(familyName.isEmpty ? t('tell_family') : '${t('tell_family')}: $familyName'),
        ),
        const SizedBox(height: 12),
        OrnateCard(
          color: const Color(0xFFFFF4E0),
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.support_agent, color: Silk.maroon),
            const SizedBox(width: 12),
            Expanded(child: Text(t('helpline'))),
          ]),
        ),
      ],
      const SizedBox(height: 14),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.lock_outline, size: 14, color: Silk.inkSoft),
        const SizedBox(width: 6),
        Flexible(child: Text(t('private'), style: textTheme.bodySmall, textAlign: TextAlign.center)),
      ]),
    ]);
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text.rich(TextSpan(children: [
          TextSpan(text: '$k: ', style: const TextStyle(color: Silk.inkSoft)),
          TextSpan(text: v, style: const TextStyle(fontWeight: FontWeight.w600)),
        ])),
      );
}
