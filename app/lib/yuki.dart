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
  Duration? spokenAt;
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

// 20 ms frames, independent of the microphone driver's packet boundaries.
class VoiceTurns {
  VoiceTurns(this.energy, this.onStart, this.onTurn);
  final VoiceEnergy energy;
  final VoidCallback onStart;
  final ValueChanged<Uint8List> onTurn;
  final _lead = <Uint8List>[];
  final _clip = BytesBuilder(copy: false);
  Uint8List _frame = Uint8List(640);
  int _offset = 0, _hits = 0, _quiet = 0;
  double _floor = .003;
  bool get active => _clip.isNotEmpty;

  void add(Uint8List bytes, {required bool playback}) {
    int i = 0;
    while (i < bytes.length) {
      final length = math.min(640 - _offset, bytes.length - i);
      _frame.setRange(_offset, _offset + length, bytes, i);
      i += length;
      _offset += length;
      if (_offset == 640) {
        final frame = _frame;
        _frame = Uint8List(640);
        _offset = 0;
        _process(frame, playback);
      }
    }
  }

  void _process(Uint8List frame, bool playback) {
    final rms = energy.read(frame);
    if (!active) {
      // Keep a short lead-in so quiet syllables before the trigger survive.
      _lead.add(frame);
      while (_lead.length > (playback ? 13 : 18)) {
        _lead.removeAt(0);
      }
      final threshold = math.max(
        playback ? .032 : .009,
        _floor * (playback ? 4 : 2.7),
      );
      if (rms > threshold) {
        _hits++;
      } else {
        _hits = math.max(0, _hits - 2);
        if (!playback) _floor += (rms - _floor) * .035;
      }
      if (_hits < (playback ? 11 : 6)) return;
      for (final part in _lead) {
        _clip.add(part);
      }
      _lead.clear();
      _hits = 0;
      onStart();
      return;
    }
    _clip.add(frame);
    _quiet = rms < math.max(.006, _floor * 1.7) ? _quiet + 1 : 0;
    if (_quiet >= 42 || _clip.length >= 640000) {
      final clip = _clip.takeBytes();
      // Retain 160 ms of the quiet tail. Cap each request at 20 seconds.
      final trim = math.max(0, _quiet - 8) * 640;
      _quiet = 0;
      onTurn(Uint8List.sublistView(clip, 0, clip.length - trim));
    }
  }
}

class _YukiState extends State<Yuki>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  Hub get h => widget.host;
  bool get online => h.data['ai'] == true;
  final recorder = AudioRecorder();
  final tts = FlutterTts();
  final log = <Obj>[];
  late final memoryKey =
      'yuki.${base64Url.encode(utf8.encode(defaultServer()))}.${h.me["id"]}';
  Future<void> remember() async {
    try {
      await store.write(
        key: memoryKey,
        value: jsonEncode({
          'at': DateTime.now().millisecondsSinceEpoch,
          'turns': log,
        }),
      );
    } catch (_) {
      /* Continue with this session if device storage is unavailable. */
    }
  }

  Future<void> recall() async {
    try {
      final saved = await store.read(key: memoryKey);
      if (saved == null || !mounted || generation != 0) return;
      final data = jsonDecode(saved);
      if (DateTime.now().millisecondsSinceEpoch - data['at'] >
          const Duration(days: 7).inMilliseconds) {
        await store.delete(key: memoryKey);
        return;
      }
      log.addAll(List<Obj>.from(data['turns']).take(4));
    } catch (_) {
      log.clear();
    }
  }

  Obj welcome() {
    final previous = log.lastOrNull?['reply']?['locale'] as String?;
    final locale = switch (previous?.split('-').first) {
      'ta' => 'ta-IN',
      'ja' => 'ja-JP',
      'en' => 'en-US',
      _ => h.lang == 'Tamil' ? 'ta-IN' : 'en-US',
    };
    final spoken = switch (locale) {
      'ta-IN' => 'வணக்கம்! இன்று என்ன கற்றுக்கொள்ளலாம்?',
      'ja-JP' => 'こんにちは！今日は何を勉強しましょうか？',
      _ => 'Hi! What shall we learn today?',
    };
    return {
      'term': 'こんにちは',
      'jp': '今日は何を勉強しましょうか？',
      'kana': 'きょうはなにをべんきょうしましょうか？',
      'ruby': {'今日': 'きょう', '何': 'なに', '勉強': 'べんきょう'},
      'spoken': spoken,
      'locale': locale,
      'welcome': true,
    };
  }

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
    final id = session;
    if (online) await recall();
    if (!mounted) return;
    if (!online) {
      try {
        final fresh = await h.api('me').timeout(const Duration(seconds: 6));
        if (!mounted) return;
        h.data['ai'] = fresh['ai'];
      } catch (_) {
        return;
      }
    }
    if (mounted && online && session == id && !listening && !changing) {
      await toggle();
    }
  }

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
    tts.setProgressHandler((text, start, end, word) {
      if (mounted && speaking) energy.spokenAt = clock.lastElapsedDuration;
    });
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

  StreamSubscription<Uint8List>? input;
  int session = 0;
  bool talking = false;
  DateTime echoUntil = DateTime(0);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(pause());
    }
  }

  Future<void> stopVoice() async {
    try {
      await tts.stop();
    } catch (_) {}
  }

  Future<void> pause([String? error]) async {
    session++;
    generation++;
    final stream = input;
    input = null;
    setState(() {
      listening = talking = speaking = pending = false;
      failure = error;
    });
    unawaited(stopVoice());
    await stream?.cancel();
    if (stream != null && mounted) await recorder.cancel();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    session++;
    generation++;
    input?.cancel();
    recorder.dispose();
    unawaited(stopVoice());
    inkShader?.dispose();
    clock.dispose();
    morph.dispose();
    super.dispose();
  }

  Future<void> toggle() async {
    if (changing) return;
    if (listening) {
      await pause();
      return;
    }
    changing = true;
    final id = ++session;
    bool current() => mounted && session == id;
    void lost() {
      if (current()) {
        unawaited(pause('Microphone disconnected. Tap to reconnect.'));
      }
    }

    try {
      if (!await requestMic() || !current()) return;
      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
          echoCancel: true,
          noiseSuppress: true,
          streamBufferSize: 2048,
        ),
      );
      if (!current()) {
        if (mounted) await recorder.cancel();
        return;
      }
      setState(() {
        listening = true;
        failure = null;
      });
      final turns = VoiceTurns(
        energy,
        () {
          // Invalidate pending network / speech callbacks before stopping playback.
          generation++;
          if (speaking) unawaited(stopVoice());
          setState(() {
            pending = speaking = false;
            talking = true;
            failure = null;
            reply = null;
            morph.reset();
          });
        },
        (bytes) {
          setState(() => talking = false);
          if (online) unawaited(send(base64Encode(wave(bytes))));
        },
      );
      input = stream.listen(
        (chunk) {
          if (!current()) return;
          turns.add(
            chunk,
            playback: speaking || DateTime.now().isBefore(echoUntil),
          );
        },
        onError: (Object _) => lost(),
        onDone: lost,
        cancelOnError: true,
      );
      if (online && generation == 0) {
        unawaited(send());
      }
    } catch (_) {
      lost();
    } finally {
      changing = false;
    }
  }

  Future<void> send([String? clip]) async {
    final turn = ++generation;
    setState(() {
      pending = true;

      failure = null;
    });
    try {
      final contextData = {
        if (widget.focus != 0) 'focus': widget.focus,
        'history': log
            .expand(
              (e) => [
                e['input'],
                '${e["reply"]["locale"] ?? ""} ${e["reply"]["spoken"] ?? ""} ${e["reply"]["jp"]}',
              ],
            )
            .map((s) => s.toString().characters.take(300).join())
            .toList(),
      };
      final opening = clip == null && widget.focus == 0;
      final result = opening
          ? <String, dynamic>{'reply': welcome()}
          : await h.api('tutor', {
              ...contextData,
              if (clip == null)
                'text': greeting
              else ...{
                'audio': clip,
                'live': true,
              },
            });
      if (!mounted || turn != generation) return;
      if (result['reply'] is! Obj) throw 'No coaching reply. Please try again.';
      if (!opening) {
        log.add(result);
        if (log.length > 4) log.removeAt(0);
        unawaited(remember());
      }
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
        await tts.awaitSpeakCompletion(true);
        final locale =
            x['locale'] as String? ?? (h.lang == 'Tamil' ? 'ta-IN' : 'en-US');
        final speech =
            x['spoken'] ?? (locale.startsWith('ta') ? x['ta'] : x['en']);
        for (final line in [
          (locale, speech as String),
          if (!opening) ('ja-JP', x['kana'] as String),
        ]) {
          if (!mounted || turn != generation) return;
          final language = line.$1.split('-').first;
          final available = await tts.isLanguageAvailable(line.$1);
          final selected = available == true ? line.$1 : language;
          if (available != true &&
              await tts.isLanguageAvailable(language) != true) {
            if (mounted && turn == generation) {
              h.toast('No ${line.$1} voice installed. Showing the text.');
            }
            continue;
          }
          if (!mounted || turn != generation) return;
          await tts.setLanguage(selected);
          await tts.setSpeechRate(language == 'ja' ? 0.43 : 0.50);
          if (!mounted || turn != generation) return;
          await tts.speak(line.$2).timeout(const Duration(seconds: 30));
        }
      } catch (_) {
        if (mounted && turn == generation) {
          h.toast('Voice unavailable. Showing the text.');
        }
      }
    } catch (e) {
      if (mounted && turn == generation) setState(() => failure = e.toString());
    } finally {
      if (mounted && turn == generation) {
        if (speaking) {
          echoUntil = DateTime.now().add(const Duration(milliseconds: 260));
        }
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
        floatingActionButtonLocation: FloatingActionButtonLocation.startTop,
        floatingActionButton: SafeArea(
          child: TextButton.icon(
            onPressed: () async {
              final resume = listening;
              await pause();
              if (!mounted) return;
              final id = session;
              await h.coachSettings(
                clearConversation: () async {
                  await store.delete(key: memoryKey);
                  log.clear();
                },
              );
              if (mounted && session == id) {
                setState(() {
                  reply = null;
                  morph.reset();
                });
                if (resume) await toggle();
              }
            },
            icon: const Icon(Icons.tune, size: 16),
            label: Text(h.me["coach"] ?? "Free talk"),
          ),
        ),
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
                    ? 'Pause microphone'
                    : online
                    ? 'Speak to Yuki. Short audio is sent for transcription.'
                    : 'Preview voice-reactive smoke',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: toggle,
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
                            key: ValueKey(x),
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
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (RegExp(
                                            '[一-龯々]',
                                          ).hasMatch(term(x)))
                                            txt(
                                              x['termKana'] ??
                                                  x['ruby']?[term(x)] ??
                                                  h.ruby[term(x)] ??
                                                  '',
                                              29,
                                              jade,
                                            ),
                                          Text(
                                            term(x),
                                            textScaler: TextScaler.noScaling,
                                            style: wordPainterStyle,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (term(x) != x['jp']) ...[
                                      gap(9),
                                      YukiReading(x, h.ruby),
                                    ],
                                    gap(19),
                                    Text(
                                      x['spoken'] ?? h.meaning(x),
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
                                : failure != null
                                ? _voiceHint(
                                    Icons.info_outline_rounded,
                                    listening
                                        ? '$failure Listening…'
                                        : failure!,
                                  )
                                : pending
                                ? _voiceHint(
                                    Icons.auto_awesome_rounded,
                                    'Thinking…',
                                  )
                                : speaking
                                ? _voiceHint(
                                    Icons.volume_up_rounded,
                                    'Yuki · Speak to interrupt',
                                  )
                                : listening
                                ? _voiceHint(
                                    Icons.mic_rounded,
                                    !online
                                        ? 'Mic preview · AI is off'
                                        : talking
                                        ? 'Listening…'
                                        : 'Speak any language · Tap to pause',
                                  )
                                : _voiceHint(
                                    Icons.mic_none_rounded,
                                    online
                                        ? 'Tap to start listening'
                                        : 'Tap for mic preview · AI is off',
                                  ),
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

class YukiReading extends StatelessWidget {
  const YukiReading(this.reply, this.dictionary, {super.key});
  final Obj reply, dictionary;
  @override
  Widget build(BuildContext context) {
    final jp = reply['jp'] as String;
    final groups = RegExp(
      r'[一-龯々]+|[^一-龯々]{1,8}',
    ).allMatches(jp).map((m) => m[0]!).toList();
    String? kana(String part) => reply['ruby']?[part] ?? dictionary[part];
    final missing = groups.any(
      (g) => RegExp('[一-龯々]').hasMatch(g) && kana(g) == null,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (missing) txt(reply['kana'], 13, jade),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            for (final g in groups)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!missing &&
                      kana(g) != null &&
                      RegExp('[一-龯々]').hasMatch(g))
                    txt(kana(g), 13, jade),
                  txt(g, 22, ink, FontWeight.w700),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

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
    final elapsed =
        (clock.lastElapsedDuration ?? Duration.zero) -
        (energy.spokenAt ?? Duration.zero);
    final pulse = math.exp(-elapsed.inMilliseconds.abs() / 220);
    final voice = speaking
        ? .24 + .46 * pulse + .1 * math.sin(19 * t)
        : pending
        ? .13 + .11 * math.sin(7 * t)
        : listening
        ? math.sqrt(energy.power)
        : .0;
    final focus = Curves.easeInOut.transform((v / .48).clamp(0.0, 1.0));
    final reveal = Curves.easeInOut.transform(
      ((v - .45) / .55).clamp(0.0, 1.0),
    );
    final width = math.min(s.width * 1.08, s.height * .85);
    final height = width * 1.11;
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
    c.save();
    c.clipRect(bounds);
    c.translate(center.dx, center.dy);
    c.scale(1 - .25 * reveal, 1 - .42 * reveal);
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
        ..setFloat(5, focus)
        ..setFloat(6, pending ? 1 : 0);
      c.drawRect(area, Paint()..shader = ink);
    } else {
      for (int i = 0; i < 18; i++) {
        final rise = (i / 6 + t * .36) % 1;
        final a = i * 2.4 + t * (pending ? 4 : 1);
        final pos = Offset(
          width * (.5 + (.09 + voice * .07) * math.sin(a + rise * 5)),
          height * (.65 - .52 * rise),
        );
        final r = width * (.23 + voice * .09) * (1 - rise * rise);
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
          ..color = const Color(
            0xfffaf9ff,
          ).withValues(alpha: reveal * (speaking ? .50 : .76)),
      );
    }
  }
}
