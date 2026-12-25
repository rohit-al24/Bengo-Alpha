import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:bengo/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

void main() {
  test('Mono WAV headers match audio', () {
    final b = wave(Uint8List(32000));
    expect(b.length, 32044);
    expect(ByteData.sublistView(b).getUint32(24, Endian.little), 16000);
  });
  testWidgets('Create account and switch to sign in', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(const BenGo());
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
      await tester.pumpWidget(const BenGo());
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
