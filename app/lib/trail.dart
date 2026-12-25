part of 'main.dart';

Future<bool> checkService() async {
  final uri = Uri.parse(
    "${defaultServer().replaceAll(RegExp(r'/+$'), '')}/health",
  );
  final res = await http.get(
    uri.replace(
      queryParameters: {'t': DateTime.now().millisecondsSinceEpoch.toString()},
    ),
  );
  return res.statusCode == 200 && jsonDecode(res.body)['ok'] == true;
}

class ServiceUnavailable extends StatelessWidget {
  const ServiceUnavailable({super.key, required this.retry});
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) {
    const support = String.fromEnvironment(
      'BENGO_SUPPORT',
      defaultValue: 'https://github.com/rohit-al24',
    );
    return Scaffold(
      body: FujiBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: panel([
                  Center(child: Image.asset('assets/mark.png', height: 100)),
                  gap(22),
                  label('Connection paused'),
                  gap(8),
                  title('Can’t reach BenGo'),
                  gap(10),
                  sub(
                    'Check your internet connection and try again. If the problem continues, contact support.',
                  ),
                  gap(24),
                  action('Try again', Icons.refresh_rounded, retry),
                  gap(8),
                  action(
                    'Contact support',
                    Icons.support_agent_rounded,
                    () async {
                      try {
                        if (await launchUrl(
                          Uri.parse(
                            support.contains('@') && !support.contains(':')
                                ? 'mailto:$support'
                                : support,
                          ),
                        )) {
                          return;
                        }
                      } catch (_) {}
                      if (context.mounted) {
                        showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Contact support'),
                            content: const SelectableText(support),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        );
                      }
                    },
                    color: mint,
                  ),
                  gap(),
                  const SelectableText(
                    support,
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                ], pad: 26),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LessonTrail extends StatefulWidget {
  const LessonTrail(this.h, {super.key});
  final Hub h;
  @override
  State<LessonTrail> createState() => _LessonTrailState();
}

class _LessonTrailState extends State<LessonTrail> {
  Hub get h => widget.h;
  List<Obj> get lessons => List<Obj>.from(
    h.data['path'] ?? [],
  ).where((s) => s['kind'] == h.track).toList();
  late final ScrollController scroll;
  int? opened;
  static const extent = 230.0;
  @override
  void initState() {
    super.initState();
    final list = lessons;
    opened = h.newlyOpened;
    h.newlyOpened = null;
    var current = list.indexWhere((s) => s['lesson'] == opened);
    if (current < 0) {
      current = list.indexWhere(
        (s) => !s['locked'] && s['status'] != 'claimed',
      );
    }
    if (current < 0) current = list.length - 1;
    scroll = ScrollController(
      initialScrollOffset: math.max(0, current * extent - 18),
    );
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = lessons, level = h.me['level'];
    final count = list
        .where((x) => ['claimed', 'claim'].contains(x['status']))
        .length;
    final goal = h.me['target'];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
          child: panel([
            Row(
              children: [
                Expanded(
                  child: txt('$level  ·  My path', 18, ink, FontWeight.w900),
                ),
                pill('$count / ${list.length}'),
                if (h.track == 'word')
                  IconButton(
                    onPressed: () => h.bankPage(0, clear: true),
                    icon: const Icon(Icons.search_rounded),
                    tooltip: 'Search word bank',
                  ),
                IconButton(
                  tooltip: 'Path details',
                  icon: const Icon(Icons.info_outline_rounded),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(pathName(h.me)),
                      content: const SingleChildScrollView(
                        child: Text(
                          'Start with Learn or jump straight into Test. Finish a test to open the next lesson and earn XP once. Each subject advances independently.\n\nJLPT levels are estimates. Vocabulary and readings adapted from OpenJLPT, Jonathan Waller, EDRDG and orme under CC BY-SA 4.0.',
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            gap(5),
            Row(
              children: [
                for (final entry in const {
                  'word': 'Vocabulary',
                  'grammar': 'Grammar',
                  'kanji': 'Kanji',
                }.entries)
                  Expanded(
                    flex: entry.key == 'word' ? 13 : 10,
                    child: Semantics(
                      button: true,
                      selected: h.track == entry.key,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => h.update(() => h.track = entry.key),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: h.track == entry.key
                                ? jade
                                : Colors.transparent,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: txt(
                                entry.value,
                                14,
                                h.track == entry.key ? Colors.white : ink,
                                FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ], pad: 10),
        ),
        if (list.isEmpty)
          Expanded(child: Center(child: sub('No lessons published yet.')))
        else
          Expanded(
            child: ListView.builder(
              controller: scroll,
              reverse: true,
              padding: const EdgeInsets.symmetric(vertical: 16),
              itemCount: list.length + 1,
              itemExtent: extent,
              itemBuilder: (ctx, i) {
                if (i == list.length) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: SingleChildScrollView(
                        child: panel([
                          Center(
                            child: Icon(
                              Icons.emoji_events_rounded,
                              size: 44,
                              color: count == list.length
                                  ? const Color(0xffe79614)
                                  : muted,
                            ),
                          ),
                          gap(6),
                          Center(
                            child: txt(
                              '$level · ${count == list.length ? "Complete" : "Summit"}',
                              19,
                            ),
                          ),
                          if (level != goal && count == list.length) ...[
                            gap(),
                            action(
                              'Continue to ${levels[levels.indexOf(level) + 1]}',
                              Icons.arrow_upward_rounded,
                              () => h.run(() async {
                                await h.api('profile', {
                                  ...h.me,
                                  'level': levels[levels.indexOf(level) + 1],
                                });
                                await h.refresh();
                                h.go('Path');
                              }),
                            ),
                          ],
                        ]),
                      ),
                    ),
                  );
                }
                final s = list[i];
                final locked = s['locked'] == true,
                    done = ['claimed', 'claim'].contains(s['status']),
                    fresh = s['lesson'] == opened;
                return LayoutBuilder(
                  builder: (_, box) {
                    final w = box.maxWidth, dir = i.isEven ? 1.0 : -1.0;
                    final dx = w * .205 * dir;
                    Widget node(bool test) {
                      final completed = test
                          ? done
                          : s['learned'] == s['ids'].length;
                      final shade = locked
                          ? const Color(0xff797892)
                          : completed
                          ? const Color(0xff118576)
                          : test
                          ? const Color(0xffe16a25)
                          : jade;
                      final text = test
                          ? switch (s['status']) {
                              'claimed' => 'Results',
                              'resume' => 'Resume',
                              'claim' => 'Claim XP',
                              _ => 'Test',
                            }
                          : 'Learn';
                      return Positioned(
                        left: w / 2 + (test ? dx : -dx) - 54,
                        top: test ? 10 : 96,
                        width: 108,
                        child: Semantics(
                          button: true,
                          label: 'Lesson ${s["number"]} $text',
                          excludeSemantics: true,
                          child: GestureDetector(
                            onTap: () {
                              if (locked) {
                                h.toast(
                                  'Finish lesson ${list[i - 1]["number"]} first',
                                );
                                return;
                              }
                              if (test) {
                                h.run(() => h.openTest(s['ids'].first));
                              } else {
                                h.readSet(s, browse: true);
                              }
                            },
                            child: Column(
                              children: [
                                Container(
                                  width: 65,
                                  height: 58,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(32),
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color.lerp(shade, Colors.white, .3)!,
                                        shade,
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Color.lerp(
                                          shade,
                                          Colors.black,
                                          .22,
                                        )!,
                                        offset: const Offset(0, 5),
                                      ),
                                      const BoxShadow(
                                        color: Color(0x330f083b),
                                        offset: Offset(0, 8),
                                        blurRadius: 10,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    locked
                                        ? Icons.lock_rounded
                                        : completed
                                        ? Icons.check_rounded
                                        : test
                                        ? Icons.flag_rounded
                                        : Icons.menu_book_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                                gap(6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: FittedBox(
                                    child: txt(text, 13, ink, FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    final scene = CustomPaint(
                      painter: _RouteLine(
                        dx,
                        locked,
                        i == 0,
                        i == list.length - 1,
                      ),
                      child: Stack(
                        children: [
                          node(false),
                          node(true),
                          Positioned(
                            bottom: 6,
                            left: 14,
                            right: 14,
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: fresh ? butter : Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: depth,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: txt(
                                    'Lesson ${s["number"]}  ·  ${s["title"]}',
                                    14,
                                    ink,
                                    FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                    if (!fresh || MediaQuery.disableAnimationsOf(context)) {
                      return scene;
                    }
                    return TweenAnimationBuilder<double>(
                      duration: const Duration(milliseconds: 850),
                      curve: Curves.elasticOut,
                      tween: Tween(begin: .55, end: 1),
                      builder: (_, v, child) =>
                          Transform.scale(scale: v, child: child),
                      child: scene,
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

class _RouteLine extends CustomPainter {
  final double dx;
  final bool locked, first, last;
  const _RouteLine(this.dx, this.locked, this.first, this.last);
  @override
  void paint(Canvas c, Size size) {
    final x = size.width / 2;
    final path = Path()
      ..moveTo(x + dx, last ? 40 : 0)
      ..lineTo(x + dx, 40)
      ..cubicTo(x + dx, 100, x - dx, 63, x - dx, 125)
      ..lineTo(x - dx, first ? 125 : size.height);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 15
      ..color = Colors.white;
    c.drawPath(path, paint);
    c.drawPath(
      path,
      paint
        ..strokeWidth = 8
        ..color = locked ? const Color(0xffc5c1dc) : const Color(0xffab8bff),
    );
  }

  @override
  bool shouldRepaint(_RouteLine old) =>
      old.dx != dx ||
      old.locked != locked ||
      old.first != first ||
      old.last != last;
}
