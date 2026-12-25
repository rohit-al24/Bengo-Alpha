import 'dart:typed_data';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:bengo/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

Future<bool> reachable() async => true;
void main() {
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
  testWidgets('Create account and switch to sign in', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const BenGo(probe: reachable));
    await tester.pump();
    expect(find.byType(Greeting), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(Greeting), findsNothing);
    expect(find.byType(FlashArt), findsOneWidget);
    expect(find.text('Create your account'), findsOneWidget);
    await tester.tap(find.text('Sign in'));
    await tester.pump(const Duration(milliseconds: 450));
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
