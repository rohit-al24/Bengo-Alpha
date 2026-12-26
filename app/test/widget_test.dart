import 'dart:typed_data';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:bengo/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

Future<bool> reachable() async => true;

class PackTestHub extends Hub {
  final Obj current = {
    'id': 1,
    'enabled': true,
    'accepting': true,
    'name': 'Starter',
  };
  @override
  void update(VoidCallback fn) => fn();
  @override
  Future<Obj> api(String path, [Obj? body]) async {
    switch (path) {
      case 'membership':
        return {
          'current': current,
          'plans': [
            {
              'id': 1,
              'name': 'Starter',
              'price': 0,
              'discounts': [0, 0, 0, 0],
              'features': {},
              'active': true,
            },
            {
              'id': 2,
              'name': 'Explorer',
              'price': 14900,
              'discounts': [0, 10, 15, 25],
              'features': {'scenes': true},
              'active': true,
            },
            {
              'id': 3,
              'name': 'Fluent',
              'price': 29900,
              'discounts': [0, 10, 15, 25],
              'features': {'yuki': true},
              'active': true,
            },
          ],
          'referral': 'REF-EXAMPLE',
          'referrals': 0,
          'orders': [],
        };
      case 'membership/razorpay/status':
        current.addAll({
          'id': 2,
          'name': 'Explorer',
          'expires': DateTime(2099, 3, 12).millisecondsSinceEpoch,
        });
        return {'status': 'simulated'};
      case 'membership/quote':
        return {
          'sandbox': current['sandbox'] == true,
          ...body!,
          'name': 'Explorer',
          'base': 44700,
          'termDiscount': 4470,
          'savings': 0,
          'amount': 40230,
        };
      case 'membership/order':
        return {
          ...body!,
          'name': 'Explorer',
          'id': 'BG123',
          'payee': 'Test Store',
          'vpa': 'demo@bank',
          'expires': DateTime.now().millisecondsSinceEpoch + 1800000,
          'status': 'open',
        };
      default:
        throw StateError(path);
    }
  }
}

void main() {
  test('Full free access bypasses paywalls and redirects pack navigation', () {
    final hub = PackTestHub();
    hub.data['membership'] = {'fullFree': true, 'expires': 1};
    for (final key in packFeatures.keys) {
      expect(hub.needsPack(key), isFalse);
    }
    for (final page in ['Choose pack', 'Membership']) {
      hub.go(page);
      expect(hub.page, 'Today');
    }
    hub.data['membership'] = hub.current;
    hub.go('Membership');
    expect(hub.page, 'Membership');
  });

  testWidgets(
    'Razorpay sandbox verifies without manual UTR and shows unlocked access',
    (tester) async {
      final host = PackTestHub();
      host.current['sandbox'] = true;
      host.data = {'membership': host.current};
      await tester.pumpWidget(MaterialApp(home: Membership(host)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (final label in [
        'Buy now',
        'Create test order',
        'Check test payment',
      ]) {
        final target = find.text(label).first;
        await tester.ensureVisible(target);
        await tester.pump();
        await tester.tap(target);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Submit for verification'), findsNothing);
      }
      expect(find.textContaining('Test payment verified'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Desktop member can review renewal dates and see unavailable methods',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final host = PackTestHub();
      host.current.addAll({
        'id': 2,
        'name': 'Explorer',
        'expires': DateTime(2099, 3, 12).millisecondsSinceEpoch,
        'accepting': false,
      });
      host.data = {'membership': host.current};
      await tester.pumpWidget(MaterialApp(home: Membership(host)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Valid until 2099-03-12'), findsOneWidget);
      expect(
        tester.getCenter(find.text('Starter')).dy,
        tester.getCenter(find.text('Fluent')).dy,
      );
      await tester.ensureVisible(find.text('Renew'));
      await tester.tap(find.text('Renew'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('UPI app'), findsOneWidget);
      expect(find.text('Scan QR'), findsOneWidget);
      expect(find.text('Check availability'), findsOneWidget);
      expect(find.text('Continue to UPI'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Narrow membership screen shows term price and requires bank review',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final host = PackTestHub();
      host.data = {'membership': host.current};
      await tester.pumpWidget(
        MaterialApp(home: Membership(host, newAccount: true)),
      );
      await tester.pump();
      expect(find.text('Continue free'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.scrollUntilVisible(
        find.text('Explorer'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('₹402.30  ·  3 mo'), findsOneWidget);
      await tester.ensureVisible(find.text('Buy now').first);
      await tester.pump();
      await tester.tap(find.text('Buy now').first);
      await tester.pump();
      await tester.pump();
      expect(find.text('Total due'), findsOneWidget);
      await tester.ensureVisible(find.text('Continue to UPI'));
      await tester.pump();
      await tester.tap(find.text('Continue to UPI'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Submit for verification'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets("Yuki places kana over each kanji group", (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: YukiReading({
            'jp': '今日は何をしますか。',
            'kana': 'きょうはなにをしますか。',
            'ruby': {'今日': 'きょう', '何': 'なに'},
          }, {}),
        ),
      ),
    );
    for (final pair in [('今日', 'きょう'), ('何', 'なに')]) {
      final word = tester.getCenter(find.text(pair.$1));
      final kana = tester.getCenter(find.text(pair.$2));
      expect(kana.dy, lessThan(word.dy));
      expect(kana.dx, closeTo(word.dx, 1));
    }
  });

  testWidgets(
    'Splash reveals the app automatically using one animation clock',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Launch(child: Text('Ready'))),
      );
      for (final ms in [120, 300, 400, 350]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(find.byType(Greeting), findsOneWidget);
        expect(find.byType(Motion), findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(Greeting), findsNothing);
      expect(find.text('Ready'), findsOneWidget);
    },
  );
  test('Proxy failures do not expose raw pages or decoder exceptions', () {
    for (final body in ['code 502', '<html>Bad gateway</html>', '']) {
      expect(
        () => decodeApiResponse(502, body.codeUnits),
        throwsA(contains('502')),
      );
    }
    expect(
      () => decodeApiResponse(502, '{"error":"Model unavailable"}'.codeUnits),
      throwsA('Model unavailable'),
    );
    expect(
      () => decodeApiResponse(200, '[]'.codeUnits),
      throwsA(isA<String>()),
    );
    expect(decodeApiResponse(200, '{"ok":true}'.codeUnits)['ok'], true);
  });
  test(
    'Hands-free speech waits through pauses, rejects short noise and re-arms',
    () {
      final clips = <Uint8List>[];
      int starts = 0;
      final gate = VoiceTurns(VoiceEnergy(), () => starts++, clips.add);
      void feed(int frames, int level, {bool playback = false}) {
        final data = Int16List(320 * frames);
        for (int i = 0; i < data.length; i++) {
          data[i] = (level * math.sin(i * .18)).round();
        }
        final bytes = data.buffer.asUint8List();
        gate.add(Uint8List.sublistView(bytes, 0, 21), playback: playback);
        gate.add(Uint8List.sublistView(bytes, 21), playback: playback);
      }

      feed(120, 80);
      feed(3, 6000);
      feed(50, 0);
      expect(starts, 0);
      feed(20, 1800);
      feed(36, 0);
      feed(20, 1800);
      expect(clips, isEmpty);
      feed(43, 0);
      expect(clips, hasLength(1));
      feed(40, 900, playback: true);
      expect(starts, 1);
      feed(12, 4500, playback: true);
      expect(starts, 2);
      feed(44, 0);
      expect(clips, hasLength(2));
      feed(1010, 4200);
      expect(clips.last.length, 640000);
    },
  );

  testWidgets(
    "Scratch reveal, profile stamps and certificate on a small phone",
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const BenGo(probe: reachable));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      final h = tester.state<Hub>(find.byType(Home));
      final seal = <String, dynamic>{
        'key': 'N5-1',
        'number': 1,
        'level': 'N5',
        'passed': ['word', 'kanji', 'grammar'],
        'earned': true,
      };
      h.data = {
        'user': {
          'name': 'Rin',
          'id': 1,
          'level': 'N5',
          'target': 'N4',
          'avatar': 0,
          'xp': 23,
        },
        'streak': 1,
        'incoming': 0,
        'stamps': [seal],
        'certificates': [
          <String, dynamic>{
            'title': 'Tokyo foundations',
            'id': 1,
            'count': 3,
            'progress': 3,
            'issued': false,
            'available': true,
            'field': 'name',
          },
        ],
      };
      h.go('Stamps');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(LessonSeal), findsOneWidget);
      h.showSeal(seal, reveal: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Reveal stamp'), findsOneWidget);
      await tester.tap(find.text('Reveal stamp'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('STAMP COLLECTED'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      h.go('Certificates');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Claim certificate'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Open PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets("Memory cards flip and Castle shows readings on a small phone", (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const BenGo(probe: reachable));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    final h = tester.state<Hub>(find.byType(Home));
    h.data = {
      'user': {
        'name': 'Student',
        'id': 1,
        'level': 'N5',
        'target': 'N4',
        'avatar': 0,
        'xp': 23,
      },
      'streak': 1,
      'incoming': 0,
    };
    h.extra = {
      'rows': [
        <String, dynamic>{
          'id': 2,
          'level': 'N5',
          'jp': '水',
          'kana': 'みず',
          'en': 'water',
          'stage': 4,
        },
      ],
    };
    h.go('Collection');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Master'), findsOneWidget);
    await tester.tap(find.byType(VaultCard));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Show meaning'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('water'), findsOneWidget);
    expect(find.text('Again'), findsOneWidget);
    h.room = {
      'type': 'castle',
      'state': 'playing',
      'turn': 0,
      'total': 6,
      'people': [
        <String, dynamic>{'uid': 1, 'score': 0, 'name': 'Student'},
      ],
      'history': [],
      'combo': 0,
      'question': {
        'source': 'castle',
        'text': '木 ＋ 木',
        'kana': 'き ＋ き',
        'choices': ['林', '村'],
        'ruby': {'林': 'はやし', '村': 'むら'},
      },
    };
    h.go('Room');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('き ＋ き'), findsOneWidget);
    expect(find.text('はやし'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets("Daily, passport, arcade and scenes fit a narrow phone", (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(320, 650));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const BenGo(probe: reachable));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    final h = tester.state<Hub>(find.byType(Home));
    h.data = {
      'user': {
        'name': 'Student',
        'id': 1,
        'level': 'N5',
        'target': 'N4',
        'avatar': 0,
        'xp': 23,
      },
      'streak': 1,
      'incoming': 0,
      'voyage': {
        'coins': 9,
        'weak': 4,
        'skills': [],
        'goals': [],
        'routes': [],
      },
      'path': [],
    };
    h.data['voyage']['perfectXP'] = {'train': 17, 'scene': 23};
    h.data['voyage']['topics'] = [
      <String, dynamic>{'name': 'At the station', 'total': 3},
    ];
    for (final entry in [
      ('Today', 0),
      ('Passport', 0),
      ('Play', 1),
      ('Play', 2),
      ('Missions', 0),
    ]) {
      h.playTab = entry.$2;
      h.go(entry.$1);
      if (entry.$1 == 'Today') h.firstGuide('Today');
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      if (entry.$1 == 'Today' || entry.$2 == 1) {
        expect(
          find.text(entry.$2 == 1 ? 'Welcome to Arcade' : 'Welcome to BenGo'),
          findsOneWidget,
        );
        await tester.tap(find.text('Got it'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        if (entry.$2 == 1) {
          expect(find.text('Perfect · +17 XP'), findsOneWidget);
        }
        await h.firstGuide(entry.$1);
        expect(find.text('Got it'), findsNothing);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      if (entry.$2 == 2) {
        expect(find.text('Perfect · +23 XP'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets(
    "Path guides preview city stamps and reopen on changed editions",
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(320, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const BenGo(probe: reachable));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      final h = tester.state<Hub>(find.byType(Home));
      final c = <String, dynamic>{
        'title': 'Tokyo foundations',
        'id': 1,
        'edition': 1,
        'available': false,
        'count': 3,
        'progress': 1,
        'requirements': [
          for (final i in [1, 2, 4])
            {'kind': 'word', 'level': 'N5', 'number': i},
        ],
      };
      final seal = <String, dynamic>{
        'title': 'Introductions',
        'level': 'N5',
        'number': 1,
        'earned': false,
        'passed': [],
      };
      h.data = {
        'user': {
          'name': 'Rin',
          'id': 1,
          'level': 'N5',
          'target': 'N4',
          'avatar': 0,
          'xp': 0,
        },
        'streak': 0,
        'incoming': 0,
        'path': [],
        'certificates': [c],
        'stamps': [seal],
      };
      h.go('Path');
      Future<void> animate() async {
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 550));
        await tester.pump();
      }

      await animate();
      h.showSeal(seal);
      await animate();
      expect(find.text('Tokyo stamp for Introductions'), findsOneWidget);
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      await tester.tap(find.text('Done'));
      await animate();
      h.pathGuide(() => true);
      await animate();
      expect(find.text('Collect city stamps'), findsOneWidget);
      await tester.tap(find.text('See certificates'));
      await animate();
      await animate();
      expect(find.text('N5 Vocab · 1–2, 4'), findsOneWidget);
      await tester.tap(find.text('Explore path'));
      await animate();
      await h.pathGuide(() => true);
      expect(find.text('Available certificates'), findsNothing);
      c.addAll({
        'edition': 2,
        'issued': true,
        'available': true,
        'updated': true,
      });
      h.pathGuide(() => true);
      await animate();
      expect(find.text('Claim new design'), findsOneWidget);
      await tester.tap(find.text('Explore path'));
      await animate();
      h.update(() {
        h.data['stamps'] = [
          seal,
          {...seal, 'earned': true, 'level': 'N4'},
          {...seal, 'level': 'N3'},
        ];
        h.data['certificates'] = [
          c,
          for (int i = 2; i <= 9; i++)
            <String, dynamic>{
              ...c,
              'id': i,
              'title': 'Tokyo $i',
              'issued': false,
              'updated': false,
              'available': i == 2,
            },
          {
            ...c,
            'requirements': [
              {'level': 'N5'},
              {'level': 'N3'},
            ],
          },
          {...c, 'active': false},
        ];
      });
      await animate();
      expect(find.text('1/2'), findsOneWidget);
      expect(find.text('1/9'), findsOneWidget);
      await tester.tap(find.text('Grammar'));
      await animate();
      await tester.tap(find.text('Stamps'));
      await animate();
      expect(find.text('City stamps'), findsOneWidget);
      await tester.tap(find.text('Collected 1'));
      await animate();
      expect(find.byType(LessonSeal), findsOneWidget);
      expect(
        tester.widget<LessonSeal>(find.byType(LessonSeal)).stamp['level'],
        'N4',
      );
      await tester.tap(find.text('To unlock 1'));
      await animate();
      expect(
        tester.widget<LessonSeal>(find.byType(LessonSeal)).stamp['level'],
        'N5',
      );
      await tester.tap(find.byTooltip('Close'));
      await animate();
      await tester.tap(find.text('Kanji'));
      await animate();
      await tester.tap(find.text('Certificates'));
      await animate();
      expect(find.text('More certificates'), findsOneWidget);
      await tester.tap(find.text('More certificates'));
      await animate();
      await tester.tap(find.text('Claim 1'));
      await animate();
      expect(find.text('Claim certificate'), findsOneWidget);
      expect(find.text('More certificates'), findsNothing);
      await tester.tap(find.text('To unlock 7'));
      await animate();
      expect(find.text('More certificates'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets("Path and selected subject recenter the next test", (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const BenGo(probe: reachable));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    final h = tester.state<Hub>(find.byType(Home));
    h.update(() {
      h.data = {
        'user': {'id': 1, 'level': 'N5', 'target': 'N4', 'avatar': 0},
        'streak': 0,
        'incoming': 0,
        'path': [
          for (int i = 0; i < 14; i++)
            <String, dynamic>{
              'kind': 'grammar',
              'level': i < 8 ? 'N5' : 'N4',
              'number': i % 8 + 1,
              'title': 'Patterns',
              'lesson': i + 1,
              'locked': i > 8,
              'status': i < 8
                  ? 'claimed'
                  : i == 8
                  ? 'resume'
                  : 'learn',
              'learned': 0,
              'ids': [i + 1],
            },
        ],
      };
      h.page = 'Path';
      h.track = 'grammar';
    });
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final scroll = tester
        .widget<ListView>(
          find.descendant(
            of: find.byType(LessonTrail),
            matching: find.byType(ListView),
          ),
        )
        .controller!;
    final start = scroll.offset;
    expect(start, greaterThan(1500));
    for (final label in ['Path', 'Grammar']) {
      scroll.jumpTo(0);
      await tester.pump();
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(scroll.offset, closeTo(start, 1));
      expect(find.text('Resume'), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("Offline startup can retry without losing the login screen", (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    bool up = false;
    await tester.pumpWidget(BenGo(probe: () async => up));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Contact support'), findsOneWidget);
    up = true;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(Access), findsOneWidget);
  });
  test(
    'Voice bands respond separately to bass, speech and high frequencies',
    () {
      VoiceEnergy tone(int frequency) {
        final samples = ByteData(3200);
        for (int i = 0; i < 1600; i++) {
          samples.setInt16(
            i * 2,
            (1600 * math.sin(2 * math.pi * frequency * i / 16000)).round(),
            Endian.little,
          );
        }
        return VoiceEnergy()..read(samples.buffer.asUint8List());
      }

      expect(tone(0).power, 0);
      final low = tone(100), speech = tone(950), high = tone(5400);
      expect(low.bass, greaterThan(low.mid));
      expect(speech.mid, greaterThan(speech.bass));
      expect(high.air, greaterThan(high.mid));
    },
  );
  testWidgets('Yuki shows only the voice stage and dock without AI', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const BenGo(probe: reachable));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    final h = tester.state<Hub>(find.byType(Home));
    h.update(() {
      h.data = {
        'user': {'id': 1},
        'ai': false,
      };
      h.page = 'Yuki';
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byType(Yuki), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    expect(find.text('Next practice card'), findsNothing);
    expect(
      find.byWidgetPredicate((w) => w is CustomPaint && w.painter is Vapor),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });
  test('Mono WAV headers match audio', () {
    final b = wave(Uint8List(32000));
    expect(b.length, 32044);
    expect(ByteData.sublistView(b).getUint32(24, Endian.little), 16000);
  });
  testWidgets('Sign in first and switch to account creation', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const BenGo(probe: reachable));
    await tester.pump();
    expect(find.byType(Greeting), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(Greeting), findsNothing);
    expect(find.byType(FlashArt), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Confirm password'), findsNothing);
    await tester.tap(find.text('Create account'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('Confirm password'), findsOneWidget);
  });

  testWidgets(
    'Eight long player names and bilingual answers fit narrow and wide battle views',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      await tester.pumpWidget(const BenGo(probe: reachable));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      final h = tester.state<Hub>(find.byType(Home));
      final players = <Obj>[
        for (int i = 0; i < 8; i++)
          {
            'uid': i + 1,
            'avatar': i % 6,
            'name': 'Long display name for player $i',
            'score': 1000 + i,
            'hp': 4,
            'shield': true,
            'knife': true,
            'locked': false,
            'combo': 3,
            'correct': 3,
          },
      ];
      h.update(() {
        h.data = {
          'user': {'id': 1, 'avatar': 0},
          'streak': 1,
        };
        h.page = 'Room';
        h.room = {
          'type': 'royale',
          'state': 'playing',
          'turn': 4,
          'total': 12,
          'phase': 'play',
          'people': players,
          'history': [],
          'duration': 12000,
          'left': 12000,
          'question': {
            'kind': 'grammar',
            'level': 'N5',
            'jp': 'をください',
            'example': '水をください。',
            'options': [
              for (int i = 0; i < 4; i++)
                {
                  'id': i + 1,
                  'en': 'Ask for a nearby object politely',
                  'ta': 'தயவுசெய்து பொருளைக் கேளுங்கள்',
                },
            ],
          },
        };
      });
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final width in [320.0, 395.0, 1100.0]) {
        await tester.binding.setSurfaceSize(Size(width, 720));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 340));
        expect(tester.takeException(), isNull);
        expect(find.text('You'), findsOneWidget);
        expect(find.textContaining('Ask for a nearby'), findsNWidgets(4));
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
