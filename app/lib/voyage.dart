part of 'main.dart';

const cities = {
  'N5': 'Tokyo',
  'N4': 'Kyoto',
  'N3': 'Osaka',
  'N2': 'Hokkaido',
  'N1': 'Fuji',
};
const mini = {
  'slash': 'Samurai Slash',
  'train': 'Tokyo Train Rush',
  'ramen': 'Ramen House',
  'builder': 'Sentence Builder',
  'sound': 'Sound Hunter',
  'castle': 'Kanji Castle',
  'detective': 'Grammar Detective',
  'type': 'Type it',
  'raid': 'Dragon Raid',
};
const hints = {
  'slash': 'Beat the 12-second clock',
  'train': 'Listen for your train',
  'ramen': 'Serve the right order',
  'builder': 'Put the pieces in order',
  'sound': 'Listen and pick the meaning',
  'castle': 'Combine two components',
  'detective': 'Solve a grammar clue',
  'type': 'Recall in kana or romaji',
  'raid': 'Team up • 2–8 players',
};
const badges = [
  Icons.flash_on,
  Icons.train,
  Icons.ramen_dining,
  Icons.extension,
  Icons.headphones,
  Icons.castle,
  Icons.search,
  Icons.keyboard,
  Icons.whatshot,
];
const frameColors = {
  'Iris': jade,
  'Bamboo': Color(0xff009d81),
  'Midnight': Color(0xff243258),
  'Sunrise': Color(0xffff8147),
  'Imperial': Color(0xffc78209),
};
int age(String birth) {
  final d = DateTime.parse(birth), n = DateTime.now();
  return n.year -
      d.year -
      ((n.month < d.month || n.month == d.month && n.day < d.day) ? 1 : 0);
}

Widget tabsFor(List<String> names, int value, ValueChanged<int> tap) =>
    Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: lilac,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          for (final (i, name) in names.indexed)
            Expanded(
              child: InkWell(
                onTap: () => tap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: i == value ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: txt(
                    name,
                    13,
                    i == value ? jade : muted,
                    FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

extension Voyage on Hub {
  Widget framed(Obj p, double size) => Container(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: frameColors[p['frame']] ?? jade, width: 2),
    ),
    child: portrait(p, size),
  );
  Widget reading(String s, [String? kana, double size = 16]) {
    final re = RegExp('[一-龯々]+');
    if (!re.hasMatch(s)) return txt(s, size);
    Widget group(String text, String? k) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (k != null && k.isNotEmpty && k != text) txt(k, size * .59, jade),
        txt(text, size),
      ],
    );
    if (kana != null &&
        kana.isNotEmpty &&
        s.length <= 16 &&
        !kana.contains('〜') &&
        RegExp('[ぁ-んァ-ヶ]').hasMatch(kana)) {
      return group(s, kana);
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      alignment: WrapAlignment.center,
      children: [
        for (final m in RegExp(r'[一-龯々]+|[^一-龯々]{1,10}').allMatches(s))
          group(m[0]!, ruby[m[0]]),
      ],
    );
  }

  Future<void> correction(String wrong, String right) async {
    if (!mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    unawaited(SystemSound.play(SystemSoundType.click));
    await showDialog<void>(
      barrierDismissible: false,
      context: context,
      builder: (c) => AlertDialog(
        title: txt('One to remember', 21),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final ok in [false, true])
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ok
                        ? const Color(0xffdef9ea)
                        : const Color(0xffffe9eb),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        ok ? Icons.check_circle : Icons.cancel,
                        color: ok ? Colors.green : red,
                      ),
                      gap(8),
                      Expanded(
                        child: txt(
                          ok ? right : wrong,
                          16,
                          ok ? const Color(0xff00613f) : red,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  Future<void> coachSettings({
    Future<void> Function()? clearConversation,
  }) async {
    var mode = me['coach'] ?? 'Free talk', interests = me['interests'] ?? '';
    final save = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: title('Yuki'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              dropdown('Practice mode', mode, const [
                'Free talk',
                'Teacher',
                'Interview',
                'Travel',
                'Exam coach',
                'Pronunciation',
              ], (v) => mode = v),
              gap(),
              TextFormField(
                initialValue: interests,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Interests',
                  hintText: 'Food, trains, music…',
                ),
                onChanged: (v) => interests = v,
              ),
              sub('These topics are shared with your AI coach.'),
              if (clearConversation != null) ...[
                gap(10),
                sub(
                  'Yuki uses the last four text exchanges on this device for up to seven days.',
                ),
                TextButton.icon(
                  icon: const Icon(Icons.history_toggle_off),
                  label: const Text('Clear conversation'),
                  onPressed: () async {
                    try {
                      await clearConversation();
                      if (c.mounted) {
                        Navigator.pop(c);
                        toast('Conversation cleared.');
                      }
                    } catch (_) {
                      if (c.mounted) toast('Could not clear conversation.');
                    }
                  },
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save == true) {
      await run(() async {
        await api('coach', {'mode': mode, 'interests': interests});
        me['coach'] = mode;
        me['interests'] = interests;
      });
    }
  }

  List<Obj> get goals => List<Obj>.from(board['goals'] ?? []);
  int get claimed => goals.where((x) => x['claimed'] == true).length;
  List<Widget> today() {
    final done = data['dailyDone'] == true,
        due = (data['due'] ?? []) as List,
        weak = board['weak'] ?? 0;
    final next = (data['path'] as List? ?? [])
        .where(
          (p) =>
              p['locked'] == false &&
              p['status'] != 'claimed' &&
              p['supplement'] != 1,
        )
        .firstOrNull;
    return [
      Row(
        children: [
          Expanded(child: txt("Hi, ${me['name']}!", 23, ink, FontWeight.w900)),
          pill("${me['xp']} XP"),
        ],
      ),
      gap(),
      panel([
        Vista(
          done ? 'Day secured' : 'Daily streak',
          done ? 'おつかれさま！' : 'Words · Grammar · Kanji',
          done ? Icons.verified : Icons.local_fire_department,
        ),
        gap(8),
        studyStreak(),
        gap(10),
        action(
          done ? 'Continue your path' : 'Start daily mix  ·  +15 XP',
          done ? Icons.route : Icons.play_arrow,
          () => done ? tab('Path') : startQuiz('daily'),
        ),
      ], pad: 10),
      gap(),
      if (weak > 0)
        tile(
          'Memory Rescue',
          '$weak to revisit  ·  Up to 5 at a time',
          Icons.healing,
          () => startQuiz('rescue'),
          color: butter,
        ),
      if (due.isNotEmpty)
        tile(
          'Spaced review',
          '${due.length} due today',
          Icons.history,
          () => startQuiz('review'),
        ),
      tile(
        'Daily missions',
        '$claimed / 3 collected  ·  Choose any three',
        Icons.flag,
        () => go('Missions'),
      ),
      if (!done && next != null)
        tile(
          'Continue · ${cities[next["level"]]}',
          '${next["level"]} · Lesson ${next["number"]}',
          Icons.route,
          () => tab('Path'),
        ),
      tile(
        'My passport',
        '${board["coins"] ?? 0} Koban  ·  Cards & skills',
        Icons.auto_stories,
        () => go('Passport'),
        color: butter,
      ),
    ];
  }

  List<Widget> missions() => [
    title('Daily missions'),
    gap(),
    panel([
      label('$claimed of 3 rewards'),
      gap(),
      meter(claimed / 3),
      gap(),
      sub('Choose any three. Each earns 3 Koban and 10 XP.'),
    ]),
    gap(),
    for (final g in goals) ...[
      panel([
        Row(
          children: [
            Expanded(child: txt(g['label'])),
            gap(6),
            if (g['claimed'])
              const Icon(Icons.check_circle, color: jade)
            else if (g['count'] >= g['target'] && claimed < 3)
              FilledButton(
                onPressed: () => run(() async {
                  await api('mission', {'id': g['id']});
                  await refresh();
                  celebrate('xp', value: 10);
                }),
                child: const Text('Claim'),
              )
            else
              pill('${g["count"]} / ${g["target"]}'),
          ],
        ),
        gap(8),
        meter(math.min(1, g['count'] / g['target'])),
      ]),
      gap(10),
    ],
  ];
  void loadExtra(String url, String screen) => run(() async {
    extra = await api(url);
    filterCards = '';
    cardPage = 0;
    go(screen);
  });
  List<Widget> passport() {
    final path = List<Obj>.from(
      data['path'] ?? [],
    ).where((s) => s['supplement'] != 1);
    final scores = List<Obj>.from(board['skills'] ?? []);
    final axes = [
      'word',
      'grammar',
      'kanji',
      'reading',
      'listening',
      'speaking',
      'writing',
    ];
    final marks = axes
        .map((s) => scores.where((x) => x['skill'] == s).firstOrNull)
        .toList();
    return [
      Vista(
        'My passport',
        '${cities[me["level"]]} · ${me["level"]}',
        Icons.bookmark,
        city: me["level"],
      ),
      gap(),
      panel([
        label('Japan journey'),
        gap(),
        for (final l in levels)
          if (path.any((s) => s['level'] == l))
            stamp(l, path.where((s) => s['level'] == l).toList()),
      ]),
      gap(),
      galleryLink(),
      certLink(),
      tile(
        'Memory cards',
        'Collect words across your open lessons',
        Icons.style,
        () => loadExtra('collection', 'Collection'),
      ),
      tile(
        'Koban shop',
        '${board["coins"]} available',
        Icons.store,
        () => go('Shop'),
        color: butter,
      ),
      tile(
        'Weekly league',
        'View your group',
        Icons.leaderboard,
        () => loadExtra('league', 'League'),
      ),
      panel([
        label('Skill radar'),
        gap(),
        Center(
          child: SizedBox.square(
            dimension: 190,
            child: CustomPaint(
              painter: Radar([
                for (final x in marks) x == null ? 0.0 : x['hits'] / x['tries'],
              ]),
            ),
          ),
        ),
        gap(),
        for (final (i, x) in marks.indexed)
          Row(
            children: [
              Expanded(
                child: sub('${i + 1}  ·  ${i == 0 ? "Vocabulary" : axes[i]}'),
              ),
              txt(x == null ? '—' : '${x["hits"]} / ${x["tries"]}'),
            ],
          ),
      ]),
    ];
  }

  Widget stamp(String l, List<Obj> rows) {
    final n = rows
        .where((r) => ['claimed', 'claim'].contains(r['status']))
        .length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(
            n == rows.length ? Icons.verified : Icons.location_on,
            color: n == rows.length ? Colors.orange : jade,
          ),
          gap(10),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: txt('$l · ${cities[l]}')),
                    sub('$n / ${rows.length}'),
                  ],
                ),
                gap(5),
                meter(n / rows.length),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> shop() => [
    Vista('Koban shop', '${board["coins"]} Koban', Icons.monetization_on),
    gap(),
    for (final f in board['frames'])
      Card(
        child: ListTile(
          leading: framed({...me, 'frame': f['name']}, 36),
          title: txt(f['name']),
          subtitle: sub('Profile frame'),
          trailing: TextButton(
            onPressed: me['frame'] == f['name']
                ? null
                : () => run(() async {
                    await api('frame', {'name': f['name']});
                    await refresh();
                  }),
            child: Text(
              me['frame'] == f['name']
                  ? 'Equipped'
                  : f['owned']
                  ? 'Equip'
                  : 'Buy · ${f["cost"]}',
            ),
          ),
        ),
      ),
  ];
  List<Widget> league() => [
    Vista(
      'Weekly league',
      '${me["level"]} · Week of ${extra["start"]}',
      Icons.emoji_events,
    ),
    gap(),
    if (extra['list'].isEmpty) sub('Answer a question to enter this week.'),
    for (final (i, p) in List<Obj>.from(extra['list']).indexed)
      Card(
        child: ListTile(
          leading: txt('#${i + 1}', 18, jade),
          title: txt(p['name']),
          subtitle: sub(p['tier']),
          trailing: pill('${p["points"]} pts'),
        ),
      ),
  ];
  List<Widget> collection() {
    final rows = List<Obj>.from(extra['rows'])
        .where(
          (x) =>
              filterCards.isEmpty ||
              [
                x['jp'],
                x['kana'],
                meaning(x),
              ].join(' ').toLowerCase().contains(filterCards),
        )
        .toList();
    return [
      title('Memory cards'),
      sub('Flip to check your answer. Swipe to schedule your next review.'),
      gap(),
      if (rows.isNotEmpty)
        action(
          'Practise ${math.min(8, rows.length)} random cards',
          Icons.shuffle_rounded,
          () => recallCards((rows.toList()..shuffle()).take(8).toList()),
        ),
      gap(),
      TextField(
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          labelText: 'Find a word',
        ),
        onChanged: (v) => update(() {
          filterCards = v.toLowerCase();
          cardPage = 0;
        }),
      ),
      gap(),
      Row(
        children: [
          Expanded(child: sub('${rows.length} words')),
          if (rows.length > 24) ...[
            IconButton(
              onPressed: cardPage > 0 ? () => update(() => cardPage--) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            txt('${cardPage + 1} / ${(rows.length / 24).ceil()}'),
            IconButton(
              onPressed: (cardPage + 1) * 24 < rows.length
                  ? () => update(() => cardPage++)
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ],
      ),
      gap(),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: math.min(24, rows.length - cardPage * 24),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 218,
          mainAxisExtent: 152,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        itemBuilder: (_, i) {
          final x = rows[cardPage * 24 + i],
              n = (x['stage'] ?? 0) as int,
              tier = n >= 4
                  ? 4
                  : n > 0
                  ? n
                  : x['studied'] == 1
                  ? 1
                  : 0;
          return VaultCard(item: x, tier: tier, open: () => recallCards([x]));
        },
      ),
    ];
  }

  List<Widget> gameMenu() => [
    sub('First perfect run per game each day · Win Dragon Raid as a team'),
    gap(),
    for (final (i, k) in mini.keys.indexed) ...[
      ArcadeBanner(
        index: i,
        name: mini[k]!,
        reward: (board['paidGames'] ?? []).contains(k)
            ? 'Collected today'
            : 'Perfect · +${board["perfectXP"]?[k] ?? 5} XP',
        caption: hints[k]!,
        rounds: board['rounds']?[k] ?? 6,
        open: () => pickGame(k),
      ),
      gap(12),
    ],
    tile(
      'Weekly league',
      'Your group of up to 20',
      Icons.leaderboard,
      () => loadExtra('league', 'League'),
    ),
  ];
  Future<void> pickGame(String k) async {
    if (needsPack('arcade')) return;
    if (k == 'raid') {
      newRoom(k);
      return;
    }
    final mode = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              title(mini[k]),
              gap(),
              action('Play solo', Icons.person, () => Navigator.pop(c, 'solo')),
              gap(),
              action(
                'Invite a friend',
                Icons.people,
                () => Navigator.pop(c, 'friend'),
                color: mint,
              ),
            ],
          ),
        ),
      ),
    );
    if (mode == 'friend') newRoom(k);
    if (mode == 'solo') {
      run(() async {
        room = await api('practice', {'game': k});
        parts = [];
        typed = '';
        go('Room');
      });
    }
  }

  List<Widget> arcade() {
    final r = room,
        k = r['type'],
        q = r['question'],
        history = r['history'] as List,
        people = List<Obj>.from(r['people'])
          ..sort((a, b) => b['score'].compareTo(a['score']));
    final total = people.fold<int>(0, (n, p) => n + (p['score'] as int));
    final source = q?['source'] ?? k;
    final audio = source == 'train' || source == 'sound', raid = k == 'raid';
    void submit(String value) => run(() async {
      final next = await api('practice/answer', {
        'id': r['id'],
        'turn': r['turn'],
        'answer': value,
      });
      final last = next['history'].last;
      if (!last['correct'] && k != 'slash') {
        await correction(value, last['solution']);
      }
      room = next;
      parts = [];
      typed = '';
      if (next['question'] == null) {
        await refresh();
        celebrate('done');
      }
    });
    return [
      Vista(
        mini[k]!,
        raid
            ? '$total / ${r["goal"]} team points'
            : '${r["turn"]} / ${r["total"]}  ·  ×${r["combo"]} combo',
        badges[mini.keys.toList().indexOf(k)],
      ),
      gap(),
      if (raid) meter(math.min(1, total / r['goal'])),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final p in people)
            pill(
              '${p["name"]}  ${p["score"]}',
              color: p['uid'] == me['id'] ? butter : lilac,
            ),
        ],
      ),
      gap(),
      if (q == null) ...[
        title(
          r['state'] != 'done'
              ? 'Waiting for friends…'
              : raid
              ? (total >= r['goal'] ? 'Dragon defeated!' : 'Try another raid')
              : people.length > 1
              ? (people.first['score'] == people.last['score']
                    ? 'Draw'
                    : '${people.first["name"]} wins!')
              : 'Round complete',
        ),
        gap(),
        if (!raid || r['state'] == 'done')
          xpResult(
            r,
            history.any((entry) => entry['correct'] != true),
            lost: raid && total < r['goal'],
          ),
        gap(),
        action('Back to Play', Icons.sports_esports, () => tab('Play')),
        gap(),
        for (final x in history)
          ListTile(
            leading: Icon(
              x['correct'] ? Icons.check_circle : Icons.close,
              color: x['correct'] ? jade : red,
            ),
            title: txt(x['text']),
            subtitle: sub(x['solution']),
          ),
      ] else ...[
        panel([
          Row(
            children: [
              Expanded(child: label(hints[source] ?? 'Choose your reply')),
              if (k == 'slash')
                SlashClock(
                  key: ValueKey((r['id'], r['turn'])),
                  deadline: q['deadline'],
                  offset: serverOffset,
                  expire: () {
                    if (!busy &&
                        page == 'Room' &&
                        room['turn'] == r['turn'] &&
                        room['id'] == r['id']) {
                      submit('');
                    }
                  },
                ),
            ],
          ),
          gap(),
          if (audio)
            action('Play audio', Icons.volume_up, () => say(q['text']))
          else
            Center(
              child: source == 'castle'
                  ? reading(q['text'], q['kana'], 27)
                  : reading(q['text'], null, 20),
            ),
          if (k == 'builder') ...[
            gap(),
            txt(parts.join(), 19, jade),
            TextButton(
              onPressed: () => update(parts.clear),
              child: const Text('Reset'),
            ),
          ],
          if (k == 'type') ...[
            gap(),
            TextField(
              key: ValueKey((r['id'], r['turn'])),
              autocorrect: false,
              onChanged: (v) => typed = v,
              onSubmitted: submit,
              decoration: const InputDecoration(
                labelText: 'Japanese or romaji',
              ),
            ),
            gap(),
            action('Check', Icons.done, () => submit(typed)),
          ],
        ]),
        gap(),
        for (final (i, v) in List<String>.from(q['choices']).indexed)
          if (k != 'builder' || !parts.contains(v)) ...[
            choice(
              i,
              v,
              () {
                if (k == 'builder') {
                  update(() => parts.add(v));
                  if (parts.length < q['choices'].length) return;
                  submit(parts.join());
                } else {
                  submit(v);
                }
              },
              rich: source == 'castle'
                  ? reading(v, q['ruby']?[v])
                  : source == 'detective' ||
                        source == 'builder' ||
                        source == 'scene'
                  ? reading(v)
                  : null,
            ),
            gap(9),
          ],
        if (k == 'slash' && history.isNotEmpty)
          sub(
            history.last['correct']
                ? 'Hit!'
                : 'Miss · ${history.last["solution"]}',
          ),
      ],
    ];
  }

  Widget xpResult(Obj result, bool missed, {bool lost = false}) {
    final amount = result['earnedXP'] ?? 0;
    final text = amount > 0
        ? 'Perfect run!'
        : missed
        ? 'Try again with no mistakes'
        : lost
        ? 'Win the raid to earn XP'
        : result['perfectXP'] == 0
        ? 'Practice round'
        : 'Reward already collected';
    return panel(
      [
        Row(
          children: [
            pill('+$amount XP', color: amount > 0 ? butter : lilac),
            gap(10),
            Expanded(child: txt(text, 15, ink, FontWeight.w800)),
          ],
        ),
      ],
      color: amount > 0 ? mint : Colors.white,
      pad: 12,
    );
  }

  List<Widget> trips() => [
    for (final (i, t) in List<Obj>.from(board['topics'] ?? []).indexed) ...[
      ArcadeBanner(
        index: i % 9,
        name: t['name'],
        reward: (board['paidScenes'] ?? []).contains(t['name'])
            ? 'XP collected'
            : 'Perfect · +${board["perfectXP"]?["scene"] ?? 5} XP',
        caption: i == 0 && t['name'] == 'Lost luggage'
            ? 'Branching story'
            : 'Role play',
        rounds: t['total'],
        open: () => openScene(t['name']),
        scene: true,
        step:
            (board["routes"] as List? ?? [])
                .where((p) => p["route"] == t['name'])
                .firstOrNull?["step"] ??
            0,
      ),
      gap(12),
    ],
    if ((board['topics'] ?? []).isEmpty) sub("No scene topics published yet."),
  ];
  void openScene(String route, {String? choice, bool restart = false}) =>
      run(() async {
        if (needsPack('scenes')) return;
        extra = await api('scene', {
          'route': route,
          'restart': restart,
          if (choice != null) ...{'step': extra['step'], 'choice': choice},
        });
        if (extra['complete'] && choice != null) {
          await refresh();
          celebrate('done');
        }
        go('Scene');
      });
  List<Widget> sceneView() {
    final r = extra, route = r['route'], res = r['result'];
    return [
      Vista(route, '${r["step"]} / ${r["total"]} stops', Icons.travel_explore),
      gap(),
      if (res != null) ...[
        panel([
          txt(
            res['ok'] ? 'Nice work' : 'Try another reply',
            16,
            res['ok'] ? jade : red,
          ),
          sub(res['hint']),
        ]),
        gap(),
      ],
      if (r['complete']) ...[
        title('Journey complete'),
        gap(8),
        xpResult(r, (r['mistakes'] ?? 0) > 0),
        gap(),
        action('Replay', Icons.repeat, () => openScene(route, restart: true)),
        gap(),
        action('Explore more', Icons.map, () => tab('Play'), color: mint),
      ] else ...[
        panel([
          sub(r['cue']),
          gap(),
          Row(
            children: [
              Expanded(child: reading(r['jp'], null, 21)),
              IconButton(
                onPressed: () => say(r['jp']),
                icon: const Icon(Icons.volume_up),
              ),
            ],
          ),
        ]),
        gap(),
        for (final (i, v) in List<String>.from(r['choices']).indexed) ...[
          choice(i, v, () => openScene(route, choice: v), rich: reading(v)),
          gap(),
        ],
      ],
    ];
  }
}

class Vista extends StatelessWidget {
  const Vista(this.heading, this.caption, this.icon, {super.key, this.city});
  final String? city;
  final String heading, caption;
  final IconData icon;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/fuji.png',
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xff241556),
                  Color(0xdd5033ba),
                  Color(0x456849d0),
                ],
              ),
            ),
          ),
        ),
        if (city != null)
          Positioned.fill(child: CustomPaint(painter: Skyline(city!))),
        Positioned.fill(
          child: Motion((t) => CustomPaint(painter: Fireflies(t))),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    txt(heading, 23, Colors.white, FontWeight.w900),
                    gap(4),
                    txt(caption, 13, Colors.white),
                  ],
                ),
              ),
              gap(6),
              Motion(
                (t) => Transform.translate(
                  offset: Offset(0, 4 * math.sin(t)),
                  child: Transform.rotate(
                    angle: .1 * math.cos(t),
                    child: Icon(
                      icon,
                      size: 52,
                      color: butter,
                      shadows: const [
                        Shadow(
                          color: Color(0x88533090),
                          offset: Offset(0, 5),
                          blurRadius: 6,
                        ),
                      ],
                    ),
                  ),
                ),
                seconds: 3,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class Fireflies extends CustomPainter {
  Fireflies(this.t);
  final double t;
  @override
  void paint(Canvas c, Size s) {
    for (var i = 0; i < 18; i++) {
      final a = (i * .618 + t / (math.pi * 2)) % 1;
      c.drawCircle(
        Offset(
          (i * 61.7 + s.width * .6 + 7 * math.sin(i + t)) % s.width,
          s.height * (1 - a),
        ),
        1.0 + i % 3,
        Paint()..color = butter.withValues(alpha: .54 * math.sin(a * math.pi)),
      );
    }
  }

  @override
  bool shouldRepaint(Fireflies old) => t != old.t;
}

class Radar extends CustomPainter {
  Radar(this.scores);
  final List<double> scores;
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero);
    Offset point(int i, double f) =>
        center +
        Offset.fromDirection(
          2 * math.pi * i / scores.length - math.pi / 2,
          74 * f,
        );
    Path shape(double Function(int) r) => Path()
      ..addPolygon([
        for (int i = 0; i < scores.length; i++) point(i, r(i)),
      ], true);
    for (var i = 1; i <= 4; i++) {
      c.drawPath(
        shape((_) => i / 4),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0xffcdc5f3),
      );
    }
    for (final (i, v) in scores.indexed) {
      c.drawLine(center, point(i, 1), Paint()..color = lilac);
      final p = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(color: ink, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(c, point(i, 1.16) - Offset(p.width / 2, p.height / 2));
      c.drawCircle(point(i, v), 3, Paint()..color = jade);
    }
    c.drawPath(
      shape((i) => scores[i]),
      Paint()..color = jade.withValues(alpha: .25),
    );
    c.drawPath(
      shape((i) => scores[i]),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = jade,
    );
  }

  @override
  bool shouldRepaint(Radar old) => !listEquals(scores, old.scores);
}

extension StudyCircles on Hub {
  List<Widget> circles() => [
    title('Study circles'),
    gap(),
    sub(
      'Save a team of up to seven friends. Check daily mixes and invite your team to a raid.',
    ),
    gap(),
    action('New circle', Icons.group_add, () => editCircle()),
    gap(),
    for (final g in extra['groups']) ...[
      panel([
        Row(
          children: [
            Expanded(child: txt(g['name'], 19)),
            IconButton(
              onPressed: () => editCircle(g),
              icon: const Icon(Icons.edit),
            ),
          ],
        ),
        for (final p in g['people'])
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: txt(p['name']),
            trailing: Icon(
              p['done'] ? Icons.verified : Icons.schedule,
              color: p['done'] ? jade : muted,
            ),
          ),
        if (g['people'].isNotEmpty)
          action(
            'Invite to Dragon Raid',
            Icons.groups,
            () => run(() async {
              room = await api('rooms', {
                'type': 'raid',
                'friends': [for (final p in g['people']) p['id']],
              });
              go('Room');
            }),
          ),
      ]),
      gap(),
    ],
  ];
  Future<void> editCircle([Obj? current]) async {
    String name = current?['name'] ?? '';
    final selected = <int>{for (final p in current?['people'] ?? []) p['id']};
    final done = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: txt('Study circle', 19),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  enabled: current == null,
                  onChanged: (v) => set(() => name = v.trim()),
                  maxLength: 24,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                for (final f in friends.where((x) => x['state'] == 'accepted'))
                  CheckboxListTile(
                    value: selected.contains(f['id']),
                    title: txt(f['name']),
                    onChanged: (v) => set(() {
                      if (v == true && selected.length < 7) {
                        selected.add(f['id']);
                      } else {
                        selected.remove(f['id']);
                      }
                    }),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: name.isEmpty || selected.isEmpty && current == null
                  ? null
                  : () => Navigator.pop(c, true),
              child: Text(
                selected.isEmpty && current != null ? 'Remove circle' : 'Save',
              ),
            ),
          ],
        ),
      ),
    );
    if (done == true) {
      await run(() async {
        await api('circles', {'name': name, 'ids': selected.toList()});
        extra = await api('circles');
      });
    }
  }
}

class SlashClock extends StatefulWidget {
  const SlashClock({
    super.key,
    required this.deadline,
    required this.offset,
    required this.expire,
  });
  final int deadline, offset;
  final VoidCallback expire;
  @override
  State<SlashClock> createState() => _SlashClockState();
}

class _SlashClockState extends State<SlashClock> {
  late final Timer timer;
  int get ms => math.max(
    0,
    widget.deadline - DateTime.now().millisecondsSinceEpoch - widget.offset,
  );
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (ms == 0) {
        widget.expire();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      CircularProgressIndicator(
        value: (ms / 12000).clamp(0, 1),
        color: ms > 3000 ? jade : red,
      ),
      txt((ms / 1000).ceil()),
    ],
  );
}

class Skyline extends CustomPainter {
  Skyline(this.city);
  final String city;
  @override
  void paint(Canvas c, Size s) {
    final ink = Paint()..color = const Color(0x991e174d);
    c.translate(s.width * .68, s.height);
    void peak(double x, double y, double w, double h) {
      c.drawPath(
        Path()
          ..moveTo(x - w, y)
          ..lineTo(x, y - h)
          ..lineTo(x + w, y)
          ..close(),
        ink,
      );
    }

    switch (city) {
      case 'N5':
        for (var i = -4; i <= 5; i++) {
          c.drawRect(
            Rect.fromLTWH(i * 15, -(15 + i * i % 14).toDouble(), 13, 30),
            ink,
          );
        }
        peak(0, 0, 27, 88);
        c.drawRect(const Rect.fromLTWH(-14, -57, 28, 6), ink);
        c.drawRect(const Rect.fromLTWH(-4, -95, 8, 32), ink);
      case 'N4':
      case 'N3':
        for (int i = 0; i < 4; i++) {
          final w = 38.0 - i * 5, y = -18.0 * i;
          c.drawRect(Rect.fromLTWH(-w * .55, y - 16, w * 1.1, 16), ink);
          peak(0, y - 14, w, 14);
        }
      case 'N2':
        for (var i = -3; i <= 3; i++) {
          peak(20.0 * i, 0, 22, 35.0 + 10 * (i * i % 5));
        }
      default:
        peak(0, 0, 94, 80);
    }
  }

  @override
  bool shouldRepaint(Skyline old) => old.city != city;
}
