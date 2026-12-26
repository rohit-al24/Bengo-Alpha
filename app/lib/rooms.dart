part of 'main.dart';

extension Rooms on Hub {
  void newRoom(String type) => run(() async {
    if (needsPack(roomFeature(type))) return;
    social = await api('social');
    invites = {};
    rtype = type;
    typed = "";
    parts = [];

    go('Create');
  });
  void friendship(Obj f, String action) => run(() async {
    social = await api('friends', {
      'username': f['username'],
      'action': action,
    });
    data['incoming'] = social['incoming'];
    if (action == 'request') {
      directory.clear();
      toast('Request sent');
    }
  });
  int get pendingCount => (page == 'Friends' || page == 'Inbox')
      ? social['incoming'] ?? data['incoming'] ?? 0
      : data['incoming'] ?? 0;
  void openInbox() => run(() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (page == 'Inbox') return;
    final fresh = await api('social');
    await loadAlerts();
    inboxBack = page;
    social = fresh;
    data['incoming'] = fresh['incoming'];
    go('Inbox');
  });
  Widget requestIcon() => IconButton(
    tooltip: 'Notifications',
    onPressed: busy ? null : openInbox,
    icon: Badge.count(
      count: data['unread'] ?? 0,
      isLabelVisible: (data['unread'] ?? 0) > 0,
      child: const Icon(Icons.notifications_none_rounded, color: jade),
    ),
  );
  Future<void> addFriend() async {
    String handle = directory.text.trim().replaceFirst(RegExp('^@'), '');
    final value = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          0,
          22,
          24 + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title('Add friend'),
            gap(6),
            SelectableText("Your username  @${me['username']}"),
            gap(),
            TextFormField(
              initialValue: handle,
              autofocus: true,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Username',
                prefixText: '@',
              ),
              onChanged: (s) => handle = s,
            ),
            gap(),
            FilledButton.icon(
              onPressed: () => Navigator.pop(
                ctx,
                handle.trim().replaceFirst(RegExp('^@'), ''),
              ),
              icon: const Icon(Icons.send_rounded),
              label: const Text('Send request'),
            ),
          ],
        ),
      ),
    );
    if (value != null && mounted) {
      if (value.isEmpty) {
        toast('Enter a username.');
        return;
      }
      friendship({'username': value}, 'request');
    }
  }

  List<Widget> friendsPage() {
    final q = directory.text.trim().toLowerCase().replaceFirst(
      RegExp('^@'),
      '',
    );
    final ranked = friends.where((f) => f['state'] == 'accepted').toList();
    final filtered = ranked.indexed.where(
      (pair) =>
          "${pair.$2['name']} ${pair.$2['username']}".toLowerCase().contains(q),
    );
    return [
      Row(
        children: [
          Expanded(child: title('Friends')),
          IconButton(
            onPressed: () => loadExtra('circles', 'Circles'),
            icon: const Icon(Icons.groups_rounded),
            tooltip: 'Study circles',
          ),
          TextButton.icon(
            onPressed: results,
            icon: const Icon(Icons.insights_rounded, size: 19),
            label: const Text('Results'),
          ),
        ],
      ),
      gap(6),
      ...relayHeader(),
      gap(16),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: directory,
              onChanged: (_) => update(() {}),
              decoration: InputDecoration(
                hintText: 'Search friends',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => update(directory.clear),
                      ),
              ),
            ),
          ),
          gap(8),
          IconButton.filled(
            tooltip: 'Add friend',
            onPressed: addFriend,
            icon: const Icon(Icons.person_add_alt_1_rounded),
          ),
        ],
      ),
      gap(14),
      Row(
        children: [
          Expanded(child: label('XP rank')),
          TextButton.icon(
            onPressed: openInbox,
            icon: Badge.count(
              count: pendingCount,
              isLabelVisible: pendingCount > 0,
              child: const Icon(Icons.inbox_rounded, size: 20),
            ),
            label: const Text('Requests'),
          ),
        ],
      ),
      if (filtered.isEmpty)
        panel([
          Center(
            child: Icon(Icons.people_alt_rounded, size: 42, color: violet),
          ),
          gap(6),
          Center(
            child: sub(
              q.isEmpty
                  ? 'Add a friend to start exchanging words.'
                  : 'No matching friends',
            ),
          ),
          Center(
            child: TextButton(
              onPressed: addFriend,
              child: const Text('Add friend'),
            ),
          ),
        ]),
      for (final (i, f) in filtered) ...[rankRow(f, i + 1), gap(10)],
    ];
  }

  Widget rankRow(Obj f, int rank) {
    final r = f['relay'],
        done = r['you'] && r['them'],
        turn = !r['you'] && r['stories'].isNotEmpty;
    return panel([
      Row(
        children: [
          SizedBox(
            width: 26,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: txt(
                '#$rank',
                14,
                rank <= 3 ? jade : muted,
                FontWeight.w900,
              ),
            ),
          ),
          gap(5),
          playerFace(f, 43),
          gap(10),
          Expanded(
            child: InkWell(
              onTap: () => openChat(f),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    f['name'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: ink,
                      fontSize: 16,
                    ),
                  ),
                  gap(3),
                  Text(
                    "${f['xp']} XP",
                    style: const TextStyle(
                      color: jade,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
          gap(4),
          Semantics(
            button: true,
            label: "Kizuna with ${f['name']}",
            child: InkWell(
              onTap: () => sparkSheet(f),
              borderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 380),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  color: done
                      ? mint
                      : turn
                      ? butter
                      : lilac,
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          done
                              ? Icons.verified_rounded
                              : Icons.auto_awesome_rounded,
                          size: 17,
                          color: turn ? const Color(0xffa74600) : jade,
                        ),
                        gap(4),
                        txt(r['days'], 15, ink, FontWeight.w900),
                      ],
                    ),
                    txt(
                      done
                          ? 'Paired'
                          : turn
                          ? 'Your turn'
                          : 'Kizuna',
                      11,
                      ink,
                      FontWeight.w700,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ], pad: 12);
  }

  void openChat(Obj f) => run(() async {
    partner = f;
    chat.clear();
    messages = List<Obj>.from(
      (await api('chat', {'uid': f['id']}))['messages'],
    );
    go('Chat');
  });
  Future<void> sparkSheet(Obj f) async {
    final answer = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                framed(f, 50),
                gap(12),
                Expanded(child: txt(f['name'], 20, ink, FontWeight.w900)),
                IconButton(
                  tooltip: 'Chat',
                  onPressed: () => Navigator.pop(ctx, 'chat'),
                  icon: const Icon(Icons.chat_rounded),
                ),
              ],
            ),
            ...pairPanel(f, close: () => Navigator.pop(ctx)),
            const Divider(),
            sub(
              'Answer each other daily to grow Kizuna. Resets at midnight IST.',
            ),
            gap(8),
            if (social['stories'] != null)
              DayClock(until: social['stories']['reset'], offset: serverOffset),
            Wrap(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, 'remove'),
                  child: const Text('Remove friend'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, 'block'),
                  child: const Text('Block'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (answer == null || !mounted) return;
    if (answer == 'chat') {
      openChat(f);
      return;
    }
    if (await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(
                  "${answer == 'block' ? 'Block' : 'Remove'} ${f['name']}?",
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Confirm'),
                  ),
                ],
              ),
            ) ==
            true &&
        mounted) {
      friendship(f, answer);
    }
  }

  List<Widget> inbox() {
    final pending = friends.where((f) => f['state'] == 'pending').toList()
      ..sort(
        (a, b) => (a['sender'] == me['id'] ? 1 : 0).compareTo(
          b['sender'] == me['id'] ? 1 : 0,
        ),
      );
    return [
      title('Notifications'),
      if (kIsWeb && notifications['enabled'] != true)
        TextButton.icon(
          onPressed: enablePush,
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Allow browser notifications'),
        ),
      gap(8),
      label('Friend requests'),
      gap(),
      if (pending.isEmpty) sub('No pending requests.'),
      for (final f in pending) ...[
        panel([
          Row(
            children: [
              playerFace(f),
              gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [txt(f['name'], 16), sub("@${f['username']}")],
                ),
              ),
              if (f['sender'] == me['id']) pill('Sent'),
            ],
          ),
          Wrap(
            children: [
              if (f['sender'] != me['id'])
                TextButton(
                  onPressed: () => friendship(f, 'accept'),
                  child: const Text('Accept'),
                ),
              TextButton(
                onPressed: () => friendship(f, 'remove'),
                child: Text(
                  f['sender'] == me['id'] ? 'Cancel request' : 'Dismiss',
                ),
              ),
              TextButton(
                onPressed: () => friendship(f, 'block'),
                child: const Text('Block'),
              ),
            ],
          ),
        ]),
        gap(10),
      ],
      gap(12),

      ...recentAlerts(),
      label('Invitations & rooms'),
      gap(),
      if ((social['rooms'] ?? []).isEmpty)
        sub('Your friends’ invitations will appear here.'),
      for (final r in social['rooms'] ?? []) ...[
        tile(
          r['scene'],
          r['joined'] == 0 ? 'Tap to join' : r['state'],
          r['type'] == 'story' ? Icons.theaters : Icons.gpp_good,
          () => run(() async {
            typed = '';
            parts = [];
            if (needsPack(roomFeature(r['type']))) return;
            room = r['joined'] == 0
                ? await api('join', {'id': r['id']})
                : await api("rooms/${r['id']}");
            if (room['type'] == 'royale' && room['state'] == 'done') {
              await refresh();
            }
            go('Room');
          }),
        ),
        if (r['joined'] == 0)
          TextButton(
            onPressed: () =>
                run(() async => social = await api('leave', {'id': r['id']})),
            child: const Text('Decline invitation'),
          ),
      ],
      gap(12),
    ];
  }

  List<Widget> chatPage() => [
    title(partner['name']),
    gap(),
    Row(
      children: [
        Expanded(child: input(chat, 'Write a message')),
        gap(),
        IconButton.filled(
          icon: const Icon(Icons.send_rounded),
          onPressed: () => run(() async {
            if (chat.text.trim().isEmpty) return;
            messages = List<Obj>.from(
              (await api('chat', {
                'uid': partner['id'],
                'body': chat.text.trim(),
              }))['messages'],
            );
            chat.clear();
          }),
        ),
      ],
    ),
    gap(),
    label('Latest first'),
    gap(),
    for (final m in messages.reversed) ...[
      panel(
        [
          label(m['sender'] == me['id'] ? 'You' : partner['name']),
          gap(6),
          txt(m['body']),
        ],
        color: m['sender'] == me['id'] ? mint : Colors.white,
        pad: 14,
      ),
      gap(),
    ],
  ];
  List<Widget> createRoom() {
    final isStory = rtype == 'story',
        battle = rtype == 'royale',
        max = battle || rtype == "raid"
            ? 7
            : isStory
            ? 3
            : 1;
    final cap = ([
      me['level'] as String,
      for (final f in friends.where((p) => invites.contains(p['id'])))
        f['level'] as String,
    ]..sort()).last;
    return [
      if (battle)
        arenaBanner('Invite 1–7 friends')
      else
        title(mini[rtype] ?? (isStory ? 'Cast your story' : 'Vocabulary duel')),
      gap(),
      if (isStory) ...[
        sub(
          'Invite 1–3 friends. Each person plays a different character. Only short mic attempts go to the AI for transcription. Friends see text only.',
        ),
        gap(),
        panel([
          Row(
            children: [
              face(0),
              gap(8),
              Expanded(child: txt('Surprise story', 19, jade)),
            ],
          ),
          gap(6),
          sub(
            'Once everyone joins, Yuki invents a scene for your group’s levels. Recent story titles and study topics help shape the next adventure.',
          ),
        ], color: mint),
        gap(),
        if (!data['ai'])
          txt(
            'A Studio admin must connect AI before the story can start.',
            14,
            red,
          ),
      ] else if (battle) ...[
        label('Shared range • N5 to $cap'),
        gap(6),
        sub(
          'Select one or more levels in the lobby. Everyone must have reached each level.',
        ),
        rules(),
      ] else if (mini.containsKey(rtype))
        sub(
          rtype == 'raid'
              ? 'Invite 1–7 friends. Pool your points to defeat the dragon.'
              : 'Invite one friend to play the same deck.',
        )
      else
        sub(
          'Choose one friend. Five shared questions at the easier level. Both players lock an answer before the reveal.',
        ),
      gap(20),
      label(
        '${battle ? 'Players' : 'Cast'} • ${invites.length + 1} including you',
      ),
      gap(),
      for (final f in friends.where((x) => x['state'] == 'accepted'))
        CheckboxListTile(
          value: invites.contains(f['id']),
          title: txt(f['name']),
          subtitle: sub(f['level']),
          onChanged: invites.length >= max && !invites.contains(f['id'])
              ? null
              : (v) => update(() {
                  if (v!) {
                    if (invites.length < max) invites.add(f['id']);
                  } else {
                    invites.remove(f['id']);
                  }
                }),
        ),
      if (!friends.any((x) => x['state'] == 'accepted'))
        tile(
          'Add a friend',
          'Invite by username first',
          Icons.person_add,
          () => tab('Friends'),
        ),
      gap(),
      action(
        'Send invitations',
        Icons.send_rounded,
        invites.isEmpty
            ? null
            : () => run(() async {
                room = await api('rooms', {
                  'type': rtype,

                  'friends': invites.toList(),
                });
                if (room['type'] == 'royale' && room['state'] == 'done') {
                  await refresh();
                }
                go('Room');
              }),
      ),
    ];
  }

  List<Widget> roomPage() {
    if (mini.containsKey(room['type']) &&
        ['playing', 'done'].contains(room['state'])) {
      return arcade();
    }
    if (room['type'] == 'royale') return battlePage();
    final r = room,
        s = r['state'],
        story = r['type'] == 'story',
        people = r['people'] as List,
        roles = r['roles'],
        current = r['current'];
    final joined = people.every((p) => p['joined'] == 1);
    final results = (r['history'] ?? []) as List;
    return [
      label(
        mini.containsKey(r['type'])
            ? 'Play together'
            : story
            ? 'Story theatre • AI scene'
            : 'Live duel',
      ),
      gap(5),
      title(r['title'] ?? r['scene']),
      gap(),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final p in people)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                playerFace(p, 36),
                pill(
                  "${p['name']} · ${p['joined'] == 0
                      ? 'Invited'
                      : roles != null
                      ? roles[p['seat']]
                      : p['score'] ?? 'Ready'}",
                  color: p['seat'] == r['speaker'] ? butter : mint,
                ),
              ],
            ),
        ],
      ),
      gap(20),
      if (s == 'closed') sub('This room has closed.'),
      if (s == 'waiting') ...[
        const Scene(height: 148),
        gap(),
        if (!joined)
          sub('Waiting for your cast. Invitations appear in Requests.'),
        if (r['owner'] == me['id'])
          action(
            story ? 'Generate story' : 'Start match',
            Icons.play_arrow,
            joined
                ? () => run(() async {
                    note = story ? 'Yuki is writing your scene…' : '';
                    try {
                      room = await api('start', {'id': r['id']});
                    } finally {
                      note = '';
                    }
                  })
                : null,
          )
        else
          sub('The host starts when everyone joins.'),
      ],
      if (s == 'generating') sub('Yuki is writing a scene for your group…'),
      if (s == 'playing') ...[
        meter(r['turn'] / r['total']),
        gap(18),
        if (story) ...[
          if (current != null)
            panel([
              label('Your line • ${roles[r['seat']]}'),
              gap(),
              txt(current['jp'], 25),
              gap(4),
              txt(current['kana'], 17, jade),
              gap(),
              action(
                'Listen first',
                Icons.volume_up_rounded,
                () => say(current['kana']),
                color: mint,
              ),
              gap(),
              Mic(
                key: ValueKey(r['turn']),
                send: (audio) => run(() async {
                  final out = await api('read', {
                    'id': r['id'],
                    'turn': r['turn'],
                    'audio': audio,
                  });
                  room = out['room'];
                  if (room['state'] == 'done') await refresh();
                  note = out['ok']
                      ? 'Line unlocked!'
                      : "Heard: ${out['heard'] == '' ? 'unclear' : out['heard']}. Listen and try again.";
                }),
              ),
              gap(8),
              sub(
                'Read the whole line. Your clip goes to AI for a wording check, never to friends.',
              ),
            ])
          else
            panel([
              label('On stage'),
              gap(),
              txt("${people[r['speaker']]['name']} is reading…", 19),
              gap(),
              sub(
                'The line and word meanings appear when the reading matches.',
              ),
            ], color: mint),
        ] else if (r['locked'] == true)
          panel([txt('Answer locked'), sub('Waiting for your opponent…')])
        else ...[
          panel([txt(r['question']['jp'], 31), sub(r['question']['kana'])]),
          gap(),
          for (final (i, opt)
              in (r['question']['options'] as List).indexed) ...[
            choice(
              i,
              meaning(opt),
              () => run(() async {
                room = await api('move', {
                  'id': r['id'],
                  'turn': r['turn'],
                  'choice': opt['id'],
                });
                if (room['state'] == 'done') await refresh();
              }),
            ),
            gap(8),
          ],
        ],
      ],
      if (s == 'done') ...[
        panel([
          title(
            story
                ? 'Curtain call!'
                : people[0]['score'] == people[1]['score']
                ? 'It’s a draw!'
                : "${people[people[0]['score'] > people[1]['score'] ? 0 : 1]['name']} wins!",
          ),
          gap(5),
          sub('Session complete • +15 XP'),
        ], color: butter),
        gap(),
      ],
      if (results.isNotEmpty) ...[
        gap(),
        label(story ? 'Revealed lines • newest first' : 'Round results'),
        gap(),
      ],
      for (final x in results.reversed) ...[
        if (story)
          panel([
            label("${roles[x['speaker']]} · ${people[x['speaker']]['name']}"),
            gap(7),
            Row(
              children: [
                Expanded(child: txt(x['jp'], 19)),
                IconButton(
                  onPressed: () => say(x['kana']),
                  icon: const Icon(Icons.volume_up),
                ),
              ],
            ),
            sub(x['kana']),
            gap(),
            txt(meaning(x)),
            const Divider(),
            for (final w in x['words'])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [txt(w['jp'], 16, jade), sub(w['kana'])],
                      ),
                    ),
                    gap(6),
                    Expanded(flex: 3, child: txt(meaning(w), 14)),
                  ],
                ),
              ),
          ])
        else
          panel([
            txt(x['jp'], 19),
            sub(x['kana']),
            txt(meaning(x)),
            gap(5),
            pill(
              x['correct'] ? 'Correct +100' : 'Recall tomorrow',
              color: x['correct'] ? mint : butter,
            ),
          ]),
        gap(),
      ],
      if (!['closed', 'done'].contains(s))
        TextButton(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Close for everyone?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Close room'),
                  ),
                ],
              ),
            );
            if (ok == true) {
              run(() async {
                social = await api('leave', {'id': r['id']});
                go('Friends');
              });
            }
          },
          child: const Text('Close room for everyone'),
        ),
    ];
  }
}

class Mic extends StatefulWidget {
  const Mic({super.key, required this.send, this.onRecording});
  final ValueChanged<bool>? onRecording;
  final ValueChanged<String> send;
  @override
  State<Mic> createState() => _MicState();
}

class _MicState extends State<Mic> with WidgetsBindingObserver {
  final recorder = AudioRecorder();
  Timer? limit;
  bool listening = false, changing = false;
  Future<Uint8List>? bytes;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused && listening) {
      cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    limit?.cancel();
    recorder.dispose();
    super.dispose();
  }

  Future<void> cancel() async {
    limit?.cancel();
    await recorder.cancel();
    if (mounted) {
      setState(() => listening = false);
      widget.onRecording?.call(false);
    }
  }

  Future<void> toggle() async {
    if (changing) return;
    changing = true;
    try {
      if (listening) {
        limit?.cancel();
        await recorder.stop();
        final data = await bytes!.timeout(const Duration(seconds: 3));
        if (data.length < 3200) throw 'Speak for a little longer.';
        if (mounted) widget.send(base64Encode(wave(data)));
      } else {
        if (!await recorder.hasPermission()) {
          throw 'Microphone permission is required.';
        }
        final stream = await recorder.startStream(
          const RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: 16000,
            numChannels: 1,
          ),
        );
        final builder = BytesBuilder(copy: false);
        bytes = stream
            .fold<BytesBuilder>(builder, (acc, chunk) => acc..add(chunk))
            .then((b) => b.takeBytes());
        limit = Timer(const Duration(seconds: 16), toggle);
      }
      if (mounted) {
        setState(() => listening = !listening);
        widget.onRecording?.call(listening);
      }
    } catch (e) {
      if (mounted) {
        setState(() => listening = false);
        widget.onRecording?.call(false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      changing = false;
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      action(
        listening
            ? 'Stop & check'
            : widget.onRecording == null
            ? 'Read aloud'
            : 'Speak Japanese',
        listening ? Icons.stop_circle : Icons.mic_rounded,
        toggle,
        color: listening ? red : jade,
      ),
      if (listening) ...[
        const LinearProgressIndicator(),
        TextButton(onPressed: cancel, child: const Text('Discard recording')),
      ],
    ],
  );
}

Uint8List wave(Uint8List raw) {
  final header = ByteData(44);
  for (final e in {0: 'RIFF', 8: 'WAVEfmt ', 36: 'data'}.entries) {
    header.buffer.asUint8List().setAll(e.key, e.value.codeUnits);
  }
  for (final e in {
    4: 36 + raw.length,
    16: 16,
    24: 16000,
    28: 32000,
    40: raw.length,
  }.entries) {
    header.setUint32(e.key, e.value, Endian.little);
  }
  for (final e in {20: 1, 22: 1, 32: 2, 34: 16}.entries) {
    header.setUint16(e.key, e.value, Endian.little);
  }
  return (BytesBuilder()
        ..add(header.buffer.asUint8List())
        ..add(raw))
      .takeBytes();
}
