part of 'main.dart';

extension NotificationCenter on Hub {
  Future<void> loadAlerts() async {
    final feed = await api('notifications');
    final items = feed['items'] as List;
    final latest = items.isEmpty ? 0 : items.first['id'] as int;
    var unread = feed['unread'];
    if (unread > 0) {
      unread = (await api('notifications/read', {'through': latest}))['unread'];
    }
    if (!mounted || data.isEmpty) return;
    update(() {
      notifications = feed;
      data['unread'] = unread;
      lastBanner = latest;
    });
  }

  Future<void> receiveNotifications(Obj info) async {
    final latest = info['latest'];
    final isNew =
        latest != null &&
        latest['id'] > lastBanner &&
        latest['id'] > (data['lastAlert'] ?? 0) &&
        info['unread'] > 0;
    if (data['incoming'] != info['count'] || data['unread'] != info['unread']) {
      update(() {
        data['incoming'] = info['count'];
        data['unread'] = info['unread'];
      });
    }
    if (page == 'Inbox' && info['unread'] > 0) {
      await loadAlerts();
      return;
    }
    if (!isNew) return;
    lastBanner = latest['id'];
    if (!['Today', 'Friends', 'Path', 'Play', 'Profile'].contains(page)) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(latest['body']),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'View',
            textColor: butter,
            onPressed: () {
              if (mounted &&
                  data.isNotEmpty &&
                  !busy &&
                  [
                    'Today',
                    'Friends',
                    'Path',
                    'Play',
                    'Profile',
                  ].contains(page)) {
                openInbox();
              }
            },
          ),
        ),
      );
  }

  void enablePush() => run(() async {
    try {
      final result =
          jsonDecode(
                await subscribeAlerts(
                  notifications['publicKey'],
                ).timeout(const Duration(seconds: 45)),
              )
              as Obj;
      if (result['error'] != null) {
        toast(result['error']);
        return;
      }
      notifications = await api('notifications/device', result);
      toast('Browser notifications enabled');
    } catch (_) {
      toast(
        'Could not connect to browser push. Check site permissions or try again. In-app alerts still work.',
      );
    }
  });
  List<Widget> recentAlerts() {
    final items = List<Obj>.from(notifications['items'] ?? []);
    if (items.isEmpty) return [];
    return [
      label('Recent activity'),
      gap(),
      for (final item in items.take(8))
        tile(
          item['title'],
          item['body'],
          switch (item['kind']) {
            'friends' => Icons.people_alt_rounded,
            'games' => Icons.sports_esports_rounded,
            'streak' => Icons.local_fire_department_rounded,
            _ => Icons.auto_awesome_rounded,
          },
          () {
            if (item['room'] != null) {
              run(() async {
                final latest = await api('social');
                final r = List<Obj>.from(
                  latest['rooms'],
                ).where((r) => r['id'] == item['room']).firstOrNull;
                if (r == null) {
                  toast('This invitation has ended.');
                  return;
                }
                if (needsPack(roomFeature(r['type']))) return;
                room = r['joined'] == 0
                    ? await api('join', {'id': r['id']})
                    : await api("rooms/${r['id']}");
                go('Room');
              });
            } else if (item['kind'] == 'friends') {
              tab('Friends');
            } else {
              tab('Today');
            }
          },
          color: item['kind'] == 'streak' ? butter : mint,
        ),
      gap(),
    ];
  }
}
