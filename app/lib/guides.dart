part of 'main.dart';

String requiredLessons(Obj c) {
  final groups = <String, Set<int>>{};
  for (final r in c['requirements'] ?? []) {
    if (r['number'] is! int) continue;
    final kind = switch (r['kind']) {
      'word' => 'Vocab',
      'grammar' => 'Grammar',
      _ => 'Kanji',
    };
    (groups['${r["level"]} $kind'] ??= <int>{}).add(r['number']);
  }
  return groups.entries
      .map((g) {
        final list = g.value.toList()..sort();
        final ranges = <String>[];
        for (int i = 0; i < list.length; i++) {
          final start = list[i];
          while (i + 1 < list.length && list[i + 1] == list[i] + 1) {
            i++;
          }
          ranges.add(start == list[i] ? '$start' : '$start–${list[i]}');
        }
        return '${g.key} · ${ranges.join(", ")}';
      })
      .join('\n');
}

class CertificateHeading extends StatelessWidget {
  const CertificateHeading(this.cert, {super.key});
  final Obj cert;
  @override
  Widget build(BuildContext context) {
    final range = requiredLessons(cert);
    final preview = cert['preview'];
    return Row(
      children: [
        if (preview is String) ...[
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 360 ? 64 : 86,
            height: 60,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2),
                enabled: cert['available'] != true,
                child: Image.memory(base64Decode(preview), fit: BoxFit.contain),
              ),
            ),
          ),
          gap(12),
        ],
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (cert['updated'] == true) label('New design'),
              txt(cert['title'], 15, ink, FontWeight.w900),
              if (range.isNotEmpty) ...[
                gap(2),
                txt(range, 12, muted, FontWeight.w500),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

extension BenGoGuides on Hub {
  Future<String?> seenGuide(String key) async {
    try {
      return guideMemory[key] ?? await store.read(key: key);
    } catch (_) {
      return null;
    }
  }

  Future<void> rememberGuide(String key, String value) async {
    guideMemory[key] = value;
    try {
      await store.write(key: key, value: value);
    } catch (_) {
      /* Keep the session marker. */
    }
  }

  Future<void> firstGuide(String destination, {bool welcome = false}) async {
    final arcade = destination == 'Play';
    final key = arcade ? 'guide.arcade.1' : 'guide.intro.1';
    final request = ++guideRequest;
    if (await seenGuide(key) != null) return;
    if (welcome) await Future<void>.delayed(const Duration(milliseconds: 1800));
    if (!mounted ||
        page != destination ||
        request != guideRequest ||
        data.isEmpty ||
        (arcade && playTab != 1)) {
      return;
    }
    await guideSheet(
      arcade ? 'Welcome to Arcade' : 'Welcome to BenGo',
      arcade ? Icons.sports_esports_rounded : Icons.explore_rounded,
      [
        if (arcade) ...[
          guideLine(
            Icons.bolt,
            'Pick a challenge',
            'Listen for a train, build a sentence or solve a kanji puzzle.',
          ),
          guideLine(
            Icons.people,
            'Solo or together',
            'Practise alone or invite a friend. Dragon Raid needs 2–8 players.',
          ),
          guideLine(
            Icons.monetization_on,
            'Daily reward',
            'Get every answer right to earn the shown XP once per game each day.',
          ),
        ] else ...[
          guideLine(
            Icons.local_fire_department_rounded,
            'Today',
            'Take the daily test to keep your streak.',
          ),
          guideLine(
            Icons.route_rounded,
            'Path',
            'Choose vocabulary, grammar or kanji. Pass a lesson test to move ahead.',
          ),
          guideLine(
            Icons.graphic_eq_rounded,
            'Yuki',
            'Allow the microphone to practise speaking. Pause to hear Yuki’s reply.',
          ),
          guideLine(
            Icons.sports_esports_rounded,
            'Play & Friends',
            'Try the arcade, invite friends and answer their word stories.',
          ),
        ],
      ],
      'Got it',
    );
    await rememberGuide(key, '1');
  }

  Widget guideLine(IconData icon, String name, String detail) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          backgroundColor: const Color(0xffeee9ff),
          foregroundColor: jade,
          child: Icon(icon, size: 21),
        ),
        gap(12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [txt(name, 16, ink, FontWeight.w800), sub(detail)],
          ),
        ),
      ],
    ),
  );

  Future<bool> guideSheet(
    String heading,
    IconData icon,
    List<Widget> contents,
    String button,
  ) async {
    return await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          constraints: const BoxConstraints(maxWidth: 560),
          backgroundColor: const Color(0xfff8f7ff),
          clipBehavior: Clip.antiAlias,
          builder: (ctx) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * .86,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              gradient: const LinearGradient(
                                colors: [Color(0xff37228b), Color(0xff7451eb)],
                              ),
                            ),
                            child: Row(
                              children: [
                                TweenAnimationBuilder<double>(
                                  duration: const Duration(milliseconds: 540),
                                  curve: Curves.easeOutBack,
                                  tween: Tween(begin: 0, end: 1),
                                  builder: (_, v, child) =>
                                      Transform.scale(scale: v, child: child),
                                  child: Icon(icon, color: butter, size: 38),
                                ),
                                gap(12),
                                Expanded(
                                  child: txt(
                                    heading,
                                    22,
                                    Colors.white,
                                    FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          gap(18),
                          ...contents,
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                    child: action(
                      button,
                      Icons.arrow_forward_rounded,
                      () => Navigator.pop(ctx, true),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ) ??
        false;
  }

  Future<void> loadAwards(String destination) async {
    if (token.isEmpty) return;
    final request = ++guideRequest;
    final owner = me['id'];
    bool current() =>
        mounted &&
        page == destination &&
        data.isNotEmpty &&
        me['id'] == owner &&
        request == guideRequest;
    try {
      final result = await api('path-awards', {});
      if (!current()) return;
      update(() {
        data.addAll(result);
      });
    } catch (e) {
      if (!current()) return;
      if (destination == 'Certificates') toast(e);
      return;
    }
    if (destination != 'Path') return;
    await pathGuide(current);
  }

  Future<void> pathGuide(bool Function() current) async {
    final key = 'guide.path.${me["id"]}.${pathName(me)}';
    final previous = await seenGuide(key);
    if (!mounted || !current() || ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final seen = previous?.split(',').toSet() ?? <String>{};
    String marker(Obj c) => '${c["id"]}.${c["edition"] ?? 1}';
    final list = pathCertificates;
    final fresh = list.where((c) => !seen.contains(marker(c))).toList();
    if (previous != null && fresh.isEmpty) return;
    if (previous == null) {
      final next = await guideSheet(
        'Collect city stamps',
        Icons.local_post_office_rounded,
        [
          if (pathStamps.isNotEmpty)
            Center(
              child: LessonSeal({
                ...pathStamps.first,
                'earned': true,
              }, size: 105),
            ),
          Center(
            child: txt(
              '${pathName(me)} · ${pathStamps.length} stamps · ${list.length} certificates',
              14,
              jade,
            ),
          ),
          gap(),
          guideLine(
            Icons.auto_awesome,
            'One lesson, three tests',
            'Finish vocabulary, grammar and kanji for the same lesson. Scratch to reveal your city stamp.',
          ),
          guideLine(
            Icons.collections_bookmark_rounded,
            'Your collection',
            'Tap a blurred stamp to see what’s left. Show your collection on your profile.',
          ),
        ],
        'See certificates',
      );
      if (!current() || !next) return;
    }
    await showPathRewards(
      false,
      changes: previous == null ? [] : fresh,
      intro: true,
    );
    await rememberGuide(key, list.map(marker).join(','));
  }

  Set<String> get rewardLevels {
    final start = levels.indexOf(me['level']),
        end = levels.indexOf(me['target'] ?? me['level']);
    if (start < 0 || end < 0) return {};
    return levels
        .sublist(math.min(start, end), math.max(start, end) + 1)
        .toSet();
  }

  List<Obj> get pathStamps {
    final selected = rewardLevels;
    return seals.where((s) => selected.contains(s['level'])).toList();
  }

  List<Obj> get pathCertificates {
    final selected = rewardLevels;
    return certificates.where((c) {
      final rows = c['requirements'] as List? ?? [];
      return c['active'] != false &&
          rows.isNotEmpty &&
          rows.every((r) => selected.contains(r['level']));
    }).toList();
  }

  Widget rewardButtons() {
    Widget button(bool stamps, List<Obj> items) {
      final collected = items
          .where((item) => item[stamps ? 'earned' : 'issued'] == true)
          .length;
      final name = stamps ? 'Stamps' : 'Certificates';
      return Expanded(
        flex: stamps ? 9 : 11,
        child: Material(
          borderRadius: BorderRadius.circular(13),
          color: stamps ? const Color(0xfffff0db) : const Color(0xffeee9ff),
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () => showPathRewards(stamps),
            child: SizedBox(
              height: 44,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Icon(
                        stamps
                            ? Icons.local_post_office_rounded
                            : Icons.workspace_premium_rounded,
                        size: 18,
                        color: stamps ? const Color(0xffae490e) : jade,
                      ),
                      gap(5),
                      txt(name, 13, ink, FontWeight.w800),
                      gap(7),
                      txt(
                        '$collected/${items.length}',
                        13,
                        ink,
                        FontWeight.w900,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        button(true, pathStamps),
        gap(7),
        button(false, pathCertificates),
      ],
    );
  }

  Future<void> showPathRewards(
    bool stamps, {
    List<Obj> changes = const [],
    bool intro = false,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 540),
      clipBehavior: Clip.antiAlias,
      backgroundColor: const Color(0xfff7f6ff),
      builder: (_) => _PathRewards(this, stamps, changes, intro),
    );
  }
}

class _PathRewards extends StatefulWidget {
  const _PathRewards(this.h, this.stamps, this.changes, this.intro);
  final Hub h;
  final bool stamps, intro;
  final List<Obj> changes;
  @override
  State<_PathRewards> createState() => _PathRewardsState();
}

class _PathRewardsState extends State<_PathRewards> {
  final scroll = ScrollController();
  int filter = 0;
  bool more = false;
  bool get stamps => widget.stamps;
  Hub get h => widget.h;
  @override
  void initState() {
    super.initState();
    scroll.addListener(checkScroll);
  }

  void checkScroll() {
    if (!mounted ||
        !scroll.hasClients ||
        !scroll.position.hasContentDimensions) {
      return;
    }
    final next = scroll.position.extentAfter > 2;
    if (next != more) setState(() => more = next);
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Widget certCard(Obj c) {
    final ready = c['available'] == true;
    return panel([
      if (widget.changes.contains(c) && c['updated'] != true)
        label('New or updated'),
      CertificateHeading(c),
      if (ready)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            icon: const Icon(Icons.workspace_premium_rounded, size: 17),
            label: Text(
              c['updated'] == true
                  ? 'Claim new design'
                  : c['issued'] == true
                  ? 'Open certificate'
                  : 'Claim certificate',
            ),
            onPressed: () async {
              await h.showCertificate(c);
              if (mounted) setState(() {});
            },
          ),
        )
      else ...[
        gap(6),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: c['progress'] / c['count'],
                  minHeight: 5,
                  color: jade,
                  backgroundColor: const Color(0xffeae4ff),
                ),
              ),
            ),
            gap(10),
            txt('${c["progress"]} / ${c["count"]} tests', 12, muted),
          ],
        ),
      ],
    ], pad: 11);
  }

  Widget stampGrid(List<Obj> list) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final level in levels)
        if (list.any((s) => s['level'] == level)) ...[
          label('${cities[level]} · $level'),
          gap(9),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final s in list.where((s) => s['level'] == level))
                InkWell(
                  onTap: () => h.showSeal(s),
                  borderRadius: BorderRadius.circular(40),
                  child: LessonSeal(s, size: 65),
                ),
            ],
          ),
          gap(15),
        ],
    ],
  );
  @override
  Widget build(BuildContext context) {
    final items = stamps ? h.pathStamps : h.pathCertificates;
    bool collected(Obj x) => x[stamps ? 'earned' : 'issued'] == true;
    final owned = items.where(collected).length;
    final ready = items
        .where((x) => !collected(x) && x['available'] == true)
        .length;
    final shown = items
        .where(
          (x) => switch (filter) {
            1 => collected(x),
            2 => !collected(x) && x['available'] != true,
            3 => !collected(x) && x['available'] == true,
            _ => true,
          },
        )
        .toList();
    final ordered = [
      ...shown.where(widget.changes.contains),
      ...shown.where((x) => !widget.changes.contains(x)),
    ];
    final heading = stamps
        ? 'City stamps'
        : widget.changes.isNotEmpty
        ? 'Certificate updates'
        : 'Available certificates';
    final names = [
      'All ${items.length}',
      'Collected $owned',
      'To unlock ${items.length - owned - ready}',
      if (ready > 0 || filter == 3) 'Claim $ready',
    ];
    final landscape = MediaQuery.sizeOf(context).height < 460;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.sizeOf(context).height * (landscape ? 0.96 : 0.78),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 9, 5, 9),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xff39218f), Color(0xff704aea)],
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    stamps
                        ? Icons.local_post_office_rounded
                        : Icons.workspace_premium_rounded,
                    color: butter,
                    size: 26,
                  ),
                  gap(9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        txt(heading, 17, Colors.white, FontWeight.w900),
                        txt(
                          '${pathName(h.me)} · $owned of ${items.length} collected',
                          12,
                          Colors.white,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  for (final (i, name) in names.indexed)
                    Expanded(
                      flex: i == 0 ? 6 : 10,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (scroll.hasClients) scroll.jumpTo(0);
                          setState(() => filter = i);
                        },
                        child: Container(
                          height: 38,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: filter == i
                                ? const Color(0xffe5dfff)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: txt(
                              name,
                              13,
                              filter == i ? jade : muted,
                              FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Flexible(
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (_) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    checkScroll();
                  });
                  return false;
                },
                child: Scrollbar(
                  controller: scroll,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (ordered.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: sub(
                                items.isEmpty
                                    ? 'No ${stamps ? "stamps" : "certificates"} for this path yet.'
                                    : filter == 1
                                    ? 'Nothing collected yet.'
                                    : filter == 3
                                    ? 'All claimed.'
                                    : 'Everything unlocked.',
                              ),
                            ),
                          )
                        else if (stamps)
                          stampGrid(ordered)
                        else
                          for (final c in ordered) ...[certCard(c), gap(9)],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (more || widget.intro)
              SizedBox(
                height: 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (more)
                      Flexible(
                        child: TextButton.icon(
                          onPressed: () {
                            final pos = scroll.position;
                            scroll.animateTo(
                              math.min(
                                pos.maxScrollExtent,
                                pos.pixels + pos.viewportDimension * .8,
                              ),
                              duration: const Duration(milliseconds: 320),
                              curve: Curves.easeOut,
                            );
                          },
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              stamps ? 'More stamps' : 'More certificates',
                            ),
                          ),
                        ),
                      ),
                    if (widget.intro)
                      Flexible(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Explore path'),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
