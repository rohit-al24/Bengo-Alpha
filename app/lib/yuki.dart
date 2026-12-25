part of 'main.dart';

class Yuki extends StatefulWidget {
  const Yuki({super.key, required this.host, required this.focus});
  final Hub host;
  final int focus;
  @override
  State<Yuki> createState() => _YukiState();
}

// Measure three frequency bands of the actual 16 kHz mono PCM stream.
// Two one-pole low-pass filters split the voice at about 300 and 1800 Hz.
class VoiceEnergy {
  double bass = 0, mid = 0, air = 0, _low = 0, _wide = 0;
  double get power => math.min(1.0, bass + mid + air);
  double read(Uint8List bytes) {
    final samples = ByteData.sublistView(bytes);
    double a = 0, b = 0, c = 0;
    final n = bytes.length ~/ 2;
    if (n == 0) return 0;
    for (int i = 0; i < n; i++) {
      final v = samples.getInt16(2 * i, Endian.little) / 32768;
      _low += .111 * (v - _low);
      _wide += .507 * (v - _wide);
      a += _low * _low;
      b += (_wide - _low) * (_wide - _low);
      c += (v - _wide) * (v - _wide);
    }
    double band(double e, double previous) =>
        previous * .32 + .68 * math.min(1.0, math.sqrt(e / n) * 10);
    bass = band(a, bass);
    mid = band(b, mid);
    air = band(c, air);
    return math.sqrt((a + b + c) / n);
  }
}

class _YukiState extends State<Yuki>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  Hub get h => widget.host;
  bool get online => h.data['ai'] == true;
  final recorder = AudioRecorder();
  final tts = FlutterTts();
  final log = <Obj>[];
  final energy = VoiceEnergy();
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );
  late final morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  );
  bool listening = false, speaking = false, pending = false, changing = false;
  int generation = 0;
  bool? micAllowed;
  Future<bool>? checkingMic;
  String? failure;
  bool opening = false;
  String get micHelp => kIsWeb
      ? 'Allow Microphone in site settings, then tap to retry. Use HTTPS or localhost.'
      : 'Allow Microphone in app settings, then tap to retry.';
  Future<bool> requestMic() =>
      checkingMic ??= permission().whenComplete(() => checkingMic = null);
  Future<bool> permission() async {
    bool allowed = false;
    try {
      allowed = await recorder.hasPermission(request: true);
    } catch (_) {
      // Some web engines support getUserMedia but not querying microphone permission.
      allowed = kIsWeb;
    }
    if (mounted) setState(() => micAllowed = allowed);
    return allowed;
  }

  Future<void> enterYuki() async {
    if (!mounted) return;
    unawaited(requestMic());
    if (!online) {
      try {
        final fresh = await h.api('me').timeout(const Duration(seconds: 6));
        if (!mounted) return;
        h.data['ai'] = fresh['ai'];
      } catch (_) {
        return;
      }
    }
    if (mounted && online && !listening && !changing && generation == 0) {
      unawaited(send());
    }
  }

  Timer? limit, silence;
  Future<Uint8List>? audio;
  Obj? reply;
  ui.FragmentShader? inkShader;
  Size glyphSize = Size.zero;
  String get greeting => widget.focus != 0
      ? 'Give me a memory trick for this and ask me to use it.'
      : 'Start a short speaking lesson. Review something I missed or introduce one new word.';
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadInk();
    h.tts.stop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(enterYuki());
    });
  }

  Future<void> loadInk() async {
    try {
      final program = await ui.FragmentProgram.fromAsset('assets/ink.frag');
      if (mounted) setState(() => inkShader = program.fragmentShader());
    } catch (e) {
      debugPrint('Using soft ink fallback: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      clock.stop();
    } else if (!clock.isAnimating) {
      clock.repeat();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      generation++;
      limit?.cancel();
      silence?.cancel();
      if (listening) recorder.cancel();
      tts.stop();
      setState(() {
        listening = false;
        speaking = false;
        pending = false;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    generation++;
    limit?.cancel();
    silence?.cancel();
    recorder.dispose();
    tts.stop();
    inkShader?.dispose();
    clock.dispose();
    morph.dispose();
    super.dispose();
  }

  Future<void> toggle() async {
    if (changing || (pending && !opening)) return;
    if (pending && opening) {
      setState(() {
        pending = false;
        opening = false;
      });
    }
    changing = true;
    final turn = ++generation;
    try {
      if (listening) {
        limit?.cancel();
        silence?.cancel();
        setState(() => listening = false);
        await recorder.stop();
        final bytes = await audio!.timeout(const Duration(seconds: 3));
        if (!mounted || turn != generation) return;
        if (!online) {
          h.toast('Voice preview only. Connect AI in Studio to talk.');
          return;
        }
        if (bytes.length < 3200) {
          h.toast('Speak a little longer.');
          return;
        }
        unawaited(send(base64Encode(wave(bytes))));
      } else {
        final allowed = await requestMic();
        if (!mounted || generation != turn || !allowed) return;
        setState(() {
          speaking = false;
          failure = null;
        });
        try {
          await tts.stop();
        } catch (_) {}

        if (!mounted || generation != turn) return;
        final stream = await recorder.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: 16000,
            numChannels: 1,
          ),
        );
        if (!mounted || generation != turn) {
          if (mounted) await recorder.cancel();
          return;
        }
        setState(() {
          listening = true;
          reply = null;

          morph.reset();
        });
        audio = stream
            .fold<BytesBuilder>(BytesBuilder(), (builder, chunk) {
              if (!mounted || !listening || generation != turn) return builder;
              final volume = energy.read(chunk);
              if (online) builder.add(chunk);
              if (volume > .014) {
                silence?.cancel();
                silence = Timer(const Duration(milliseconds: 1350), toggle);
              }
              if (!clock.isAnimating) setState(() {});
              return builder;
            })
            .then((b) => b.takeBytes());
        limit = Timer(const Duration(seconds: 16), toggle);
      }
    } catch (e) {
      if (mounted && turn == generation) {
        setState(() {
          listening = false;
          micAllowed = false;
        });
        h.toast(
          'Could not open the microphone. Check your input device and permission.',
        );
      }
    } finally {
      changing = false;
    }
  }

  Future<void> send([String? clip]) async {
    final turn = ++generation;
    setState(() {
      pending = true;
      opening = clip == null;
      failure = null;
    });
    try {
      final result = await h.api('tutor', {
        if (widget.focus != 0) 'focus': widget.focus,
        'history': log.expand((e) => [e['input'], e['reply']['jp']]).toList(),
        if (clip == null) 'text': greeting else 'audio': clip,
      });
      if (!mounted || turn != generation) return;
      log.add(result);
      if (log.length > 4) log.removeAt(0);
      final x = result['reply'] as Obj;
      final target = term(x);
      final painter = wordPainter(target);
      final size = painter.size;
      painter.dispose();
      setState(() {
        reply = x;
        pending = false;
        speaking = true;
        glyphSize = size;
      });
      if (MediaQuery.disableAnimationsOf(context)) {
        morph.value = 1;
      } else {
        morph.forward(from: 0);
      }
      try {
        await tts.setLanguage('ja-JP');
        await tts.setSpeechRate(.43);
        await tts.awaitSpeakCompletion(true);
        if (!mounted || turn != generation) return;
        await tts.speak(x['kana']).timeout(const Duration(seconds: 40));
      } catch (_) {
        if (mounted && turn == generation) {
          h.toast('Japanese audio is unavailable.');
        }
      }
    } catch (e) {
      if (mounted && turn == generation) setState(() => failure = e.toString());
    } finally {
      if (mounted && turn == generation) {
        setState(() {
          pending = false;
          speaking = false;
        });
      }
    }
  }

  Widget _voiceHint(IconData icon, String text) => Semantics(
    liveRegion: true,
    child: Container(
      key: ValueKey(text),
      constraints: const BoxConstraints(maxWidth: 430),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xeaffffff),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: jade, size: 19),
          gap(8),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  String term(Obj x) {
    final word = (x['term'] ?? '').toString().trim();
    if (word.isNotEmpty) return word;
    return (x['jp'] as String)
        .split(RegExp('[、。？！]'))
        .first
        .characters
        .take(10)
        .toString();
  }

  TextPainter wordPainter(String text) => TextPainter(
    text: TextSpan(text: text, style: wordPainterStyle),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  Widget build(BuildContext context) {
    const tabs = ['Today', 'Path', 'Yuki', 'Play', 'Friends'];
    final x = reply;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) h.back();
      },
      child: Scaffold(
        backgroundColor: const Color(0xfffaf9ff),
        extendBody: true,
        bottomNavigationBar: dock(tabs, 2, (i) {
          if (i == 2) {
            toggle();
          } else {
            h.tab(tabs[i]);
          }
        }, recording: listening),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final maxW = math.min(680.0, box.maxWidth - 44);
              final scale = math.min(1.0, maxW / math.max(1, glyphSize.width));
              final space = box.maxHeight * .40;
              return Semantics(
                button: true,
                label: listening
                    ? 'Finish speaking'
                    : online
                    ? 'Speak to Yuki. Short audio is sent for transcription.'
                    : 'Preview voice-reactive smoke',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: toggle,
                  onLongPress: listening
                      ? () async {
                          generation++;
                          silence?.cancel();
                          limit?.cancel();
                          setState(() => listening = false);
                          await recorder.cancel();
                        }
                      : null,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: CustomPaint(
                          painter: Vapor(
                            clock,
                            morph,
                            energy,
                            listening,
                            pending,
                            speaking,
                            inkShader,
                            space,
                          ),
                        ),
                      ),
                      if (x != null)
                        AnimatedBuilder(
                          animation: morph,
                          builder: (context, child) {
                            final v = Curves.easeOut.transform(
                              ((morph.value - .30) / .70).clamp(0.0, 1.0),
                            );
                            return Opacity(
                              opacity: v,
                              child: ImageFiltered(
                                enabled: v < 1,
                                imageFilter: ui.ImageFilter.blur(
                                  sigmaX: 18 * (1 - v),
                                  sigmaY: 12 * (1 - v),
                                ),
                                child: v >= 1
                                    ? child
                                    : ColorFiltered(
                                        colorFilter: ColorFilter.mode(
                                          Colors.white.withValues(
                                            alpha:
                                                1 -
                                                Curves.easeInOut.transform(
                                                  ((morph.value - .47) / .4)
                                                      .clamp(0.0, 1.0),
                                                ),
                                          ),
                                          BlendMode.srcATop,
                                        ),
                                        child: child,
                                      ),
                              ),
                            );
                          },
                          child: SingleChildScrollView(
                            key: ValueKey(log.last),
                            padding: EdgeInsets.only(
                              top: math.max(
                                0,
                                space - glyphSize.height * scale / 2,
                              ),
                              bottom: 94,
                            ),
                            child: Center(
                              child: SizedBox(
                                width: maxW,
                                child: Column(
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        term(x),
                                        textScaler: TextScaler.noScaling,
                                        style: wordPainterStyle,
                                      ),
                                    ),
                                    if (term(x) != x['jp']) ...[
                                      gap(9),
                                      Text(
                                        x['jp'],
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 23,
                                          color: ink,
                                          fontWeight: FontWeight.w700,
                                          height: 1.55,
                                        ),
                                      ),
                                    ],
                                    if (x['kana'] != x['jp']) ...[
                                      gap(7),
                                      Text(
                                        x['kana'],
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xff116f82),
                                          fontSize: 16,
                                          height: 1.55,
                                        ),
                                      ),
                                    ],
                                    gap(19),
                                    Text(
                                      h.meaning(x),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xff453960),
                                        fontSize: 17,
                                        height: 1.55,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        left: 18,
                        right: 18,
                        bottom: 14,
                        child: Center(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: micAllowed == false
                                ? _voiceHint(Icons.mic_off_rounded, micHelp)
                                : micAllowed == null
                                ? _voiceHint(
                                    Icons.mic_none_rounded,
                                    'Allow microphone access to speak',
                                  )
                                : listening
                                ? _voiceHint(
                                    Icons.graphic_eq_rounded,
                                    'Listening · Tap to finish',
                                  )
                                : pending
                                ? _voiceHint(
                                    Icons.auto_awesome_rounded,
                                    opening
                                        ? 'Yuki is preparing · Tap to speak'
                                        : 'Yuki is thinking…',
                                  )
                                : failure != null
                                ? _voiceHint(
                                    Icons.info_outline_rounded,
                                    '$failure Tap to speak again.',
                                  )
                                : x == null
                                ? _voiceHint(
                                    Icons.mic_rounded,
                                    online
                                        ? 'Tap to speak'
                                        : 'Tap for mic preview · AI is off',
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

const wordPainterStyle = TextStyle(
  fontFamily: 'BenJP',
  fontSize: 88,
  height: 1.35,
  fontWeight: FontWeight.w900,
  color: Color(0xff6133d8),
);

class Vapor extends CustomPainter {
  final AnimationController clock, morph;
  final VoiceEnergy energy;
  final bool listening, pending, speaking;
  final ui.FragmentShader? shader;
  final double anchor;
  Vapor(
    this.clock,
    this.morph,
    this.energy,
    this.listening,
    this.pending,
    this.speaking,
    this.shader,
    this.anchor,
  ) : super(repaint: Listenable.merge([clock, morph]));
  @override
  bool shouldRepaint(Vapor old) => true;
  @override
  void paint(Canvas c, Size s) {
    // Keep the noise field continuous across repeats of the animation clock.
    final t =
        (clock.lastElapsedDuration?.inMicroseconds ?? 0) *
        (math.pi * 8 / Duration.microsecondsPerMinute);
    final v = morph.value;
    final voice = listening
        ? energy.power
        : pending
        ? .45
        : speaking
        ? .18
        : .0;
    final focus = Curves.easeInOut.transform((v / .48).clamp(0.0, 1.0));
    final reveal = Curves.easeInOut.transform(
      ((v - .45) / .55).clamp(0.0, 1.0),
    );
    final width = math.min(s.width * 1.15, s.height * 1.13);
    final height = width * .84;
    final center = Offset(
      s.width * .5,
      s.height * .5 + (anchor - s.height * .5) * focus,
    );
    final bounds = Offset.zero & s;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.lerp(const Color(0xffcfc5f4), const Color(0xffaaa0d7), focus)!,
          const Color(0xffede9fb),
          const Color(0xfffaf9ff),
        ],
        stops: const [0, .59, 1],
      ).createShader(Rect.fromCircle(center: center, radius: width * .67));
    c.drawRect(bounds, paint);
    paint.shader = null;
    c.drawCircle(
      Offset(s.width * .75, s.height * .23),
      width * .105,
      paint..color = const Color(0x11ff7492),
    );
    c.save();
    c.clipRect(bounds);
    c.translate(center.dx, center.dy);
    c.scale(1 - .25 * reveal, 1 - .69 * reveal);
    c.translate(-width / 2, -height / 2);
    final area = Rect.fromLTWH(0, 0, width, height);
    final ink = shader;
    if (ink != null) {
      ink
        ..setFloat(0, width)
        ..setFloat(1, height)
        ..setFloat(2, t)
        ..setFloat(3, voice)
        ..setFloat(4, listening ? energy.air : 0)
        ..setFloat(5, focus);
      c.drawRect(area, Paint()..shader = ink);
    } else {
      for (int i = 0; i < 18; i++) {
        final a = i * 2.4 + t * (i.isEven ? .31 : -.27);
        final pos = Offset(
          width * (.5 + .23 * math.cos(a)),
          height * (.5 + .22 * math.sin(a * 1.45)),
        );
        final r = width * (.21 + voice * .07 + .046 * math.sin(a * 2));
        final tint = i < 6
            ? const Color(0xff9363ee)
            : i < 12
            ? const Color(0xffff8dbb)
            : Colors.white;
        final color = Color.lerp(tint, Colors.white, focus)!;
        paint
          ..color = Colors.white
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: .72), color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: pos, radius: r));
        c.drawCircle(pos, r, paint);
      }
    }
    c.restore();
    if (reveal > 0) {
      c.drawRect(
        bounds,
        Paint()
          ..color = const Color(0xfffaf9ff).withValues(alpha: reveal * .83),
      );
    }
  }
}
