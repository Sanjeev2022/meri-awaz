// Meri Awaz — write or type, translate, and hear it spoken.
// Handwriting: Google ML Kit Digital Ink (on-device)
// Translation: Google ML Kit On-Device Translation
// Speech: phone's own Text-to-Speech voices (hi-IN etc. for a native Indian accent)

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart'
    as mk;
import 'package:google_mlkit_translation/google_mlkit_translation.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  runApp(const MeriAwazApp());
}

// ---------- design tokens ----------
const violet = Color(0xFF6C2BD9);
const magenta = Color(0xFFE0457B);
const amber = Color(0xFFFFB627);
const brandGradient = LinearGradient(
  colors: [violet, magenta],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

class Lang {
  final String name, native, inkCode, ttsCode;
  final TranslateLanguage tl;
  const Lang(this.name, this.native, this.inkCode, this.ttsCode, this.tl);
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

  ThemeData _theme(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: violet, brightness: b, primary: dark ? const Color(0xFFB794FF) : violet);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF120D1C) : const Color(0xFFF6F3FB),
      cardTheme: CardThemeData(
        elevation: 0,
        color: dark ? const Color(0xFF1E1729) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        margin: EdgeInsets.zero,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
        side: BorderSide.none,
        backgroundColor: dark ? const Color(0xFF2A2138) : const Color(0xFFEDE6FA),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Meri Awaz',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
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
  Lang from = langs[1];
  Lang to = langs[0];
  final text = TextEditingController();
  final tts = FlutterTts();

  final List<List<P>> strokes = [];
  List<P>? current;
  Size padSize = Size.zero;
  Timer? pause;
  List<String> alternatives = [];
  String lastInserted = '';
  bool reading = false;

  String? translation;
  Lang? translationLang;
  String status = '';
  bool busy = false;
  bool speaking = false;
  double rate = 0.4;

  @override
  void initState() {
    super.initState();
    tts.awaitSpeakCompletion(true);
    tts.setStartHandler(() => setState(() => speaking = true));
    tts.setCompletionHandler(() => setState(() => speaking = false));
    tts.setCancelHandler(() => setState(() => speaking = false));
    _ensureInk(from);
  }

  @override
  void dispose() {
    pause?.cancel();
    tts.stop();
    super.dispose();
  }

  void say(String s) => setState(() => status = s);

  void toast(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(s),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ));

  // ---------- models ----------
  Future<void> _ensureInk(Lang l) async {
    final m = mk.DigitalInkRecognizerModelManager();
    if (!await m.isModelDownloaded(l.inkCode)) {
      say('Getting ${l.name} handwriting ready…');
      final ok = await m.downloadModel(l.inkCode, isWifiRequired: false);
      say(ok ? '' : 'Couldn\'t download ${l.name} handwriting. Check internet.');
    }
  }

  Future<void> _ensureTr(Lang l) async {
    final m = OnDeviceTranslatorModelManager();
    if (!await m.isModelDownloaded(l.tl.bcpCode)) {
      say('Getting ${l.name} translation ready…');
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
    setState(() => reading = true);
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
      if (cands.isEmpty) return say('Couldn\'t read that — try writing a bit larger.');
      HapticFeedback.lightImpact();
      final best = cands.first.text;
      final sep = before.isEmpty || before.endsWith(' ') || before.endsWith('\n') ? '' : ' ';
      setState(() {
        text.text = '$before$sep$best';
        lastInserted = best;
        alternatives = cands.map((c) => c.text).toSet().take(6).toList();
        strokes.clear();
        status = '';
      });
    } catch (e) {
      say('Handwriting error: $e');
    } finally {
      await recogniser.close();
      if (mounted) setState(() => reading = false);
    }
  }

  void _pickAlternative(String alt) {
    final t = text.text;
    if (lastInserted.isNotEmpty && t.endsWith(lastInserted)) {
      HapticFeedback.selectionClick();
      setState(() {
        text.text = t.substring(0, t.length - lastInserted.length) + alt;
        lastInserted = alt;
      });
    }
  }

  // ---------- translate & speak ----------
  Future<void> _translate() async {
    final src = text.text.trim();
    if (src.isEmpty) return toast('Write or type something first');
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      String out = src;
      if (from.tl != to.tl) {
        await _ensureTr(from);
        await _ensureTr(to);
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
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _speak(String s, Lang l) async {
    if (s.trim().isEmpty) return toast('Nothing to speak yet');
    if (speaking) {
      await tts.stop();
      setState(() => speaking = false);
      return;
    }
    final ok = await tts.isLanguageAvailable(l.ttsCode);
    if (ok != true) toast('Install the ${l.name} voice in Settings → Text-to-speech for a native accent');
    await tts.setLanguage(l.ttsCode);
    await tts.setSpeechRate(rate);
    await tts.setPitch(1.0);
    await tts.speak(s);
  }

  void _swap() {
    HapticFeedback.selectionClick();
    setState(() {
      final f = from;
      from = to;
      to = f;
      if (translation != null) {
        text.text = translation!;
        translation = null;
      }
    });
    _ensureInk(from);
  }

  Future<Lang?> _chooseLang(String title, Lang current) => showModalBottomSheet<Lang>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (ctx) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .7),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final l in langs)
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: l == current ? violet : Theme.of(ctx).chipTheme.backgroundColor,
                        foregroundColor: l == current ? Colors.white : null,
                        child: Text(l.native.characters.first),
                      ),
                      title: Text(l.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: l.name == l.native ? null : Text(l.native),
                      trailing: l == current ? const Icon(Icons.check_circle, color: violet) : null,
                      onTap: () => Navigator.pop(ctx, l),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      );

  void _showBig() => Navigator.of(context).push(PageRouteBuilder(
        opaque: false,
        pageBuilder: (_, __, ___) => GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            decoration: const BoxDecoration(gradient: brandGradient),
            padding: const EdgeInsets.all(28),
            alignment: Alignment.center,
            child: Material(
              color: Colors.transparent,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(translation ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 46, fontWeight: FontWeight.w800, height: 1.2)),
                const SizedBox(height: 28),
                const Text('Tap anywhere to close', style: TextStyle(color: Colors.white70)),
              ]),
            ),
          ),
        ),
        transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
      ));

  // ---------- UI ----------
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sub = cs.onSurface.withValues(alpha: .6);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Gradient header with language switcher
          SliverToBoxAdapter(
            child: Container(
              decoration: const BoxDecoration(
                gradient: brandGradient,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
              ),
              padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 14, 12, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .2), borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.record_voice_over_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Meri Awaz',
                        style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -.5)),
                  ),
                  PopupMenuButton<double>(
                    icon: const Icon(Icons.tune_rounded, color: Colors.white),
                    tooltip: 'Speaking speed',
                    initialValue: rate,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    onSelected: (r) => setState(() => rate = r),
                    itemBuilder: (_) => const [
                      PopupMenuItem(enabled: false, child: Text('Speaking speed')),
                      PopupMenuItem(value: 0.3, child: Text('🐢  Very slow')),
                      PopupMenuItem(value: 0.4, child: Text('🙂  Slow')),
                      PopupMenuItem(value: 0.5, child: Text('⚡  Normal')),
                    ],
                  ),
                ]),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(22)),
                  child: Row(children: [
                    Expanded(child: _langButton('I write in', from, () async {
                      final l = await _chooseLang('I write in', from);
                      if (l != null) {
                        setState(() => from = l);
                        _ensureInk(l);
                      }
                    })),
                    Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      child: IconButton(onPressed: _swap, icon: const Icon(Icons.swap_horiz_rounded, color: violet)),
                    ),
                    Expanded(child: _langButton('Translate to', to, () async {
                      final l = await _chooseLang('Translate to', to);
                      if (l != null) setState(() => to = l);
                    })),
                  ]),
                ),
              ]),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
            sliver: SliverList.list(children: [
              // Text card
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: TextField(
                        controller: text,
                        minLines: 2,
                        maxLines: 5,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Your words appear here…',
                          hintStyle: TextStyle(color: sub),
                        ),
                      ),
                    ),
                    Column(children: [
                      IconButton(
                        tooltip: 'Speak',
                        onPressed: () => _speak(text.text, from),
                        icon: const Icon(Icons.volume_up_rounded),
                      ),
                      IconButton(
                        tooltip: 'Clear',
                        onPressed: () => setState(() {
                          text.clear();
                          alternatives = [];
                          translation = null;
                        }),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ]),
                  ]),
                ),
              ),

              // Alternatives
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                child: alternatives.length > 1
                    ? Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: SizedBox(
                          height: 44,
                          child: ListView(scrollDirection: Axis.horizontal, children: [
                            for (final a in alternatives)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(a, style: const TextStyle(fontSize: 17)),
                                  selected: a == lastInserted,
                                  showCheckmark: false,
                                  selectedColor: amber.withValues(alpha: .45),
                                  onSelected: (_) => _pickAlternative(a),
                                ),
                              ),
                          ]),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
              const SizedBox(height: 14),

              // Writing pad
              Card(
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  height: 320,
                  child: Stack(children: [
                    LayoutBuilder(builder: (context, c) {
                      padSize = Size(c.maxWidth, c.maxHeight);
                      return GestureDetector(
                        onPanStart: (d) => _start(d.localPosition),
                        onPanUpdate: (d) => _move(d.localPosition),
                        onPanEnd: (_) => _end(),
                        child: CustomPaint(
                          size: padSize,
                          painter: PadPainter(strokes, dark),
                        ),
                      );
                    }),
                    if (strokes.isEmpty && !reading)
                      IgnorePointer(
                        child: Center(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.draw_rounded, size: 40, color: sub.withValues(alpha: .35)),
                            const SizedBox(height: 8),
                            Text('Write a word in ${from.name}',
                                style: TextStyle(color: sub.withValues(alpha: .6), fontSize: 18, fontWeight: FontWeight.w600)),
                            Text('pause and it appears above', style: TextStyle(color: sub.withValues(alpha: .45))),
                          ]),
                        ),
                      ),
                    if (reading)
                      const Positioned(top: 14, left: 14, child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))),
                    // floating toolbar
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withValues(alpha: .9),
                          borderRadius: BorderRadius.circular(40),
                        ),
                        child: Row(children: [
                          IconButton(
                              tooltip: 'Undo',
                              onPressed: () => setState(() {
                                    if (strokes.isNotEmpty) strokes.removeLast();
                                  }),
                              icon: const Icon(Icons.undo_rounded)),
                          IconButton(
                              tooltip: 'Space',
                              onPressed: () => setState(() => text.text += ' '),
                              icon: const Icon(Icons.space_bar_rounded)),
                          IconButton(
                              tooltip: 'Clear pad',
                              onPressed: () => setState(() => strokes.clear()),
                              icon: const Icon(Icons.layers_clear_rounded)),
                        ]),
                      ),
                    ),
                  ]),
                ),
              ),

              if (status.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10, left: 4),
                  child: Row(children: [
                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(status, style: TextStyle(color: sub))),
                  ]),
                ),

              // Result
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: translation == null
                    ? const SizedBox.shrink()
                    : Padding(
                        key: ValueKey(translation),
                        padding: const EdgeInsets.only(top: 16),
                        child: Container(
                          decoration: BoxDecoration(gradient: brandGradient, borderRadius: BorderRadius.circular(28)),
                          padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(translationLang!.name.toUpperCase(),
                                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                            const SizedBox(height: 6),
                            SelectableText(translation!,
                                style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, height: 1.25)),
                            const SizedBox(height: 8),
                            Row(children: [
                              _roundBtn(speaking ? Icons.stop_rounded : Icons.volume_up_rounded, 'Play',
                                  () => _speak(translation!, translationLang!), filled: true),
                              _roundBtn(Icons.copy_rounded, 'Copy', () {
                                Clipboard.setData(ClipboardData(text: translation!));
                                toast('Copied');
                              }),
                              _roundBtn(Icons.open_in_full_rounded, 'Show big', _showBig),
                            ]),
                          ]),
                        ),
                      ),
              ),

              const SizedBox(height: 22),
              Text('Quick phrases', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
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
            ]),
          ),
        ],
      ),

      // Floating bottom action bar
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: SizedBox(
          height: 64,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: brandGradient,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [BoxShadow(color: violet.withValues(alpha: .35), blurRadius: 24, offset: const Offset(0, 8))],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(32),
                onTap: busy ? null : _translate,
                child: Center(
                  child: busy
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.translate_rounded, color: Colors.white),
                          const SizedBox(width: 10),
                          Text('Translate & speak in ${to.name}',
                              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                        ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _langButton(String label, Lang l, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 2),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(
                child: Text(l.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              const Icon(Icons.expand_more_rounded, color: Colors.white70, size: 20),
            ]),
          ]),
        ),
      );

  Widget _roundBtn(IconData icon, String tip, VoidCallback onTap, {bool filled = false}) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: filled ? Colors.white : Colors.white.withValues(alpha: .18),
          shape: const CircleBorder(),
          child: IconButton(tooltip: tip, onPressed: onTap, icon: Icon(icon, color: filled ? violet : Colors.white)),
        ),
      );
}

class PadPainter extends CustomPainter {
  final List<List<P>> strokes;
  final bool dark;
  PadPainter(this.strokes, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    // dotted grid
    final dot = Paint()..color = dark ? const Color(0xFF332A42) : const Color(0xFFE4DDF0);
    for (double y = 24; y < size.height; y += 24) {
      for (double x = 24; x < size.width; x += 24) {
        canvas.drawCircle(Offset(x, y), 1.2, dot);
      }
    }
    final pen = Paint()
      ..color = dark ? Colors.white : const Color(0xFF1C1430)
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.isEmpty) continue;
      final path = Path()..moveTo(s.first.x, s.first.y);
      for (var i = 1; i < s.length - 1; i++) {
        final mx = (s[i].x + s[i + 1].x) / 2, my = (s[i].y + s[i + 1].y) / 2;
        path.quadraticBezierTo(s[i].x, s[i].y, mx, my);
      }
      path.lineTo(s.last.x + (s.length == 1 ? .1 : 0), s.last.y);
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(covariant PadPainter old) => true;
}
