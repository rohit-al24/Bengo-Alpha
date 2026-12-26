part of 'main.dart';

class DayClock extends StatefulWidget {
  const DayClock({super.key, required this.until, required this.offset});
  final int until, offset;
  @override
  State<DayClock> createState() => _DayClockState();
}

class _DayClockState extends State<DayClock> {
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = Duration(
      milliseconds: math.max(
        0,
        widget.until - DateTime.now().millisecondsSinceEpoch - widget.offset,
      ),
    );
    final clock = [
      d.inHours,
      d.inMinutes % 60,
      d.inSeconds % 60,
    ].map((i) => i.toString().padLeft(2, '0')).join(':');
    return Text(
      clock,
      style: const TextStyle(
        color: night,
        fontWeight: FontWeight.w900,
        fontFeatures: [FontFeature.tabularFigures()],
        fontSize: 18,
      ),
    );
  }
}

extension Daily on Hub {
  Widget studyStreak() {
    final safe = data['protectedToday'] == true;
    final count = data['streak'] ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: safe
              ? [mint, Colors.white]
              : const [Color(0xffffe9ce), Color(0xfffff7ed)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                safe
                    ? Icons.verified_rounded
                    : Icons.local_fire_department_rounded,
                color: safe ? jade : const Color(0xffed6025),
                size: 21,
              ),
              gap(6),
              Expanded(
                child: txt('$count-day streak', 14, ink, FontWeight.w900),
              ),
              if (!safe && data['resetsAt'] != null)
                Tooltip(
                  message: 'Finish the daily mix before midnight',
                  child: DayClock(
                    until: data['resetsAt'],
                    offset: serverOffset,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void results() => run(() async {
    reports = List<Obj>.from((await api('story/results'))['posts']);
    go('Results');
  });
  void compose([Obj? player]) {
    toFriend = player;
    wordQuery.clear();
    go('Compose');
  }

  void readStory(Obj person, int id) => run(() async {
    wordStory = await api('story/view', {'id': id});
    storyAuthor = person;
    go('Word');
  });
  List<Widget> relayHeader() {
    final feed = social['stories'];
    if (feed == null) return [];
    final available = [
      for (final f in friends)
        for (final s in f['relay']?['stories'] ?? []) (f, s),
    ];
    final mine = feed['mine'] != null;
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bubble(
            'My story',
            Stack(
              clipBehavior: Clip.none,
              children: [
                portrait(me, 48),
                Positioned(
                  bottom: -5,
                  right: -5,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: jade,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(
                      mine ? Icons.insights_rounded : Icons.add_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            mine ? results : () => compose(),
            false,
          ),
          Container(
            width: 1,
            height: 58,
            margin: const EdgeInsets.fromLTRB(4, 6, 6, 0),
            color: const Color(0x336744db),
          ),
          Expanded(
            child: available.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: sub(mine ? 'Story posted' : 'Share a word'),
                  )
                : ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      dragDevices: ui.PointerDeviceKind.values.toSet(),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final pair in available)
                            bubble(
                              pair.$1['name'],
                              portrait(pair.$1, 48),
                              () => readStory(pair.$1, pair.$2['id']),
                              pair.$2['answered'] != null,
                              private: pair.$2['recipient'] != 0,
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    ];
  }

  Widget bubble(
    String text,
    Widget child,
    VoidCallback tap,
    bool seen, {
    bool private = false,
  }) => SizedBox(
    width: 80,
    child: TextButton(
      style: TextButton.styleFrom(padding: const EdgeInsets.all(4)),
      onPressed: tap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: paper,
              border: Border.all(
                color: seen
                    ? const Color(0xffcfcbdc)
                    : private
                    ? const Color(0xfff48b48)
                    : violet,
                width: 3,
              ),
            ),
            child: child,
          ),
          gap(5),
          Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: ink,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (private) txt('Private', 10, muted),
        ],
      ),
    ),
  );
  List<Widget> pairPanel(Obj f, {VoidCallback? close}) {
    final relay = f['relay'];
    final both = relay['you'] && relay['them'];
    return [
      gap(10),
      Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.auto_awesome_rounded, color: jade),
          txt("Kizuna · ${relay['days']}d", 14, jade, FontWeight.w800),
          if (both)
            const Icon(Icons.check_circle_rounded, color: jade, size: 19),
        ],
      ),
      sub(
        both
            ? 'Both answered today.'
            : relay['you']
            ? 'Waiting for their answer.'
            : relay['them']
            ? 'Your turn. Answer their word.'
            : 'Exchange a word today.',
      ),
      Wrap(
        children: [
          if (relay['sent'] == null)
            TextButton.icon(
              onPressed: () {
                close?.call();
                compose(f);
              },
              icon: const Icon(Icons.send_rounded, size: 16),
              label: const Text('Send a word'),
            )
          else
            TextButton(
              onPressed: () {
                close?.call();
                results();
              },
              child: const Text('Sent • results'),
            ),
          for (final s in relay['stories'])
            TextButton(
              onPressed: () {
                close?.call();
                readStory(f, s['id']);
              },
              child: Text(
                "${s['answered'] == null ? 'Answer' : 'Review'} ${s['recipient'] == 0 ? 'story' : 'private word'}",
              ),
            ),
        ],
      ),
    ];
  }

  List<Widget> composePage() {
    final query = wordQuery.text.trim().toLowerCase();
    final rows = vocab
        .where(
          (x) => [
            x['jp'],
            x['kana'],
            x['en'],
            x['ta'],
          ].any((s) => s.toString().toLowerCase().contains(query)),
        )
        .toList();
    return [
      title(
        toFriend == null ? 'Post a word story' : "Send to ${toFriend!['name']}",
      ),
      gap(6),
      sub(
        toFriend == null
            ? 'All accepted friends can answer until midnight IST. One story per day.'
            : 'Only this friend can answer. One private word per friend per day.',
      ),
      gap(),
      TextField(
        controller: wordQuery,
        onChanged: (_) => update(() {}),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          labelText: "Search ${me['level']} core vocabulary",
        ),
      ),
      gap(),
      if (rows.isEmpty) sub('No matching words.'),
      for (final x in rows)
        tile(
          x['jp'],
          "${x['kana']}  ·  ${meaning(x)}",
          Icons.translate_rounded,
          () async {
            final send = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text(
                  toFriend == null
                      ? 'Share with all friends?'
                      : "Send to ${toFriend!['name']}?",
                ),
                content: txt("${x['jp']}   ${x['kana']}\n${meaning(x)}"),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: Text(toFriend == null ? 'Post story' : 'Send word'),
                  ),
                ],
              ),
            );
            if (send == true) {
              run(() async {
                await api('story/post', {
                  'item': x['id'],
                  if (toFriend != null) 'uid': toFriend!['id'],
                });
                social = await api('social');
                go('Friends');
                toast('Word shared!');
              });
            }
          },
        ),
    ];
  }

  String seconds(int ms) => '${(ms / 1000).toStringAsFixed(1)}s';
  List<Widget> wordPage() {
    final s = wordStory;
    final done = s['item'] != null;
    final person =
        friends.where((p) => p['id'] == s['author']).firstOrNull ?? storyAuthor;
    return [
      Row(
        children: [
          playerFace(person),
          gap(8),
          Expanded(child: txt(person['name'], 19)),
          pill(s['level']),
        ],
      ),
      gap(),
      panel([
        Center(child: label('Choose the meaning')),
        gap(16),
        Center(child: txt(s['jp'], 35, ink, FontWeight.w900)),
        Center(child: txt(s['kana'], 18, jade)),
        Center(
          child: IconButton(
            tooltip: 'Listen',
            onPressed: () => say(s['kana']),
            icon: const Icon(Icons.volume_up_rounded, color: jade),
          ),
        ),
      ]),
      gap(15),
      if (!done) ...[
        for (final (i, o) in (s['options'] as List).indexed) ...[
          choice(
            i,
            meaning(o),
            () => run(() async {
              wordStory = await api('story/answer', {
                'id': s['id'],
                'choice': o['id'],
              });
              social = await api('social');
            }),
            game: true,
          ),
          gap(10),
        ],
        sub(
          'Your first answer and time since opening are visible to the sender.',
        ),
      ] else ...[
        panel([
          title(s['correct'] ? 'Correct!' : 'Remember this one'),
          gap(9),
          txt(meaning(s['item']), 18),
          gap(8),
          sub("Answered in ${seconds(s['elapsed'])} • Bond strengthened"),
        ], color: s['correct'] ? mint : butter),
        gap(),
        if (person['relay'] != null) ...pairPanel(person),
        gap(),
        action('Back to friends', Icons.groups_rounded, () => tab('Friends')),
      ],
    ];
  }

  List<Widget> resultsPage() => [
    title('My word stories'),
    gap(5),
    sub('Last seven days • Times start at first open.'),
    gap(),
    if (reports.isEmpty)
      sub('Post a word or send a private challenge to see results.'),
    for (final x in reports) ...[
      panel([
        label(
          "${x['day']}  ·  ${x['recipient'] == 0 ? 'Friends' : friends.where((p) => p['id'] == x['recipient']).firstOrNull?['name'] ?? 'Private'}",
        ),
        gap(),
        txt(x['item']['jp'], 23),
        sub(meaning(x['item'])),
        gap(),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            pill(
              "${x['viewers'].length} ${x['viewers'].length == 1 ? 'view' : 'views'}",
            ),
            pill(
              "${(x['viewers'] as List).where((v) => v['elapsed'] != null).length} answered",
            ),
            pill(
              "${(x['viewers'] as List).where((v) => v['correct'] == 1).length} correct",
              color: butter,
            ),
          ],
        ),
        for (final v in x['viewers'])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: playerFace(v),
            title: txt(v['name']),
            subtitle: sub(
              v['elapsed'] == null
                  ? 'Viewed • no answer'
                  : "${v['correct'] == 1 ? 'Correct' : 'Incorrect'}  ·  ${seconds(v['elapsed'])}",
            ),
          ),
      ]),
      gap(),
    ],
    action('Refresh results', Icons.refresh_rounded, results),
  ];
}
