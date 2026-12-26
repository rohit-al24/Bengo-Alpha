part of 'main.dart';

class BattleClock extends StatefulWidget {
  const BattleClock({super.key, required this.r, required this.sync});
  final Obj r;
  final VoidCallback sync;
  @override
  State<BattleClock> createState() => _BattleClockState();
}

class _BattleClockState extends State<BattleClock> {
  final elapsed = Stopwatch()..start();
  late final Timer ticker;
  bool synced = false;
  @override
  void initState() {
    super.initState();
    ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      setState(() {});
      if (!synced && left <= 0) {
        synced = true;
        widget.sync();
      }
    });
  }

  int get left =>
      math.max(0, (widget.r['left'] as int) - elapsed.elapsedMilliseconds);
  @override
  void didUpdateWidget(BattleClock old) {
    super.didUpdateWidget(old);
    if (old.r != widget.r) {
      elapsed.reset();
      synced = false;
    }
  }

  @override
  void dispose() {
    ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final danger = left < 4000 && widget.r['phase'] == 'play';
    return Row(
      children: [
        Icon(Icons.timer_rounded, color: danger ? red : jade, size: 20),
        gap(6),
        Expanded(
          child: LinearProgressIndicator(
            value: left / widget.r['duration'],
            color: danger ? red : jade,
            backgroundColor: lilac,
            minHeight: 10,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        gap(10),
        SizedBox(
          width: 43,
          child: txt(
            '${(left / 1000).ceil()}s',
            18,
            danger ? red : jade,
            FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

Widget arenaBanner(String line, {bool winner = false}) => Container(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(26),
    boxShadow: depth,
  ),
  clipBehavior: Clip.antiAlias,
  child: Stack(
    alignment: Alignment.center,
    children: [
      Positioned.fill(child: Motion((t) => CustomPaint(painter: Twilight(t)))),
      Padding(
        padding: const EdgeInsets.fromLTRB(17, 22, 17, 24),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  pill(winner ? 'VICTORY' : '2–8 PLAYERS', color: butter),
                  gap(8),
                  Text(
                    'Battle Royale',
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -.8,
                      shadows: [Shadow(color: night, blurRadius: 6)],
                    ),
                  ),
                  gap(4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: night.withValues(alpha: .76),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: txt(line, 13, Colors.white),
                  ),
                ],
              ),
            ),
            gap(5),
            Motion(
              (t) => Transform.translate(
                offset: Offset(0, 5 * math.sin(t)),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.rotate(
                      angle: .12 * math.cos(t),
                      child: const Icon(
                        Icons.shield_rounded,
                        size: 91,
                        color: Color(0xffef8e24),
                        shadows: [
                          Shadow(
                            color: night,
                            blurRadius: 8,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                    ),
                    Transform.rotate(
                      angle: .12 * math.cos(t),
                      child: const Icon(
                        Icons.shield_rounded,
                        size: 82,
                        color: butter,
                      ),
                    ),
                    const Icon(
                      Icons.emoji_events_rounded,
                      size: 53,
                      color: night,
                    ),
                    const Positioned(
                      right: 0,
                      top: 2,
                      child: Icon(Icons.auto_awesome, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  ),
);
Widget rules() => ExpansionTile(
  tilePadding: EdgeInsets.zero,
  leading: const Icon(Icons.info_outline_rounded, color: jade),
  title: txt('How to survive', 16),
  childrenPadding: const EdgeInsets.only(bottom: 12),
  children: [
    for (final pair in [
      (
        Icons.favorite_rounded,
        'Four hearts. Lose one for a miss or timeout, two in the final three rounds.',
      ),
      (
        Icons.bolt_rounded,
        'Answer quickly for up to 150 points plus a combo bonus. Watch the timer shrink every four rounds.',
      ),
      (
        Icons.shield_rounded,
        'Every two consecutive hits earn a shield. It automatically blocks one damage.',
      ),
      (
        Icons.flash_on_rounded,
        'Every three consecutive hits earn a knife. Pick a rival before answering. A correct answer uses it to deal one damage. Carry one of each.',
      ),
      (
        Icons.emoji_events_rounded,
        'Last survivor wins. After the final round, hearts, points and correct answers decide. Exact ties share the win. You need a correct answer to win.',
      ),
      (
        Icons.stars_rounded,
        'Answer at least once to earn 5 XP. Get 1 per attempt, 2 per correct answer and 1 for each correct answer in the first half of the timer. Every three in your best combo adds 1. Win for 20 plus 2 per prior consecutive win, up to 10 extra.',
      ),
    ])
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(pair.$1, color: jade),
        title: sub(pair.$2),
      ),
  ],
);

extension Royale on Hub {
  List<Widget> lobby() {
    final group = List<Obj>.from(room['people']),
        allowed = List<String>.from(room['allowed']);
    final host = room['owner'] == me['id'],
        joined = group.every((e) => e['joined'] == 1);
    final picked = List<String>.from(room['range']);
    final lockedBy = <String, List<String>>{};
    for (final l in levels.where((x) => !allowed.contains(x))) {
      final reason = group
          .where((p) => levels.indexOf(p['level']) < levels.indexOf(l))
          .map(
            (p) =>
                "${p['uid'] == me['id']
                    ? 'You'
                    : group.where((a) => a['name'] == p['name']).length > 1
                    ? '@${p['username']}'
                    : p['name']} (${p['level']})",
          )
          .join(', ');
      (lockedBy[reason] ??= []).add(l);
    }
    return [
      arenaBanner('Lobby  ·  ${group.length} players'),
      gap(16),
      label('Battle levels • ${picked.length} selected'),
      gap(7),
      sub(
        host
            ? 'Pick any combination. Keep at least one level selected.'
            : 'The host chooses from levels everyone has reached.',
      ),
      gap(12),
      Wrap(
        spacing: 7,
        runSpacing: 6,
        children: [
          for (final l in levels)
            FilterChip(
              label: Text(l),
              selected: picked.contains(l),
              showCheckmark: true,
              selectedColor: lilac,
              avatar: allowed.contains(l)
                  ? null
                  : const Icon(Icons.lock_outline_rounded, size: 17),
              onSelected: !host || !allowed.contains(l)
                  ? null
                  : (selected) {
                      if (!selected && picked.length == 1) {
                        toast('Keep at least one level selected.');
                        return;
                      }
                      run(() async {
                        final next = [...picked];
                        if (selected) {
                          next.add(l);
                        } else {
                          next.remove(l);
                        }
                        room = await api('battle-levels', {
                          'id': room['id'],
                          'levels': next,
                        });
                      });
                    },
            ),
        ],
      ),
      if (lockedBy.isNotEmpty) ...[
        gap(10),
        panel(
          [
            for (final e in lockedBy.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 17,
                      color: muted,
                    ),
                    gap(6),
                    Expanded(
                      child: sub(
                        "${e.value.join(' / ')} locked • Below the required level — ${e.key}.",
                      ),
                    ),
                  ],
                ),
              ),
          ],
          pad: 10,
          color: lilac,
        ),
      ],
      gap(12),
      for (final p in group)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: playerFace(p),
          title: txt(p['name']),
          subtitle: sub(
            "${p['level']}  ·  ${p['joined'] == 0
                ? 'Invited'
                : p['uid'] == room['owner']
                ? 'Host'
                : 'Ready'}",
          ),
          trailing: p['joined'] == 1
              ? const Icon(Icons.check_circle, color: jade)
              : host && group.length > 2
              ? IconButton(
                  tooltip: 'Remove invitation',
                  onPressed: () => run(() async {
                    room = await api('dismiss', {
                      'id': room['id'],
                      'uid': p['uid'],
                    });
                  }),
                  icon: const Icon(Icons.close),
                )
              : const Icon(Icons.schedule),
        ),
      gap(),
      if (host) ...[
        dropdown('Battle mode', variant, const [
          'Classic',
          'Teams',
          'Sudden death',
          'Ranked',
          'Tournament',
        ], (v) => update(() => variant = v)),
        gap(6),
        sub(switch (variant) {
          'Teams' =>
            'Even teams. Surviving hearts break the tie before points.',
          'Sudden death' => 'One heart and no shields.',
          'Tournament' => 'Lowest survivor drops every three rounds.',
          'Ranked' => 'Correct answers contribute to the weekly league.',
          _ => 'Five in a row earns a 100 point bonus.',
        }),
        gap(),
      ],
      if (host)
        action(
          joined ? 'Start battle' : 'Waiting for friends',
          Icons.play_arrow_rounded,
          joined
              ? () => run(() async {
                  room = await api('start', {
                    'id': room['id'],
                    'levels': picked,
                    'variant': variant,
                  });
                })
              : null,
        )
      else
        sub('The host starts after everyone joins.'),
      rules(),
      TextButton(
        onPressed: () => run(() async {
          social = await api('leave', {'id': room['id']});
          go('Friends');
        }),
        child: Text(host ? 'Cancel battle' : 'Leave lobby'),
      ),
    ];
  }

  List<Widget> battlePage() {
    final r = room;
    if (r['state'] == 'waiting') return lobby();
    if (r['state'] == 'closed') {
      return [
        title('Battle closed'),
        gap(),
        action('Friends', Icons.groups, () => tab('Friends')),
      ];
    }
    final phase = r['phase'],
        players = List<Obj>.from(r['people']),
        history = List<Obj>.from(r['history']);
    final self = players.firstWhere((p) => p['uid'] == me['id']);
    final alive = self['hp'] > 0, won = (r['winners'] ?? []).contains(me['id']);
    final others = players.where((p) => p != self && p['hp'] > 0);
    final done = phase == 'done', play = phase == 'play';
    final locked = r['choice'] != null;
    final q = r['question'];
    final last = history.lastOrNull,
        out = last?['result'],
        item = last?['item'];
    final kind = q?['kind'], n = r['turn'] + 1;
    final armed =
        r['target'] ??
        (armedTurn == r['turn'] && armedRoom == r['id'] ? knifeTarget : null);
    final sorted = [...players]
      ..sort((a, b) {
        final hp = b['hp'].compareTo(a['hp']);
        if (hp != 0) return hp;
        final order = (b['eliminated'] ?? 13).compareTo(a['eliminated'] ?? 13);
        if (order != 0) return order;
        final score = b['score'].compareTo(a['score']);
        return score != 0 ? score : b['correct'].compareTo(a['correct']);
      });
    Widget standings() => scoreGrid(sorted, self, play, done, r);
    if (!done) {
      final main = <Widget>[
        Wrap(
          spacing: 7,
          runSpacing: 6,
          children: [
            pill("Round $n / ${r['total']}"),
            pill("${self['hp']} HP", color: const Color(0xffffdbe7)),
            pill("×${self['combo']} combo", color: butter),
            if (self['shield']) pill('Shield'),
            if (self['knife']) pill('Knife'),
          ],
        ),
        gap(10),

        if (phase == 'ready') ...[
          arenaBanner("Get ready  ·  ${r['range'].join('  ')}"),
          gap(),
          sub(
            "${r['variant'] ?? 'Classic'} · Lock an answer before time runs out. The clock continues if you leave.",
          ),
        ] else if (phase == 'reveal') ...[
          if (out != null) ...[impact(self, out, portrait(self, 72)), gap(10)],
          panel([
            title(
              out == null
                  ? 'Spectating'
                  : out['correct']
                  ? "+${out['points']} points!"
                  : out['timeout']
                  ? 'Time’s up'
                  : 'Try this again',
            ),
            if (out != null) ...[
              gap(6),
              sub(
                [
                  if (out['blocked']) 'Shield blocked a hit',
                  if (out['hit'] != null)
                    "Knife sent to ${players.firstWhere((p) => p['uid'] == out['hit'])['name']}",
                  if (self['combo'] > 0 && self['combo'] % 5 == 0)
                    'Power surge +100',
                  if (self['shield'] &&
                      self['combo'] > 0 &&
                      self['combo'] % 2 == 0)
                    'Shield earned',
                  if (self['combo'] > 0 && self['combo'] % 3 == 0)
                    'Knife ready',
                  if (out['lost'] > 0) "Lost ${out['lost']} HP",
                  if (!alive) 'Eliminated',
                  if (r['finalRound'] == true)
                    'Final results next'
                  else if (alive)
                    'Next round soon',
                ].join(' • '),
              ),
            ],
            const Divider(),
            txt(item['jp'], 25),
            txt(item['kana'], 16, jade),
            gap(6),
            txt(
              kind == 'arcade' || item['source'] != null
                  ? item['en']
                  : meaning(item),
            ),
          ], color: out?['correct'] == true ? mint : butter),
        ] else if (play) ...[
          if (!alive) ...[label('Spectating • You’re out'), gap(6)],
          if (n >= 10) txt('Final storm • misses cost 2 HP', 14, red),
          panel([
            label(
              kind == 'arcade'
                  ? "${q['level']} · ${mini[q['source']] ?? (q['source'] == 'scene' ? 'Scene' : 'Battle Royale')}"
                  : "${q['level']}  ·  ${kind == 'kanji'
                        ? 'Choose the reading'
                        : kind == 'grammar'
                        ? 'How is this pattern used?'
                        : 'Choose the meaning'}",
            ),
            gap(7),
            if (['train', 'sound'].contains(q['source']))
              action('Play audio', Icons.volume_up, () => say(q['jp']))
            else
              Center(
                child: kind == 'kanji'
                    ? txt(q['jp'], 28, ink, FontWeight.w900)
                    : reading(q['jp'], q['kana'], 25),
              ),
            if (kind == 'grammar') Center(child: sub(q['example'])),
          ], pad: 14),
          gap(10),
          if (self['knife'] && alive && !locked) ...[
            label('Knife • optional target'),
            Wrap(
              spacing: 5,
              children: [
                for (final p in others)
                  if (self["team"] == null || p["team"] != self["team"])
                    ChoiceChip(
                      label: Text(p['name']),
                      selected: armed == p['uid'],
                      onSelected: (v) => update(() {
                        armedTurn = r['turn'];
                        armedRoom = r['id'];
                        knifeTarget = v ? p['uid'] : null;
                      }),
                    ),
              ],
            ),
            gap(6),
          ],
          if (locked)
            panel([
              txt('Answer locked', 18),
              sub('Watch the arena until the reveal.'),
            ], color: mint)
          else if (alive)
            answerGrid(
              [
                for (final o in q['options'])
                  kind == 'kanji'
                      ? o['kana'] as String
                      : kind == 'arcade'
                      ? o['en'] as String
                      : meaning(o),
              ],
              (i) {
                final o = q['options'][i];

                run(() async {
                  room = await api('battle', {
                    'id': r['id'],
                    'turn': r['turn'],
                    'choice': o['id'],
                    'target': ?armed,
                  });
                });
              },
            ),
        ],
      ];
      return [
        LayoutBuilder(
          builder: (_, box) {
            final left = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: main,
            );
            if (box.maxWidth >= 790) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: left),
                  gap(18),
                  Expanded(flex: 2, child: standings()),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [left, gap(9), standings()],
            );
          },
        ),
      ];
    }
    return [
      arenaBanner(
        won
            ? 'You won!'
            : (r['winners'] as List).isEmpty
            ? 'No winner this time'
            : 'Battle finished',
        winner: won,
      ),
      gap(16),
      panel([
        if ((r['winners'] as List).isNotEmpty) ...[
          label(
            (r['winners'] as List).length > 1 ? 'Shared victory' : 'Champion',
          ),
          gap(5),
          txt(
            players
                .where((p) => r['winners'].contains(p['uid']))
                .map((p) => p['name'])
                .join(' & '),
            19,
          ),
          gap(10),
        ],
        if (r['reward'] != null)
          battleReward(r['reward'])
        else
          title(
            self['attempts'] == 0
                ? 'No answers submitted'
                : "+${self['xp']} XP earned",
          ),
        gap(6),
        sub(
          "${self['attempts']} answered  ·  ${self['correct']} correct  ·  Best combo ×${self['best']}  ·  ${self['streak']} consecutive wins",
        ),
      ], color: lilac),
      gap(),
      standings(),
      gap(),
      action(
        'Create another battle',
        Icons.replay_rounded,
        () => newRoom('royale'),
      ),
      gap(),
      label('Review the cards'),
      gap(),
      for (final e in history)
        tile(
          e['item']['jp'],
          "${e['item']['kana']}\n${meaning(e['item'])}",
          e['result'] == null
              ? Icons.visibility
              : e['result']['correct']
              ? Icons.check_circle
              : Icons.school,
          () => e['kind'] == 'arcade'
              ? say(e['item']['jp'])
              : coach(e['item']['id']),
        ),
    ];
  }
}

Widget impact(Obj player, Obj result, Widget avatar) {
  final attack = result['hit'] != null,
      block = result['blocked'] == true,
      good = result['correct'] == true;
  return TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 1250),
    builder: (context, v, child) {
      final t = MediaQuery.disableAnimationsOf(context) ? 1.0 : v;
      final wave = math.sin(t * math.pi);
      final burst = Curves.easeOutBack.transform((t * 3).clamp(0.0, 1.0));
      return Container(
        height: 90,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            colors: good || block
                ? [night, jade]
                : const [Color(0xff481753), Color(0xffb93467)],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (int i = 0; i < 16; i++)
              Transform.translate(
                offset: Offset(
                  math.cos(i * 2.4) * (28 + wave * 135),
                  math.sin(i * 2.4) * (18 + wave * 39),
                ),
                child: Opacity(
                  opacity: wave,
                  child: Icon(
                    i % 2 == 0 ? Icons.star_rounded : Icons.auto_awesome,
                    size: 12 + i % 4 * 2.0,
                    color: i % 2 == 0 ? butter : Colors.white,
                  ),
                ),
              ),
            Transform.translate(
              offset: Offset(good ? 0 : wave * math.sin(38 * t) * 9, 0),
              child: Transform.scale(scale: burst, child: avatar),
            ),
            if (block || player['shield'])
              Transform.translate(
                offset: Offset(38 * burst, 12),
                child: const Icon(
                  Icons.shield_rounded,
                  color: Color(0xff80faff),
                  size: 35,
                  shadows: [Shadow(color: night, blurRadius: 8)],
                ),
              ),
            if (attack)
              Transform.translate(
                offset: Offset(330 * t - 100, -7),
                child: Transform.rotate(
                  angle: t * 8,
                  child: const Icon(
                    Icons.bolt_rounded,
                    color: butter,
                    size: 52,
                  ),
                ),
              ),
            if (player['combo'] >= 2)
              Positioned(
                left: 14,
                child: Transform.scale(
                  scale: burst,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 28,
                        color: butter,
                      ),
                      txt("×${player['combo']}", 19, Colors.white),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

extension ArenaLayout on Hub {
  Widget scoreGrid(
    List<Obj> players,
    Obj self,
    bool play,
    bool done,
    Obj r,
  ) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = math.min(
        players.length,
        ((box.maxWidth + 8) / (136 * scale.clamp(1.0, 1.7))).floor().clamp(
          1,
          4,
        ),
      );
      final width = (box.maxWidth - (columns - 1) * 8) / columns;
      Widget player(Obj p, int rank) {
        final you = self == p, win = (r['winners'] ?? []).contains(p['uid']);
        final hp = p['hp'] as int;
        return SizedBox(
          width: width,
          child: Material(
            color: win
                ? const Color(0xffffefc2)
                : you
                ? lilac
                : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
              side: BorderSide(color: you ? jade : const Color(0xffe1dcf4)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(17),
              onTap: () => showPlayer(p),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        portrait(p, 30),
                        gap(5),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                you ? 'You' : p['name'],
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: ink,
                                ),
                              ),
                              FittedBox(
                                child: txt(
                                  "${p['team'] == null ? '' : 'T${p["team"]} · '}${p['score']} pts",
                                  13,
                                  jade,
                                  FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (win)
                          const Icon(
                            Icons.emoji_events,
                            color: Colors.orange,
                            size: 17,
                          )
                        else if (play && p['locked'])
                          const Icon(Icons.lock_rounded, color: jade, size: 14)
                        else
                          txt('#$rank', 11, muted),
                      ],
                    ),
                    gap(5),
                    SizedBox(
                      height: 16,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            if (hp == 0)
                              txt('Out', 12, muted)
                            else
                              for (int i = 0; i < 4; i++)
                                Icon(
                                  Icons.favorite_rounded,
                                  size: 15,
                                  color: i < hp ? red : const Color(0xffddd9e9),
                                ),
                            if (p['shield'])
                              const Icon(Icons.shield, size: 15, color: jade),
                            if (p['knife'])
                              const Icon(
                                Icons.bolt,
                                size: 16,
                                color: Colors.orange,
                              ),
                            if (p['combo'] > 1)
                              txt(" ×${p['combo']}", 12, jade),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          label(
            done
                ? 'Final standings'
                : 'Arena • ${players.where((p) => p['hp'] > 0).length} still in',
          ),
          gap(9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final (i, p) in players.indexed) player(p, i + 1)],
          ),
          gap(7),
          sub('Tap a player to see their profile.'),
        ],
      );
    },
  );
  Widget answerGrid(
    List<String> answers,
    ValueChanged<int> answer,
  ) => LayoutBuilder(
    builder: (context, box) {
      final size = MediaQuery.textScalerOf(context);
      final compact =
          box.maxWidth >= 302 &&
          answers.every((a) {
            final measure = TextPainter(
              text: TextSpan(
                text: a,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Roboto',
                  fontFamilyFallback: ['BenTamil', 'BenJP'],
                ),
              ),
              textDirection: TextDirection.ltr,
              textScaler: size,
              maxLines: box.maxWidth > 470 ? 4 : 3,
            )..layout(maxWidth: (box.maxWidth - 10) / 2 - 65);
            final ok = !measure.didExceedMaxLines;
            measure.dispose();
            return ok;
          });
      final cols = compact ? 2 : 1;
      return Column(
        children: [
          for (int i = 0; i < answers.length; i += cols)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int j = i; j < i + cols; j++) ...[
                      if (j > i) gap(10),
                      Expanded(
                        child: j >= answers.length
                            ? const SizedBox.shrink()
                            : choice(
                                j,
                                answers[j],
                                () => answer(j),
                                game: true,
                                rich: room['question']?['source'] == 'castle'
                                    ? reading(
                                        answers[j],
                                        room['question']['ruby']?[answers[j]],
                                      )
                                    : null,
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
