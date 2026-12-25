part of 'main.dart';

extension Study on Hub {
  List<Obj> get vocab => content
      .where((x) => x['level'] == me['level'] && x['kind'] == 'word')
      .toList();
  List<Obj> get sets => List<Obj>.from(data['sets'] ?? []);
  List<Obj> get readySets => [
    ...sets,
    ...List<Obj>.from(data['started'] ?? []),
  ].where((s) => ['test', 'resume', 'claim'].contains(s['status'])).toList();
  String setButton(Obj s) => switch (s['status']) {
    'test' => 'Take lesson test',
    'resume' => 'Resume test',
    'claim' => 'Claim XP',
    'claimed' => 'Review results',
    _ => 'Study cards',
  };
  Future<void> openTest(int item) async {
    final lesson = List<Obj>.from(
      data['path'],
    ).where((x) => x['ids'].contains(item)).firstOrNull;
    // Supplementary word-bank sets sit outside the numbered path.
    track = lesson?['kind'] ?? 'word';
    newlyOpened = null;
    quiz = await api('quiz', {'mode': 'checkpoint', 'item': item});
    go('Quiz');
  }

  void readSet(Obj s, {int? at, bool browse = false}) => run(() async {
    if (!browse && s['status'] != 'learn') {
      await openTest(s['ids'].first);
      return;
    }
    final rows = await api("set/${s['ids'].first}");
    selected = rows['set'];
    track = selected['kind'];
    deck = List<Obj>.from(rows['rows']);
    kind = selected['kind'];
    card = deck.indexWhere(
      (x) => at != null ? x['id'] == at : x['studied'] != 1,
    );
    if (card < 0) card = 0;
    revealed = kind == 'grammar';
    go("Cards");
  });
  void bankPage(
    int index, {
    bool clear = false,
    String? forLevel,
  }) => run(() async {
    if (clear) bankSearch.clear();
    bank = await api(
      "bank?page=$index&level=${forLevel ?? (clear ? me['level'] : bank['level']) ?? me['level']}&q=${Uri.encodeQueryComponent(bankSearch.text)}",
    );
    go("Bank");
  });
  Widget setTile(Obj s) {
    if (s['locked'] == true) {
      return tile(
        s['title'],
        'Complete the previous lesson first',
        Icons.lock_rounded,
        null,
      );
    }
    final state = s['status'];
    final details = "${s['learned']} / ${s['ids'].length} learned";
    return tile(
      s['title'],
      [
        if (s['preview'] != null) s['preview'],
        details,
        setButton(s),
      ].join('  ·  '),
      switch (state) {
        'claimed' => Icons.verified_rounded,
        'claim' => Icons.redeem_rounded,
        'test' || 'resume' => Icons.assignment_rounded,
        _ => s['kind'] == 'grammar' ? Icons.translate : Icons.menu_book_rounded,
      },
      () => readSet(s),
      color: ['test', 'claim', 'resume'].contains(state) ? butter : mint,
    );
  }

  List<Widget> bankScreen() {
    final int index = bank['page'], count = bank['count'];
    return [
      title("${bank['level']} word bank"),
      sub("${bank['total']} extra words • Up to 20 per test"),
      gap(),
      sub(
        'Some extra cards use English when Tamil is unavailable. Search across this level below.',
      ),
      gap(),
      Row(
        children: [
          Expanded(child: input(bankSearch, 'Word, reading or meaning')),
          IconButton(
            tooltip: 'Search',
            onPressed: () => bankPage(0),
            icon: const Icon(Icons.search),
          ),
          IconButton(
            tooltip: 'Clear',
            onPressed: () => bankPage(0, clear: true, forLevel: bank['level']),
            icon: const Icon(Icons.clear),
          ),
        ],
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Previous page',
            onPressed: index > 0 ? () => bankPage(index - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          sub(
            count == 0
                ? 'No matching words'
                : 'Page ${index + 1} of ${(count / 12).ceil()}',
          ),
          IconButton(
            tooltip: 'Next page',
            onPressed: (index + 1) * 12 < count
                ? () => bankPage(index + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
      for (final s in bank['sets']) setTile(s),
      sub(
        'Vocabulary adapted from OpenJLPT and orme, using Jonathan Waller’s lists and EDRDG data. CC BY-SA 4.0. Some Tamil glosses are machine translated.',
      ),
    ];
  }

  void startQuiz(String mode) => run(() async {
    quiz = await api('quiz', {
      'mode': mode,
      if (mode == 'retry') 'quiz': quiz['id'],
    });
    go('Quiz');
  });
  void coach(int id) {
    focus = id;
    parent = page;

    go('Tutor');
  }

  List<Widget> today() {
    final due = List<Obj>.from(data['due'] ?? []);
    final checked = readySets.firstOrNull;
    final learned = vocab.where((x) => x['studied'] == 1).length;
    final next = sets.where((s) => s['status'] == 'learn').firstOrNull;
    final current = checked ?? next;
    final retry = data['replay'];
    return [
      Row(
        children: [
          Expanded(child: txt("Hi, ${me['name']}!", 23, ink, FontWeight.w900)),
          pill("${me['xp']} XP"),
        ],
      ),
      gap(6),
      sub(
        "${pathName(me)}    •    ${lang == 'Both' ? 'English + தமிழ்' : lang}",
      ),
      gap(12),

      panel([
        waveBanner(
          heading: 'Talk to Yuki',
          detail: 'Speak Japanese',
          onTap: () => tab('Yuki'),
        ),
        gap(16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(
                "${current?['level'] ?? me['level']}  •  ${current?['title'] ?? 'Practice'}",
              ),
              gap(6),
              title(
                checked != null
                    ? (checked['status'] == 'claim'
                          ? 'Reward ready!'
                          : 'Lesson test ready')
                    : due.isNotEmpty
                    ? 'Remember these?'
                    : next == null
                    ? 'Keep it fresh'
                    : 'Today’s adventure',
              ),
              gap(10),
              studyStreak(),
              gap(10),
              sub(
                checked != null
                    ? "Lesson ${checked['number']} · ${checked['learned']} / ${checked['ids'].length} studied"
                    : '$learned of ${vocab.length} core words explored',
              ),
              gap(),
              meter(vocab.isEmpty ? 0 : learned / vocab.length),
              gap(16),
              action(
                checked != null
                    ? setButton(checked)
                    : due.isNotEmpty
                    ? 'Recall items'
                    : next == null
                    ? 'Explore word bank'
                    : next['kind'] == 'grammar'
                    ? 'Study grammar'
                    : 'Study vocabulary',
                Icons.play_arrow_rounded,
                () {
                  if (checked != null) {
                    readSet(checked);
                  } else if (due.isNotEmpty) {
                    startQuiz('review');
                  } else if (next != null) {
                    readSet(next);
                  } else {
                    bankPage(0, clear: true);
                  }
                },
                color: jade,
              ),
              gap(6),
              if (data['protectedToday'] != true && retry != null)
                TextButton.icon(
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text("Retake lesson test"),
                  onPressed: () => run(() async {
                    quiz = await api('quiz', {
                      'mode': 'retest',
                      'quiz': retry['id'],
                    });
                    go('Quiz');
                  }),
                ),
            ],
          ),
        ),
      ], pad: 8),
      gap(24),
      label('Daily missions'),
      gap(),
      if (due.isNotEmpty)
        tile(
          'Recall • ${due.length} due',
          due.take(4).map((x) => x['jp']).join('   '),
          Icons.psychology_rounded,
          () => startQuiz('review'),
          color: butter,
        ),
      tile(
        data['dailyDone'] ? 'Daily test complete' : 'Daily test',
        '5 prompts • mixed recall',
        data['dailyDone'] ? Icons.check_circle : Icons.bolt,
        () => startQuiz('daily'),
      ),
      tile(
        'Story room',
        'Read a scene with friends',
        Icons.theater_comedy_rounded,
        () => newRoom('story'),
        color: const Color(0xffffd1b9),
      ),
      tile(
        'Ask Yuki',
        'Speak or type in Japanese',
        Icons.auto_awesome,
        () => tab('Yuki'),
        color: butter,
      ),
      if (content.any((x) => (x['misses'] ?? 0) > 0)) ...[
        gap(),
        label('My mistake notebook'),
        gap(),
        for (final x in content.where((x) => (x['misses'] ?? 0) > 0))
          tile(
            x['jp'],
            'Next review  ${x['due']}',
            Icons.lightbulb_outline,
            () => coach(x['id']),
          ),
      ],
    ];
  }

  List<Widget> cards() {
    if (deck.isEmpty || card >= deck.length) {
      return [title('No lessons published yet')];
    }
    final x = deck[card], g = kind == 'grammar';
    return [
      label("${x['level']}  •  ${x['unit']}   ${card + 1}/${deck.length}"),
      gap(),
      meter((card + 1) / deck.length),
      if (x['book'] != null && x['book'] != 4)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: const Text('Vocabulary reference'),
            onPressed: () => run(() async {
              final result = await api("reference/${x['id']}");
              if (!mounted) return;
              final bytes = base64Decode(result['image']);
              await showDialog<void>(
                context: context,
                builder: (ctx) => Dialog.fullscreen(
                  child: Scaffold(
                    appBar: AppBar(
                      title: Text("Lesson ${x['book']} · Reference"),
                      leading: CloseButton(onPressed: () => Navigator.pop(ctx)),
                    ),
                    body: SafeArea(
                      child: InteractiveViewer(
                        maxScale: 7,
                        child: Center(
                          child: Image.memory(bytes, fit: BoxFit.contain),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      gap(20),
      TweenAnimationBuilder<double>(
        key: ValueKey(x['id']),
        duration: const Duration(milliseconds: 360),
        tween: Tween(begin: .85, end: 1),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: panel([
          Center(
            child: pill(
              g ? 'Grammar' : 'Recall before revealing',
              color: butter,
            ),
          ),
          gap(30),
          Center(child: txt(x['jp'], g ? 32 : 45, ink, FontWeight.w900)),
          gap(),
          if (g) Center(child: txt(x['example'], 21)),
          if (showReading && (kind != 'kanji' || revealed))
            Center(child: txt(x['kana'], 18, jade)),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Listen',
                icon: const Icon(Icons.volume_up_rounded),
                onPressed: () => say(x['kana']),
              ),
              IconButton(
                tooltip: 'Toggle kana',
                onPressed: () => update(() => showReading = !showReading),
                icon: Icon(
                  showReading ? Icons.visibility : Icons.visibility_off,
                ),
              ),
            ],
          ),
          if (kind == 'word') hintStrip(x),
          gap(14),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            child: revealed
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Divider(),
                      gap(),
                      txt(meaning(x), 18),
                      if (g) ...[gap(), sub(meaning(x, ex: true))],
                      gap(),
                      TextButton.icon(
                        onPressed: () => coach(x['id']),
                        icon: const Icon(Icons.auto_awesome),
                        label: const Text('Memory tip from Yuki'),
                      ),
                    ],
                  )
                : action(
                    'Reveal meaning',
                    Icons.remove_red_eye,
                    () => update(() => revealed = true),
                    color: butter,
                  ),
          ),
        ]),
      ),
      gap(24),
      action(
        x['studied'] == 1
            ? (card == deck.length - 1 ? 'Finish set' : 'Next card')
            : deck.where((e) => e['studied'] != 1).length == 1
            ? 'Finish & start test'
            : 'Learn & continue',
        Icons.arrow_forward_rounded,
        !revealed
            ? null
            : () => run(() async {
                if (x['studied'] != 1) {
                  progress(await api('learn', {'id': x['id']}));
                  x['studied'] = 1;
                  if (deck.every((e) => e['studied'] == 1)) {
                    await openTest(x['id']);
                    return;
                  }
                }
                if (card + 1 < deck.length) {
                  card++;
                } else {
                  final pending = deck.indexWhere((x) => x['studied'] != 1);
                  if (pending < 0) {
                    await openTest(x['id']);
                    return;
                  }
                  card = pending;
                }
                revealed = g;
              }),
      ),
      if (card > 0)
        Center(
          child: TextButton(
            onPressed: () => update(() {
              card--;
              revealed = g;
            }),
            child: const Text('Previous card'),
          ),
        ),
    ];
  }

  List<Widget> play() => [
    Row(
      children: [
        Expanded(child: title('Game corner')),
        TextButton.icon(
          onPressed: openInbox,
          icon: const Icon(Icons.inbox_rounded),
          label: const Text('Rooms'),
        ),
      ],
    ),
    gap(),
    GameBanner(
      0,
      'Battle Royale',
      "${data['victories']?['wins'] ?? 0} wins  ·  Performance XP",
      () => newRoom('royale'),
    ),
    for (final r in data['pendingBattles'] ?? []) ...[
      gap(10),
      panel([label("Battle #${r['room']}"), gap(8), battleReward(r)]),
    ],
    gap(14),
    GameBanner(
      1,
      'Sushi Dash',
      '10 rounds  ·  +10 XP',
      () => startQuiz('arcade'),
    ),
    gap(14),
    GameBanner(2, 'Lantern Pairs', '5 pairs  ·  +5 XP', beginPairs),
    gap(14),
    GameBanner(
      3,
      'Duel a Friend',
      '5 rounds  ·  +15 XP',
      () => newRoom('match'),
    ),
    gap(14),
    GameBanner(
      4,
      'Story Theatre',
      '2–4 actors  ·  +15 XP',
      () => newRoom('story'),
    ),
  ];
  List<Widget> test() {
    final List a = quiz['answers'];
    final q = quiz['question'];
    final game = quiz['mode'] == 'arcade';
    final miss = a.where((x) => x['correct'] == false).toList();
    final count = a.length - miss.length;
    final combo = a.reversed.takeWhile((x) => x['correct']).length;
    final reward = quiz['reward'] ?? 0;
    if (q == null) {
      return [
        if (!game) const Scene(game: false, height: 130),
        gap(18),
        title(miss.isEmpty ? 'Perfect round!' : 'Round complete'),
        gap(),
        panel([
          label(
            quiz['setTitle'] ??
                (game ? 'Sushi score • ${count * 100}' : 'First attempts'),
          ),
          gap(6),
          txt('$count / ${a.length}', 30),
          if (game) pill("+${quiz['gameXP']} XP earned", color: butter),
          gap(),
          meter(count / a.length),
          gap(),
          sub(
            miss.isEmpty
                ? 'All correct. Keep it going!'
                : 'Missed items are saved for tomorrow. Practise them again below.',
          ),
          if (reward > 0) ...[
            gap(),
            if (quiz['claimed'] == true)
              pill('Earned +$reward XP  •  ${me['xp']} total', color: butter)
            else ...[
              sub('10 XP for finishing + $count for correct answers'),
              gap(8),
              action(
                'Claim $reward XP',
                Icons.redeem_rounded,
                () => run(() async {
                  final r = await api('claim', {'id': quiz['id']});
                  quiz['claimed'] = true;
                  me['xp'] = r['xp'];
                  await refresh();
                  if (r['added'] > 0) {
                    celebrate('xp', value: r['added']);
                  } else {
                    toast('XP already claimed');
                  }
                }),
                color: butter,
              ),
            ],
          ],
        ]),
        gap(18),
        if (quiz['mode'] == 'checkpoint') ...[
          action(
            newlyOpened != null ? 'Next lesson unlocked' : 'View learning path',
            Icons.lock_open_rounded,
            () => go('Path'),
          ),
          gap(),
          action(
            'Retake for practice · 0 XP',
            Icons.replay_rounded,
            () => run(() async {
              quiz = await api('quiz', {'mode': 'retest', 'quiz': quiz['id']});
              go('Quiz');
            }),
            color: mint,
          ),
          gap(),
        ],
        if (miss.isNotEmpty) ...[
          action(
            'Retry ${miss.length} missed',
            Icons.replay,
            () => startQuiz('retry'),
            color: jade,
          ),
          gap(),
          for (final x in miss)
            tile(
              x['prompt'] ?? x['item']['jp'],
              "${x['solution'] ?? (x['item']['kind'] == 'kanji' ? x['item']['kana'] : meaning(x['item']))}  •  Ask Yuki",
              Icons.lightbulb,
              () => coach(x['item']['id']),
              color: butter,
            ),
        ],
        if (quiz['setTitle'] != null)
          action(
            'Review cards',
            Icons.menu_book,
            () => run(() async {
              final r = await api("set/${a.first['item']['id']}");
              selected = r['set'];
              deck = List<Obj>.from(r['rows']);
              kind = selected['kind'];
              card = 0;
              revealed = kind == 'grammar';
              go('Cards');
            }),
            color: mint,
          ),
        gap(6),
        action('Back to today', Icons.home_rounded, () => tab('Today')),
      ];
    }
    final reverse = q['reverse'] == true;
    final grammar = q['grammar'] == true;
    final prompt = q['custom'] == true
        ? 'Choose the correct answer'
        : q['kanji'] == true
        ? 'How do you read this?'
        : grammar
        ? (reverse
              ? 'Which pattern fits this explanation?'
              : 'How is this pattern used?')
        : reverse
        ? 'Which Japanese word matches?'
        : 'What does this word mean?';
    final size = MediaQuery.sizeOf(context);
    final short =
        size.height < 700 || MediaQuery.textScalerOf(context).scale(15) > 19;
    final options = List<Obj>.from(q['options']);
    final texts = options
        .map(
          (o) => reverse || q['custom'] == true || q['kanji'] == true
              ? o['jp'].toString()
              : meaning(o),
        )
        .toList();
    final twoColumns =
        !grammar &&
        texts.every((s) => s.split('\n').every((x) => x.runes.length <= 22)) &&
        (size.width >= 500 || short && size.width >= 360);
    final spacing = short ? 8.0 : 12.0;
    Widget answer(int i) => choice(
      i,
      texts[i],
      () => run(() async {
        quiz = await api('answer', {
          'id': quiz['id'],
          'index': a.length,
          'choice': options[i]['id'],
        });
        if (quiz['question'] == null) {
          celebrate('done');
          final before = List<Obj>.from(data['path'] ?? []);
          await refresh();
          if (quiz['mode'] == 'checkpoint') {
            final after = List<Obj>.from(data['path']);
            newlyOpened = after
                .where(
                  (s) =>
                      s['kind'] == track &&
                      !s['locked'] &&
                      before.any(
                        (old) =>
                            old['lesson'] == s['lesson'] &&
                            old['locked'] == true,
                      ),
                )
                .firstOrNull?['lesson'];
          }
        }
      }),
      game: game,
    );
    return [
      Row(
        children: [
          Expanded(
            child: label(
              "${quiz['setTitle'] ?? quiz['mode']}  •  ${a.length + 1}/${quiz['total']}",
            ),
          ),
          pill(game ? '×$combo combo' : '$count correct', color: butter),
        ],
      ),
      gap(8),
      meter(a.length / quiz['total']),
      gap(spacing),
      if (a.isNotEmpty)
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 170),
          child: Container(
            key: ValueKey(a.length),
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.only(bottom: spacing),
            child: a.last['correct']
                ? txt(game ? 'Served! +100' : 'Correct!', 14, jade)
                : txt(
                    "Review  ${a.last['item']['jp']} • ${meaning(a.last['item'])}",
                    14,
                    red,
                  ),
          ),
        ),
      panel([
        Center(child: sub(prompt)),
        gap(6),
        Center(
          child: reverse
              ? txt(meaning(q), grammar ? 16 : 20)
              : txt(q['jp'], grammar ? 24 : 30),
        ),
        if (!reverse && grammar && q['example'] != '')
          Center(child: txt(q['example'], 16, jade)),
        if (!reverse && !grammar && q['kanji'] != true)
          Center(child: txt(q['kana'], 16, jade)),
      ], pad: short ? 10 : 16),
      gap(spacing + 4),
      if (twoColumns)
        for (int i = 0; i < options.length; i += 2) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: answer(i)),
                gap(10),
                Expanded(
                  child: i + 1 < options.length
                      ? answer(i + 1)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          gap(spacing),
        ]
      else
        for (int i = 0; i < options.length; i++) ...[answer(i), gap(spacing)],
    ];
  }
}

Widget choice(int index, String text, VoidCallback tap, {bool game = false}) {
  final color = game
      ? [mint, butter, const Color(0xffffd1bb), const Color(0xffdfdef8)][index]
      : Colors.white;
  return Material(
    color: color,
    elevation: 3,
    shadowColor: const Color(0x5521413b),
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: game ? const Color(0x9effffff) : mint,
                shape: BoxShape.circle,
              ),
              child: txt('ABCD'[index], 14, ink, FontWeight.w800),
            ),
            gap(10),
            Expanded(child: txt(text, 15)),
          ],
        ),
      ),
    ),
  );
}

class PairBoard extends StatefulWidget {
  const PairBoard({
    super.key,
    required this.host,
    required this.meaning,
    required this.speak,
    required this.retry,
  });
  final Hub host;
  final String Function(Obj) meaning;
  final ValueChanged<String> speak;
  final ValueChanged<int> retry;
  @override
  State<PairBoard> createState() => _PairState();
}

class _PairState extends State<PairBoard> {
  late List<Obj> left, right;
  final matched = <int>{}, missed = <int>{};
  int? jp;
  String? gloss;
  final lit = <String>{};
  int attempts = 0;
  bool checking = false;
  @override
  void initState() {
    super.initState();
    left = List<Obj>.from(widget.host.lantern['left']);
    right = List<Obj>.from(widget.host.lantern['right']);
  }

  Future<void> pick(Obj x, bool isJp) async {
    if (checking ||
        (isJp ? matched.contains(x['id']) : lit.contains(x['key']))) {
      return;
    }
    if (isJp) widget.speak(x['kana']);
    setState(() {
      if (isJp) {
        jp = x['id'];
      } else {
        gloss = x['key'];
      }
      checking = jp != null && gloss != null;
    });
    if (!checking) return;
    final h = widget.host;
    try {
      final response = await h.api('lantern/pick', {
        'token': h.lantern['token'],
        'id': jp,
        'key': gloss,
      });
      if (!mounted) return;
      setState(() {
        attempts = response['tries'];
        if (response['correct']) {
          matched.add(jp!);
          lit.add(gloss!);
        } else {
          missed.add(jp!);
          h.toast('Try a different match');
        }
      });
      if (response['done']) {
        h.update(() => h.me['xp'] = response['xp']);
        if (response['added'] > 0) h.celebrate('xp', value: response['added']);
      }
    } catch (e) {
      if (mounted) h.toast(e);
    } finally {
      if (mounted) {
        setState(() {
          jp = null;
          gloss = null;
          checking = false;
        });
      }
    }
  }

  Widget piece(Obj item, bool japanese) {
    final done = japanese
            ? matched.contains(item['id'])
            : lit.contains(item['key']),
        selected = japanese ? item['id'] == jp : item['key'] == gloss;
    final color = done
        ? mint
        : selected
        ? (checking ? lilac : butter)
        : Colors.white;
    return Expanded(
      child: AnimatedScale(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        scale: done
            ? 0.92
            : selected
            ? 1.04
            : 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 210),
          constraints: const BoxConstraints(minHeight: 76),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(19),
            boxShadow: [
              BoxShadow(
                color: done ? jade : const Color(0xffd8c59f),
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: TextButton(
            onPressed: () => pick(item, japanese),
            child: done
                ? const Icon(Icons.check_circle, color: jade)
                : Text(
                    japanese ? item['jp'] : widget.meaning(item),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: japanese ? 19 : 14,
                      color: ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (left.isEmpty) return sub('Add words to this path in Studio first.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title('Lantern pairs'),
        gap(6),
        sub('Tap a Japanese word and its meaning to light a lantern.'),
        gap(16),
        panel([
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (int i = 0; i < left.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 380),
                  width: 34,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: matched.length > i
                          ? [butter, const Color(0xfffe7941), butter]
                          : [muted, const Color(0xff76968c)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        blurRadius: 18,
                        color: matched.length > i ? butter : Colors.transparent,
                      ),
                    ],
                  ),
                  child: Center(child: txt('祭', 18, Colors.white)),
                ),
            ],
          ),
          gap(),
          Center(
            child: txt(
              '${matched.length} lit   •   $attempts tries',
              15,
              Colors.white,
            ),
          ),
        ], color: ink),
        gap(22),
        if (matched.length == left.length) ...[
          pill('+5 XP earned', color: butter),
          gap(),
          title('Festival unlocked!'),
          gap(),
          action('Play again', Icons.replay, widget.host.beginPairs),
          for (final x in left.where((x) => missed.contains(x['id'])))
            tile(
              x['jp'],
              'Get a memory trick',
              Icons.lightbulb,
              () => widget.retry(x['id']),
            ),
        ] else
          for (int i = 0; i < left.length; i++) ...[
            Row(
              children: [piece(left[i], true), gap(), piece(right[i], false)],
            ),
            gap(),
          ],
      ],
    );
  }
}
