part of 'main.dart';

class Yuki extends StatefulWidget {
  const Yuki({super.key, required this.host, required this.focus});
  final Hub host;
  final int focus;
  @override
  State<Yuki> createState() => _YukiState();
}

class _YukiState extends State<Yuki> {
  Hub get h => widget.host;
  bool pending = false, speaking = false, listening = false;
  final ask = TextEditingController();
  final log = <Obj>[];
  final scroll = ScrollController();
  final tts = FlutterTts();
  String error = '';
  int playId = 0;
  bool get online => h.data['ai'] == true;
  String get greeting => widget.focus != 0
      ? 'Give me a memory trick for this and ask me to use it.'
      : 'Start a short speaking lesson. Review something I missed or introduce one new word.';
  @override
  void initState() {
    super.initState();
    h.tts.stop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (online) {
        send(text: greeting, automatic: true);
      } else {
        local();
      }
    });
  }

  @override
  void dispose() {
    playId++;
    tts.stop();
    ask.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> play(String kana) async {
    final stamp = ++playId;
    setState(() => speaking = true);
    try {
      await tts.stop();
      await tts.setLanguage('ja-JP');
      await tts.setSpeechRate(.43);
      await tts.awaitSpeakCompletion(true);
      if (!mounted || playId != stamp) return;
      final status = await tts.speak(kana).timeout(const Duration(seconds: 40));
      if (status == 0) throw 'No Japanese voice';
    } catch (_) {
      if (mounted && stamp == playId) {
        h.toast('Check your device’s Japanese voice, then tap Listen.');
      }
    } finally {
      if (mounted && stamp == playId) setState(() => speaking = false);
    }
  }

  void quiet() {
    playId++;
    tts.stop();
    if (mounted) setState(() => speaking = false);
  }

  void local() {
    final choices = <Obj>[
      ...h.content,
      ...h.deck,
      ...List<Obj>.from(h.data['due'] ?? []),
      for (final row in h.quiz['answers'] ?? []) row['item'],
    ];
    choices.sort((a, b) => (b['misses'] ?? 0).compareTo(a['misses'] ?? 0));
    final x =
        choices
            .where((x) => log.isEmpty && x['id'] == widget.focus)
            .firstOrNull ??
        choices
            .where((x) => !log.any((r) => r['reply']['id'] == x['id']))
            .firstOrNull;
    if (x == null) {
      setState(() => error = 'You’ve reviewed all the available cards.');
      return;
    }
    add({'input': '', 'reply': x});
  }

  void add(Obj result) {
    setState(() {
      log.add(result);
      error = '';
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    play(result['reply']['kana']);
  }

  Future<void> send({
    String? text,
    String? audio,
    bool automatic = false,
  }) async {
    if (pending || !online || audio == null && (text ?? '').trim().isEmpty) {
      return;
    }
    quiet();
    FocusScope.of(context).unfocus();
    setState(() {
      pending = true;
      error = '';
    });
    if (scroll.hasClients) scroll.jumpTo(0);
    try {
      final history = log.reversed
          .take(4)
          .toList()
          .reversed
          .expand((e) => [e['input'], e['reply']['jp']])
          .toList();
      final result = await h.api('tutor', {
        if (widget.focus != 0) 'focus': widget.focus,
        'history': history,
        'text': ?text,
        'audio': ?audio,
      });
      if (!mounted) return;
      if (!automatic) ask.clear();
      add({...result, 'automatic': automatic});
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => pending = false);
    }
  }

  Widget teaching(Obj item, int i) {
    final x = item['reply'], msg = item['input'];
    final jp = x['jp'] as String;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: panel([
        if (msg != '' && item['automatic'] != true) ...[
          sub('You  ·  $msg'),
          const Divider(height: 28),
        ],
        Row(
          children: [
            Expanded(child: label(online ? 'Yuki  ·  日本語' : 'Listen & repeat')),
            IconButton(
              tooltip: 'Listen',
              onPressed: listening || pending ? null : () => play(x['kana']),
              icon: const Icon(Icons.volume_up_rounded, color: jade),
            ),
          ],
        ),
        TweenAnimationBuilder<double>(
          key: ValueKey(i),
          duration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(context)
                ? 1
                : math.min(1700, 360 + jp.length * 40),
          ),
          tween: Tween(begin: 0, end: 1),
          builder: (_, v, child) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                jp.characters
                    .take((jp.characters.length * v).ceil())
                    .toString(),
                style: TextStyle(
                  fontSize: jp.length < 12 ? 32 : 23,
                  fontWeight: FontWeight.w900,
                  color: ink,
                  height: 1.42,
                ),
              ),
              gap(7),
              Opacity(
                opacity: (v * 2).clamp(0.0, 1.0),
                child: txt(x['kana'], 17, jade),
              ),
              if ((x['example'] ?? '') != '') ...[
                gap(7),
                txt(x['example'], 18),
              ],
              gap(14),
              Opacity(
                opacity: (v * 2 - 1).clamp(0.0, 1.0),
                child: txt(h.meaning(x), 16, muted),
              ),
            ],
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mode = listening
        ? 'Listening…'
        : pending
        ? 'Thinking…'
        : speaking
        ? 'Speaking…'
        : online
        ? 'Your turn'
        : 'Card practice';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) {
        if (!did) h.back();
      },
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xffe6dfff), Colors.white, Color(0xfff3efff)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 726),
                child: LayoutBuilder(
                  builder: (_, box) {
                    final tiny = box.maxHeight < 480;
                    final height = tiny
                        ? 64.0
                        : (box.maxHeight * .26).clamp(105.0, 220.0);
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'Back',
                                icon: const Icon(Icons.arrow_back_rounded),
                                onPressed: h.back,
                              ),
                              Expanded(
                                child: Center(
                                  child: txt('Yuki', 21, ink, FontWeight.w900),
                                ),
                              ),
                              pill(h.me['level'] ?? ''),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            controller: scroll,
                            padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                            children: [
                              SizedBox(
                                height: height,
                                child: Motion(
                                  (t) => Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned.fill(
                                        child: CustomPaint(
                                          painter: Ribbons(
                                            t,
                                            voice: true,
                                            energy: speaking || listening
                                                ? 1.14
                                                : pending
                                                ? 0.85
                                                : .45,
                                          ),
                                        ),
                                      ),
                                      for (int i = 0; i < 3; i++)
                                        Transform.scale(
                                          scale:
                                              1 +
                                              .55 *
                                                  ((t / (2 * math.pi) + i / 3) %
                                                      1),
                                          child: Container(
                                            width: height * .63,
                                            height: height * .63,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: jade.withValues(
                                                  alpha:
                                                      .23 *
                                                      (1 -
                                                          (t / (2 * math.pi) +
                                                                  i / 3) %
                                                              1),
                                                ),
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                      Transform.translate(
                                        offset: Offset(0, math.sin(t * 2) * 4),
                                        child: GestureDetector(
                                          onTap:
                                              log.isEmpty ||
                                                  pending ||
                                                  listening
                                              ? null
                                              : () => speaking
                                                    ? quiet()
                                                    : play(
                                                        log.last['reply']['kana'],
                                                      ),
                                          child: Container(
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: glow,
                                              boxShadow: depth,
                                            ),
                                            child: face(0, height * .6),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  seconds: 3,
                                ),
                              ),
                              Center(
                                child: speaking
                                    ? TextButton.icon(
                                        onPressed: quiet,
                                        icon: const Icon(
                                          Icons.stop_circle_rounded,
                                        ),
                                        label: Text(mode),
                                      )
                                    : Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: label(mode),
                                      ),
                              ),
                              if (!online) ...[
                                sub(
                                  'AI is off. Review your cards with Japanese audio here. Connect OpenAI in Studio for conversation and personalised coaching.',
                                ),
                                gap(),
                              ],
                              if (error != '') ...[
                                txt(error, 14, red),
                                gap(),
                                if (log.isEmpty && online)
                                  action(
                                    'Try again',
                                    Icons.replay,
                                    () => send(text: greeting, automatic: true),
                                  ),
                              ],
                              if (pending) ...[meter(.65), gap()],
                              for (int i = log.length - 1; i >= 0; i--)
                                teaching(log[i], i),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                          child: online
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!listening)
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: ask,
                                              enabled: !pending,
                                              maxLength: 600,
                                              decoration: const InputDecoration(
                                                hintText:
                                                    '日本語, தமிழ் or English',
                                                counterText: '',
                                              ),
                                              onSubmitted: (s) => send(text: s),
                                            ),
                                          ),
                                          gap(8),
                                          IconButton.filled(
                                            tooltip: 'Send',
                                            onPressed: pending
                                                ? null
                                                : () => send(text: ask.text),
                                            icon: const Icon(
                                              Icons.arrow_upward_rounded,
                                            ),
                                          ),
                                        ],
                                      ),
                                    if (!tiny || listening) ...[
                                      gap(9),
                                      AbsorbPointer(
                                        absorbing: pending,
                                        child: Mic(
                                          send: (a) => send(audio: a),
                                          onRecording: (value) {
                                            if (value) quiet();
                                            setState(() => listening = value);
                                          },
                                        ),
                                      ),
                                      if (!listening)
                                        sub(
                                          'Short Japanese clips go to AI for transcription.',
                                        ),
                                    ],
                                  ],
                                )
                              : action(
                                  'Next practice card',
                                  Icons.skip_next_rounded,
                                  local,
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
