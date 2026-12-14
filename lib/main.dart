// Meri Awaz — write or type, translate, and hear it spoken.
// Handwriting: Google ML Kit Digital Ink (on-device, works offline after model download)
// Translation: Google ML Kit On-Device Translation
// Speech: phone's own Text-to-Speech voices (hi-IN etc. for a native Indian accent)

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart'
    as mk;
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

void main() => runApp(const MeriAwazApp());

const plum = Color(0xFF3D1252);
const coral = Color(0xFFFF5A4E);
const gold = Color(0xFFFFB627);

class Lang {
  final String name, native, inkCode, ttsCode;
  final TranslateLanguage tl;
  const Lang(this.name, this.native, this.inkCode, this.ttsCode, this.tl);
  String get label => name == native ? name : '$name · $native';
}

const langs = <Lang>[
  Lang('Hindi', 'हिन्दी', 'hi-IN', 'hi-IN', TranslateLanguage.hindi),
  Lang('English', 'English', 'en-US', 'en-IN', TranslateLanguage.english),
  Lang('Marathi', 'मराठी', 'mr-IN', 'mr-IN', TranslateLanguage.marathi),
  Lang('Bengali', 'বাংলা', 'bn-IN', 'bn-IN', TranslateLanguage.bengali),
  Lang('Gujarati', 'ગુજરાતી', 'gu-IN', 'gu-IN', TranslateLanguage.gujarati),
  Lang('Tamil', 'தமிழ்', 'ta-IN', 'ta-IN', TranslateLanguage.tamil),
  Lang('Telugu', 'తెలుగు', 'te-IN', 'te-IN', TranslateLanguage.telugu),
  Lang('Kannada', 'ಕನ್ನಡ', 'kn-IN', 'kn-IN', TranslateLanguage.kannada),
  Lang('Urdu', 'اردو', 'ur-PK', 'ur-IN', TranslateLanguage.urdu),
  Lang('German', 'Deutsch', 'de-DE', 'de-DE', TranslateLanguage.german),
  Lang('French', 'Français', 'fr-FR', 'fr-FR', TranslateLanguage.french),
  Lang('Spanish', 'Español', 'es-ES', 'es-ES', TranslateLanguage.spanish),
  Lang('Arabic', 'العربية', 'ar', 'ar-SA', TranslateLanguage.arabic),
];

const phrases = [
  'Hello, how are you?',
  'Please help me',
  'I need water',
  'Where is the washroom?',
  'Thank you very much',
  'Please speak slowly',
  'I don\'t understand',
  'Call a doctor',
];

class MeriAwazApp extends StatelessWidget {
  const MeriAwazApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Meri Awaz',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: plum, primary: plum, secondary: coral),
          scaffoldBackgroundColor: const Color(0xFFFFF7EE),
          useMaterial3: true,
        ),
        home: const HomePage(),
      );
}

class P {
  final double x, y;
  final int t;
  P(this.x, this.y, this.t);
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Lang from = langs[1]; // English
  Lang to = langs[0]; // Hindi
  final text = TextEditingController();
  final tts = FlutterTts();

  final List<List<P>> strokes = [];
  List<P>? current;
  Size padSize = Size.zero;
  Timer? pause;
  List<String> alternatives = [];
  String lastInserted = '';

  String? translation;
  Lang? translationLang;
  String status = '';
  bool busy = false;
  double rate = 0.4; // Android: 0.5 = normal, lower = slower

  @override
  void initState() {
    super.initState();
    tts.awaitSpeakCompletion(true);
    _prepare();
  }

  @override
  void dispose() {
    pause?.cancel();
    tts.stop();
    super.dispose();
  }

  void say(String s) => setState(() => status = s);

  // ---------- models ----------
  Future<void> _prepare() async {
    await _ensureInk(from);
  }

  Future<void> _ensureInk(Lang l) async {
    final m = mk.DigitalInkRecognizerModelManager();
    if (!await m.isModelDownloaded(l.inkCode)) {
      say('Downloading ${l.name} handwriting model (one time)…');
      final ok = await m.downloadModel(l.inkCode, isWifiRequired: false);
      say(ok ? '' : 'Could not download the ${l.name} handwriting model. Check internet.');
    }
  }

  Future<void> _ensureTr(Lang l) async {
    final m = OnDeviceTranslatorModelManager();
    if (!await m.isModelDownloaded(l.tl.bcpCode)) {
      say('Downloading ${l.name} translation model (one time)…');
      await m.downloadModel(l.tl.bcpCode, isWifiRequired: false);
    }
  }

  // ---------- handwriting ----------
  void _start(Offset o) {
    pause?.cancel();
    current = [P(o.dx, o.dy, DateTime.now().millisecondsSinceEpoch)];
    setState(() => strokes.add(current!));
  }

  void _move(Offset o) {
    if (current == null) return;
    setState(() => current!.add(P(o.dx, o.dy, DateTime.now().millisecondsSinceEpoch)));
  }

  void _end() {
    current = null;
    pause?.cancel();
    // Recognise automatically when the user stops writing for a moment
    pause = Timer(const Duration(milliseconds: 900), _recognise);
  }

  Future<void> _recognise() async {
    if (strokes.isEmpty) return;
    final ink = mk.Ink();
    ink.strokes = strokes.map((s) {
      final st = mk.Stroke();
      st.points = s.map((p) => mk.StrokePoint(x: p.x, y: p.y, t: p.t)).toList();
      return st;
    }).toList();
    final recogniser = mk.DigitalInkRecognizer(languageCode: from.inkCode);
    try {
      await _ensureInk(from);
      final before = text.text;
      final pre = before.length > 20 ? before.substring(before.length - 20) : before;
      final cands = await recogniser.recognize(
        ink,
        context: mk.DigitalInkRecognitionContext(
          preContext: pre,
          writingArea: mk.WritingArea(width: padSize.width, height: padSize.height),
        ),
      );
      if (cands.isEmpty) return say('Could not read that — try writing a bit larger.');
      final best = cands.first.text;
      final sep = before.isEmpty || before.endsWith(' ') || before.endsWith('\n') ? '' : ' ';
      setState(() {
        text.text = '$before$sep$best';
        lastInserted = best;
        alternatives = cands.map((c) => c.text).toSet().take(5).toList();
        strokes.clear();
        status = '';
      });
    } catch (e) {
      say('Handwriting error: $e');
    } finally {
      await recogniser.close();
    }
  }

  void _pickAlternative(String alt) {
    final t = text.text;
    if (lastInserted.isNotEmpty && t.endsWith(lastInserted)) {
      setState(() {
        text.text = t.substring(0, t.length - lastInserted.length) + alt;
        lastInserted = alt;
      });
    }
  }

  // ---------- translate & speak ----------
  Future<void> _translate() async {
    final src = text.text.trim();
    if (src.isEmpty) return say('Write or type something first.');
    setState(() => busy = true);
    try {
      String out = src;
      if (from.tl != to.tl) {
        await _ensureTr(from);
        await _ensureTr(to);
        say('Translating…');
        final tr = OnDeviceTranslator(sourceLanguage: from.tl, targetLanguage: to.tl);
        out = await tr.translateText(src);
        await tr.close();
      }
      setState(() {
        translation = out;
        translationLang = to;
        status = '';
      });
      await _speak(out, to);
    } catch (e) {
      say('Translation error: $e');
    } finally {
      setState(() => busy = false);
    }
  }

  Future<void> _speak(String s, Lang l) async {
    if (s.trim().isEmpty) return;
    await tts.stop();
    final ok = await tts.isLanguageAvailable(l.ttsCode);
    if (ok != true) {
      say('No ${l.name} voice on this phone. Install it in Settings → Text-to-speech.');
    }
    await tts.setLanguage(l.ttsCode);
    await tts.setSpeechRate(rate);
    await tts.setPitch(1.0);
    await tts.speak(s);
  }

  void _swap() => setState(() {
        final f = from;
        from = to;
        to = f;
        _ensureInk(from);
      });

  void _showBig() => Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: plum,
          appBar: AppBar(backgroundColor: plum, foregroundColor: Colors.white),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(translation ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ));

  // ---------- UI ----------
  Widget _langPicker(String label, Lang value, ValueChanged<Lang> onChanged) => Expanded(
        child: DropdownButtonFormField<Lang>(
          value: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
          items: [for (final l in langs) DropdownMenuItem(value: l, child: Text(l.label, overflow: TextOverflow.ellipsis))],
          onChanged: (l) => l == null ? null : onChanged(l),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: plum,
        foregroundColor: Colors.white,
        title: const Text('Meri Awaz', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          PopupMenuButton<double>(
            icon: const Icon(Icons.speed),
            tooltip: 'Speaking speed',
            initialValue: rate,
            onSelected: (r) => setState(() => rate = r),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0.3, child: Text('Very slow')),
              PopupMenuItem(value: 0.4, child: Text('Slow')),
              PopupMenuItem(value: 0.5, child: Text('Normal')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(children: [
              _langPicker('I write in', from, (l) => setState(() {
                    from = l;
                    _ensureInk(l);
                  })),
              IconButton(onPressed: _swap, icon: const Icon(Icons.swap_horiz)),
              _langPicker('Translate to', to, (l) => setState(() => to = l)),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: text,
              minLines: 2,
              maxLines: 5,
              style: const TextStyle(fontSize: 20),
              decoration: InputDecoration(
                hintText: 'Your words appear here — or type',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.backspace_outlined),
                  tooltip: 'Clear text',
                  onPressed: () => setState(() {
                    text.clear();
                    alternatives = [];
                    translation = null;
                  }),
                ),
              ),
            ),
            if (alternatives.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  const Padding(padding: EdgeInsets.only(top: 8), child: Text('Did you mean:')),
                  for (final a in alternatives)
                    ActionChip(
                      label: Text(a, style: const TextStyle(fontSize: 17)),
                      backgroundColor: a == lastInserted ? gold.withOpacity(.35) : null,
                      onPressed: () => _pickAlternative(a),
                    ),
                ]),
              ),
            const SizedBox(height: 12),
            // Writing pad
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 300,
                color: Colors.white,
                child: LayoutBuilder(builder: (context, c) {
                  padSize = Size(c.maxWidth, c.maxHeight);
                  return GestureDetector(
                    onPanStart: (d) => _start(d.localPosition),
                    onPanUpdate: (d) => _move(d.localPosition),
                    onPanEnd: (_) => _end(),
                    child: CustomPaint(
                      size: padSize,
                      painter: PadPainter(strokes),
                      child: strokes.isEmpty
                          ? Center(
                              child: Text('✍  Write one word or phrase here\nit is read when you pause',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey.shade400, fontSize: 18)))
                          : null,
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 8),
            Row(children: [
              OutlinedButton.icon(
                  onPressed: () => setState(() => strokes.isNotEmpty ? strokes.removeLast() : null),
                  icon: const Icon(Icons.undo),
                  label: const Text('Undo')),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                  onPressed: () => setState(() => text.text += ' '),
                  icon: const Icon(Icons.space_bar),
                  label: const Text('Space')),
              const Spacer(),
              OutlinedButton(onPressed: () => setState(() => strokes.clear()), child: const Text('Clear pad')),
            ]),
            if (status.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(status, style: const TextStyle(color: Colors.black54))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: plum, minimumSize: const Size.fromHeight(56)),
                  onPressed: () => _speak(text.text, from),
                  icon: const Icon(Icons.volume_up),
                  label: const Text('Speak'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: coral, minimumSize: const Size.fromHeight(56)),
                  onPressed: busy ? null : _translate,
                  icon: busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.translate),
                  label: Text('Translate to ${to.name}', style: const TextStyle(fontSize: 17)),
                ),
              ),
            ]),
            if (translation != null) ...[
              const SizedBox(height: 14),
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Translation · ${translationLang!.name}', style: const TextStyle(color: Colors.black54)),
                    const SizedBox(height: 6),
                    SelectableText(translation!, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, children: [
                      FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: plum),
                          onPressed: () => _speak(translation!, translationLang!),
                          icon: const Icon(Icons.volume_up),
                          label: const Text('Play')),
                      OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: translation!));
                            say('Copied.');
                          },
                          icon: const Icon(Icons.copy),
                          label: const Text('Copy')),
                      OutlinedButton.icon(onPressed: _showBig, icon: const Icon(Icons.fullscreen), label: const Text('Show big')),
                    ]),
                  ]),
                ),
              ),
            ],
            const SizedBox(height: 18),
            const Text('Quick phrases', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in phrases)
                ActionChip(
                  label: Text(p),
                  onPressed: () {
                    setState(() {
                      from = langs[1];
                      text.text = p;
                    });
                    _translate();
                  },
                ),
            ]),
          ],
        ),
      ),
    );
  }
}

class PadPainter extends CustomPainter {
  final List<List<P>> strokes;
  PadPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    // baseline guide
    final guide = Paint()
      ..color = const Color(0xFFECE4EE)
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(16, size.height * .7), Offset(size.width - 16, size.height * .7), guide);

    final pen = Paint()
      ..color = const Color(0xFF22142D)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.isEmpty) continue;
      final path = Path()..moveTo(s.first.x, s.first.y);
      for (var i = 1; i < s.length; i++) {
        path.lineTo(s[i].x, s[i].y);
      }
      if (s.length == 1) path.lineTo(s.first.x + .1, s.first.y);
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(covariant PadPainter old) => true;
}
