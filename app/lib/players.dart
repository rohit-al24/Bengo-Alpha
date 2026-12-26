part of 'main.dart';

String pathName(Obj p) => p['target'] == null || p['level'] == p['target']
    ? "${p['level']}"
    : "${p['level']} → ${p['target']}";

extension Players on Hub {
  Widget courseSelector() {
    final single = !rangeMode;
    final ordered = [level, target]
      ..sort((a, b) => levels.indexOf(a).compareTo(levels.indexOf(b)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label('Study plan'),
        gap(8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('One level')),
              ButtonSegment(value: true, label: Text('Level range')),
            ],
            selected: {rangeMode},
            onSelectionChanged: (v) => update(() {
              rangeMode = v.first;
              if (!rangeMode) {
                target = level;
              } else {
                if (level == 'N1') level = 'N2';
                target = levels[levels.indexOf(level) + 1];
              }
            }),
          ),
        ),
        gap(13),
        if (single)
          dropdown(
            'Level',
            level,
            levels,
            (v) => update(() {
              level = v;
              target = v;
            }),
          )
        else
          Row(
            children: [
              Expanded(
                child: dropdown(
                  'From',
                  level,
                  levels,
                  (v) => update(() {
                    level = v;
                    if (target == v) {
                      target = levels[(levels.indexOf(v) + 1).clamp(0, 4)];
                      if (target == v) target = "N2";
                    }
                  }),
                ),
              ),
              gap(10),
              Expanded(
                child: dropdown(
                  'To',
                  target,
                  levels.where((l) => l != level).toList(),
                  (v) => update(() => target = v),
                ),
              ),
            ],
          ),
        gap(7),
        sub(
          single
              ? 'Study $level only.'
              : 'Your path runs from ${ordered.first} to ${ordered.last}.',
        ),
      ],
    );
  }

  Widget playerFace(Obj p, [double size = 40]) => Semantics(
    button: true,
    label: "View ${p['name']}’s profile",
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showPlayer(p),
      child: portrait(p, size),
    ),
  );
  Widget playerStats(Obj p) => Column(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Center(child: portrait(p, 88)),
      gap(6),
      title(p['name']),
      sub("@${p['username']}"),
      gap(14),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          pill(pathName(p)),
          if (p['xp'] != null) pill("${p['xp']} XP", color: butter),
          if (p['learned'] != null) pill("${p['learned']} cards learned"),
        ],
      ),
      if (p['stamps'] != null && p['stamps'].isNotEmpty) ...[
        gap(),
        label('Lesson stamps'),
        albums(List<Obj>.from(p['stamps'])),
      ],
      if (p['wins'] != null) ...[
        gap(18),
        Row(
          children: [
            Expanded(
              child: stat('Battle wins', p['wins'], Icons.emoji_events_rounded),
            ),
            gap(8),
            Expanded(
              child: stat(
                'Win streak',
                p['streak'],
                Icons.local_fire_department_rounded,
              ),
            ),
          ],
        ),
      ],
    ],
  );
  Widget stat(String name, int n, IconData icon) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: paper,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        Icon(icon, color: jade),
        txt(n, 21, ink, FontWeight.w900),
        sub(name),
      ],
    ),
  );
  Future<void> showPlayer(Obj p) async {
    final uid = p['uid'] ?? p['id'];
    final relay = friends.where((x) => x['id'] == uid).firstOrNull?['relay'];
    final details = p['joined'] == 0
        ? Future<Obj>.value(p)
        : api('player/$uid');
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (c) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FutureBuilder<Obj>(
              future: details,
              builder: (_, snapshot) {
                if (snapshot.hasError) {
                  return sub('Player details are unavailable.');
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  );
                }
                return playerStats(snapshot.data!);
              },
            ),
            if (relay != null) ...[
              gap(16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: jade),
                  gap(7),
                  Flexible(
                    child: txt("Kizuna · ${relay['days']}d together", 15, jade),
                  ),
                ],
              ),
            ],
            if (p['score'] != null) ...[
              gap(18),
              label('This battle'),
              gap(8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  pill("${p['score']} pts"),
                  pill("${p['correct']} correct"),
                  pill("Best ×${p['best']}"),
                ],
              ),
            ],
            if (room['state'] == 'playing' && page == 'Room') ...[
              gap(12),
              sub('The round timer keeps running.'),
            ],
            gap(18),
            action('Close profile', Icons.close, () => Navigator.pop(c)),
          ],
        ),
      ),
    );
  }
}
