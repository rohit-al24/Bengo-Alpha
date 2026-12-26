part of 'main.dart';

const brandName = 'BenGo', fullName = 'Benkyo Nihango';
Widget logo(double side) => Image.asset(
  'assets/mark.png',
  width: side,
  height: side,
  filterQuality: FilterQuality.medium,
  excludeFromSemantics: true,
);
Widget wordmark(double size, {bool light = false}) => FittedBox(
  fit: BoxFit.scaleDown,
  child: Text.rich(
    TextSpan(
      children: [
        const TextSpan(text: 'Ben'),
        TextSpan(
          text: 'Go',
          style: TextStyle(color: light ? const Color(0xffffde9d) : jade),
        ),
      ],
    ),
    style: TextStyle(
      color: light ? Colors.white : ink,
      fontSize: size,
      letterSpacing: -size * .041,
      fontWeight: FontWeight.w900,
      height: 1.15,
      shadows: light
          ? const [
              Shadow(
                color: Color(0x60241069),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ]
          : null,
    ),
  ),
);

// Twilight landscape in separate layers so the horizon stays still as petals drift.
class Twilight extends CustomPainter {
  final double phase;
  Twilight(this.phase);
  @override
  bool shouldRepaint(Twilight old) => old.phase != phase;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final paint = Paint();
    canvas.drawRect(
      Offset.zero & size,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xff27156c),
            Color(0xff6338df),
            Color(0xff9861ee),
            Color(0xffffaea7),
          ],
          stops: [0, .45, .78, 1],
        ).createShader(Offset.zero & size),
    );
    paint.shader = null;
    final r = math.min(w, h);
    final sun = Offset(w * .867, h * .46);
    canvas.drawCircle(
      sun,
      r * .24,
      paint
        ..shader = const RadialGradient(
          colors: [Color(0xaaffdb9b), Color(0x00ffb598)],
        ).createShader(Rect.fromCircle(center: sun, radius: r * .24)),
    );
    canvas.drawCircle(
      sun,
      r * .102,
      paint
        ..shader = null
        ..color = const Color(0xffffdbad),
    );
    for (int i = 0; i < 37; i++) {
      final x = (.011 + i * .61803) % 1 * w, y = (.18 + i * .379) % 1 * h * .69;
      final d = .65 + (.5 + .5 * math.sin(phase * 2 + i)) * 1.05;
      canvas.drawCircle(
        Offset(x, y),
        d,
        paint..color = Colors.white.withValues(alpha: .33 + d * .16),
      );
      if (i % 6 == 0) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: d * 1.3, height: d * 9),
          paint,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: d * 7, height: d * 1.3),
          paint,
        );
      }
    }
    canvas.save();
    canvas.translate(w * .123, h * .59);
    canvas.scale(r / 300);
    canvas.drawPath(
      Path()
        ..moveTo(-180, 146)
        ..quadraticBezierTo(-44, 53, -17, 0)
        ..lineTo(15, 0)
        ..quadraticBezierTo(69, 88, 206, 146)
        ..close(),
      paint..color = const Color(0xff9a81e5),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-45, 41)
        ..lineTo(-17, 0)
        ..lineTo(15, 0)
        ..lineTo(45, 41)
        ..lineTo(15, 25)
        ..lineTo(20, 37)
        ..lineTo(-3, 22)
        ..lineTo(-19, 35)
        ..lineTo(-18, 26)
        ..close(),
      paint..color = const Color(0xfff5eaff),
    );
    canvas.restore();
    for (int i = 0; i < 3; i++) {
      final p = Path()..moveTo(0, h);
      for (int j = 0; j <= 100; j++) {
        final u = j / 100;
        p.lineTo(
          w * u,
          h *
              (.82 +
                  .076 * i +
                  .039 * math.sin(10 * u + 2 * i) +
                  .03 * math.cos(u * 18 + i * 3)),
        );
      }
      canvas.drawPath(
        p
          ..lineTo(w, h)
          ..close(),
        paint
          ..color = const [
            Color(0xff8860df),
            Color(0xff6741c2),
            Color(0xff4829a1),
          ][i],
      );
    }
    for (int i = 0; i < 14; i++) {
      final x = (i * .381 + phase / (2 * math.pi)) % 1 * w,
          y = h * ((.176 + i * .726 + phase / (2 * math.pi)) % 1);
      canvas.save();
      canvas.translate(x + 10 * math.sin(phase + i), y);
      canvas.rotate(i + phase * 2);
      canvas.drawOval(
        Rect.fromLTWH(0, 0, 4 + i % 3 * 1.0, 10),
        paint..color = const Color(0xcfffd3ef),
      );
      canvas.restore();
    }
  }
}

class Greeting extends StatelessWidget {
  const Greeting({
    super.key,
    this.splash = false,
    this.wide = false,
    this.progress = 1,
  });
  final bool splash, wide;
  final double progress;
  @override
  Widget build(BuildContext context) => ClipRect(
    child: LayoutBuilder(
      builder: (_, box) {
        final w = box.maxWidth, h = box.maxHeight, large = splash || wide;
        final side = math
            .min(w * .42, h * (large ? .37 : .49))
            .clamp(48.0, large ? 245.0 : 130.0);
        final entrance = Curves.easeOutBack.transform(
          (progress * 1.65).clamp(0.0, 1.0),
        );
        final fade = (progress * 3 - .85).clamp(0.0, 1.0);
        final center = h * (large ? .41 : .355);
        Widget frame(double t) {
          final list = <(double, Widget)>[];
          if (splash) {
            for (int i = 0; i < 4; i++) {
              final angle = i * math.pi / 2 + progress * 3.8 + t * .2,
                  z = math.sin(angle),
                  k = 1 / (1 - .25 * z);
              final x = w / 2 + side * math.cos(angle) * .88 * k,
                  y = center + side * (z * .263 - .12 * math.cos(angle)) * k;
              final a = math
                  .min(progress * 6, (1 - progress) * 5)
                  .clamp(0.0, 1.0);
              final tile = side * .24;
              list.add((
                z,
                Positioned(
                  key: ValueKey(i),
                  left: 0,
                  top: 0,
                  child: Transform.translate(
                    offset: Offset(x - tile / 2, y - tile / 2),
                    child: Transform.scale(
                      scale: k,
                      child: Opacity(
                        opacity: a,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, .003)
                            ..rotateY(.65 * math.cos(angle))
                            ..rotateZ(.15 * z),
                          child: Container(
                            width: tile,
                            height: tile,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(tile * .28),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0xffbca0ff),
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: txt(
                              ['あ', 'カ', '日', '本'][i],
                              tile * .52,
                              jade,
                              FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ));
            }
          }
          list.add((
            0,
            Positioned(
              key: const ValueKey("mark"),
              top:
                  center -
                  side / 2 +
                  4 * math.sin(t * 2) +
                  (1 - entrance) * side * .35,
              left: (w - side) / 2,
              child: Transform.scale(scale: entrance, child: logo(side)),
            ),
          ));
          list.sort((a, b) => a.$1.compareTo(b.$1));
          return Stack(
            fit: StackFit.expand,
            children: [
              if (splash) ...[
                const RepaintBoundary(child: _Dawn()),
                CustomPaint(painter: Fireflies(t)),
              ] else
                CustomPaint(painter: Twilight(t)),
              Positioned(
                left: (w - side * .72) / 2,
                top: center + side * .48,
                child: Container(
                  width: side * .72,
                  height: 4,
                  decoration: const BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x551f1153),
                        blurRadius: 10,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
              ),
              ...list.map((e) => e.$2),
              Positioned(
                top: center + side * .56 + (1 - fade) * 18,
                left: 16,
                right: 16,
                child: Opacity(
                  opacity: fade,
                  child: Column(
                    children: [
                      wordmark(large ? 39 : 28, light: true),
                      if (large && h > 430) ...[
                        gap(10),
                        txt(fullName, 17, Colors.white, FontWeight.w700),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        }

        return splash ? frame(progress * .85) : Motion(frame, seconds: 14);
      },
    ),
  );
}

class _Dawn extends StatelessWidget {
  const _Dawn();
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: Color(0xff392662)),
      Image.asset(
        'assets/dawn.webp',
        fit: BoxFit.cover,
        alignment: MediaQuery.orientationOf(context) == Orientation.landscape
            ? const Alignment(0, .64)
            : Alignment.center,
        filterQuality: FilterQuality.low,
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [Color(0x66251157), Color(0x66251157), Color(0x10251157)],
            stops: [0, .38, 1],
            radius: .75,
          ),
        ),
      ),
    ],
  );
}

class Sunrise extends CustomClipper<Path> {
  final double fraction;
  const Sunrise(this.fraction);
  @override
  Path getClip(Size size) {
    final center = Offset(size.width * .5, size.height * .41);
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(
        Rect.fromCircle(
          center: center,
          radius: fraction * (size.bottomRight(Offset.zero) - center).distance,
        ),
      );
  }

  @override
  bool shouldReclip(Sunrise old) => old.fraction != fraction;
}

class Launch extends StatelessWidget {
  const Launch({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 1550),
      tween: Tween(begin: 0, end: 1),
      child: child,
      builder: (_, v, home) {
        final exit = Curves.easeInOut.transform(
          ((v - .69) / .31).clamp(0.0, 1.0),
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              ignoring: exit < .85,
              child: TickerMode(
                enabled: exit > 0,
                child: RepaintBoundary(
                  child: ExcludeSemantics(excluding: exit < .85, child: home!),
                ),
              ),
            ),
            if (v < 1)
              IgnorePointer(
                child: ClipPath(
                  clipBehavior: exit == 0 ? Clip.none : Clip.antiAlias,
                  clipper: Sunrise(exit),
                  child: Material(
                    child: v >= .69
                        ? const RepaintBoundary(child: Greeting(splash: true))
                        : RepaintBoundary(
                            child: Greeting(splash: true, progress: v / .69),
                          ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class Access extends StatefulWidget {
  const Access(this.h, {super.key});
  final Hub h;
  @override
  State<Access> createState() => _AccessState();
}

class _AccessState extends State<Access> {
  Hub get h => widget.h;
  bool show = false, verify = false;
  bool get create => h.signingUp;
  bool get setup => h.setup;
  var form = GlobalKey<FormState>();
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void change(bool signup) {
    if (signup == create) return;
    FocusScope.of(context).unfocus();
    show = false;
    verify = false;

    h.update(() {
      form = GlobalKey<FormState>();
      h.signingUp = signup;
      h.password.clear();
      h.confirm.clear();
    });
  }

  void previousStage() {
    if (scroll.hasClients) scroll.jumpTo(0);
    h.update(() {
      if (h.planStep) {
        h.planStep = false;
      } else if (h.faceStep) {
        h.faceStep = false;
      } else {
        h.setup = false;
      }
    });
  }

  void next() {
    if (h.busy || !(form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    if (create) {
      h.run(h.nextProfile);
      if (scroll.hasClients) scroll.jumpTo(0);
    } else {
      h.run(h.login);
    }
  }

  Widget field(int i) {
    final secret = i != 0, hidden = i == 1 ? !show : !verify;
    final controller = [h.email, h.password, h.confirm][i];
    final last = create ? i == 2 : i == 1;
    return TextFormField(
      key: ValueKey(i),
      controller: controller,
      keyboardType: secret
          ? TextInputType.visiblePassword
          : TextInputType.emailAddress,
      obscureText: secret && hidden,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: [
        secret
            ? (create ? AutofillHints.newPassword : AutofillHints.password)
            : (create ? AutofillHints.email : AutofillHints.username),
      ],
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      forceErrorText:
          i == 0 &&
              create &&
              h.duplicateAddress == h.email.text.trim().toLowerCase()
          ? 'Email already registered. Sign in instead.'
          : null,
      onChanged: i == 0
          ? (_) {
              if (h.duplicateAddress != null) {
                h.update(() => h.duplicateAddress = null);
              }
            }
          : null,
      onFieldSubmitted: last ? (_) => next() : null,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (s) {
        final v = s ?? '';
        if (i == 0) {
          if (v.trim().isEmpty) return 'Enter your email';
          if (create &&
              !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())) {
            return 'Check the email address';
          }
        }
        if (i == 1 && v.length < 8) return 'Use at least 8 characters';
        if (i == 2 && v != h.password.text) return 'Passwords don’t match';
        return null;
      },
      decoration: InputDecoration(
        errorMaxLines: 2,
        labelText: ['Email', 'Password', 'Confirm password'][i],
        hintText: i == 0
            ? (create ? 'you@example.com' : 'Email or existing username')
            : i == 1
            ? 'At least 8 characters'
            : null,
        prefixIcon: Icon(
          [
            Icons.alternate_email_rounded,
            Icons.lock_outline_rounded,
            Icons.lock_reset_rounded,
          ][i],
          size: 21,
          color: jade,
        ),
        suffixIcon: !secret
            ? null
            : IconButton(
                tooltip: hidden ? 'Show password' : 'Hide password',
                icon: Icon(
                  hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 21,
                  color: muted,
                ),
                onPressed: () => setState(() {
                  if (i == 1) {
                    show = !show;
                  } else {
                    verify = !verify;
                  }
                }),
              ),
        fillColor: const Color(0xfffbfaff),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 18,
        ),
      ),
    );
  }

  Widget tabs() => Container(
    height: 52,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: lilac,
      borderRadius: BorderRadius.circular(19),
    ),
    child: Stack(
      children: [
        AnimatedAlign(
          alignment: create ? Alignment.centerRight : Alignment.centerLeft,
          duration: const Duration(milliseconds: 310),
          curve: Curves.easeOutCubic,
          child: FractionallySizedBox(
            widthFactor: .5,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: depth,
              ),
            ),
          ),
        ),
        Row(
          children: [
            for (final sign in [false, true])
              Expanded(
                child: Semantics(
                  selected: sign == create,
                  child: TextButton(
                    onPressed: () => change(sign),
                    child: FittedBox(
                      child: txt(
                        sign ? 'Create account' : 'Sign in',
                        15,
                        sign == create ? jade : muted,
                        FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
  Widget submit(String name, VoidCallback tap) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: glow,
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(color: Color(0xff4426ae), offset: Offset(0, 3)),
        BoxShadow(
          color: Color(0x406546c1),
          offset: Offset(0, 9),
          blurRadius: 16,
        ),
      ],
    ),
    child: FilledButton(
      onPressed: tap,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: txt(name, 16, Colors.white, FontWeight.w800)),
          gap(10),
          const Icon(Icons.arrow_forward_rounded, size: 21),
        ],
      ),
    ),
  );
  Widget sheet(bool wide) => Container(
    width: double.infinity,
    padding: wide
        ? const EdgeInsets.fromLTRB(36, 24, 36, 18)
        : const EdgeInsets.symmetric(vertical: 9),
    decoration: !wide
        ? null
        : BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(32),
              bottom: Radius.circular(wide ? 32 : 0),
            ),
            boxShadow: depth,
          ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!setup && wide)
          tabs()
        else if (setup)
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Back',
                onPressed: previousStage,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              gap(),
              Expanded(
                child: meter(
                  h.planStep
                      ? 1
                      : h.faceStep
                      ? 0.75
                      : 0.5,
                ),
              ),
              gap(),
              label(
                h.planStep
                    ? '4 / 4'
                    : h.faceStep
                    ? '3 / 4'
                    : '2 / 4',
              ),
            ],
          ),
        if (wide || setup) gap(22),
        TweenAnimationBuilder<double>(
          key: ValueKey((create, setup, h.faceStep, h.planStep)),
          duration: Duration(
            milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : 380,
          ),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0, end: 1),
          builder: (_, v, child) => Opacity(
            opacity: v,
            child: Transform.translate(
              offset: Offset((1 - v) * (create ? 26 : -26), 0),
              child: child,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!wide && !setup) ...[
                Center(
                  child: Text(
                    create ? 'Create your account' : 'Welcome back',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -.9,
                    ),
                  ),
                ),
                gap(6),
                Center(
                  child: Text(
                    create
                        ? 'Learn Japanese in English or தமிழ்.'
                        : 'Ready for your next Japanese lesson?',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: muted,
                      fontWeight: FontWeight.w500,
                      fontSize: 15,
                    ),
                  ),
                ),
              ] else ...[
                title(
                  setup
                      ? h.planStep
                            ? 'Your study path'
                            : h.faceStep
                            ? 'Choose your look'
                            : 'About you'
                      : create
                      ? 'Start learning Japanese'
                      : 'Welcome back',
                ),
                gap(5),
                sub(
                  setup
                      ? h.planStep
                            ? 'Choose how you’ll learn with Yuki.'
                            : h.faceStep
                            ? 'Pick an avatar or upload a photo.'
                            : 'Your birthday stays private.'
                      : create
                      ? 'Get explanations in English, தமிழ் or both.'
                      : 'Sign in to pick up where you left off.',
                ),
              ],
              gap(24),
              if (setup) ...[
                if (!h.planStep && !h.faceStep) ...[
                  input(h.name, 'Display name'),
                  gap(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.cake),
                    title: txt(
                      h.dob.isEmpty
                          ? 'Date of birth'
                          : '${h.dob}  ·  Age ${age(h.dob)}',
                    ),
                    onTap: () async {
                      final now = DateTime.now();
                      final d = await showDatePicker(
                        context: context,
                        firstDate: DateTime(now.year - 120),
                        lastDate: now,
                        initialDate:
                            DateTime.tryParse(h.dob) ?? DateTime(now.year - 18),
                      );
                      if (d != null) {
                        h.update(
                          () => h.dob = d.toIso8601String().split('T').first,
                        );
                      }
                    },
                  ),
                  gap(),
                  TextField(
                    controller: h.handle,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Username',
                      prefixText: '@',
                      helperText: '3–24 letters, numbers or underscores',
                      helperMaxLines: 2,
                    ),
                  ),
                  gap(20),
                  submit('Continue', () {
                    if (!RegExp(
                      r'^[a-zA-Z0-9_]{3,24}$',
                    ).hasMatch(h.handle.text.trim())) {
                      h.toast('Choose a valid username.');
                      return;
                    }
                    if (h.name.text.trim().isEmpty) {
                      h.toast('Choose a display name.');
                      return;
                    }
                    FocusScope.of(context).unfocus();
                    if (scroll.hasClients) scroll.jumpTo(0);
                    if (h.dob.isEmpty) {
                      h.toast('Choose your date of birth.');
                      return;
                    }
                    h.update(() => h.faceStep = true);
                  }),
                ] else if (!h.planStep) ...[
                  h.identity(),
                  gap(),
                  submit('Continue', () {
                    if (scroll.hasClients) scroll.jumpTo(0);
                    h.update(() => h.planStep = true);
                  }),
                ] else ...[
                  ...h.profileFields(),
                  submit('Create my path', () => h.run(h.login)),
                ],
              ] else ...[
                AutofillGroup(
                  child: Form(
                    key: form,
                    child: Column(
                      children: [
                        field(0),
                        gap(16),
                        field(1),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 270),
                          curve: Curves.easeOut,
                          child: create
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: field(2),
                                )
                              : const SizedBox(width: double.infinity),
                        ),
                      ],
                    ),
                  ),
                ),
                gap(23),
                submit(create ? 'Continue' : 'Sign in', next),
              ],
            ],
          ),
        ),
      ],
    ),
  );
  Widget mobile(BoxConstraints box) {
    final compact = MediaQuery.sizeOf(context).height < 780;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xfff1edff), Colors.white, Colors.white],
          stops: [0, .48, 1],
        ),
      ),
      child: SingleChildScrollView(
        controller: scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: box.maxHeight,
              maxWidth: 500,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                box.maxWidth < 360 ? 18 : 26,
                12,
                box.maxWidth < 360 ? 18 : 26,
                16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      logo(39),
                      gap(6),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: wordmark(26),
                        ),
                      ),
                      if (compact && !setup)
                        Flexible(
                          child: TextButton(
                            onPressed: () => change(!create),
                            child: FittedBox(
                              child: txt(
                                create ? 'Sign in' : 'Create account',
                                14,
                                jade,
                                FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (!setup) ...[
                    if (box.maxHeight > 510)
                      SizedBox(
                        height: compact
                            ? (box.maxHeight * .145).clamp(74.0, 109.0)
                            : (box.maxHeight * .228).clamp(144.0, 216.0),
                        child: FlashArt(create),
                      ),
                    if (box.maxHeight <= 510) gap(),
                  ] else
                    gap(12),
                  sheet(false),
                  if (!setup && !compact)
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        sub(
                          create ? 'Already have an account?' : 'New to BenGo?',
                        ),
                        TextButton(
                          onPressed: () => change(!create),
                          child: txt(
                            create ? 'Sign in' : 'Create account',
                            15,
                            jade,
                            FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !setup,
    onPopInvokedWithResult: (did, _) {
      if (!did && setup) previousStage();
    },
    child: Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (_, box) {
            final wide = box.maxWidth >= 850;

            if (wide) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: paper),
                  Row(
                    children: [
                      const Expanded(child: Greeting(wide: true)),
                      Expanded(
                        child: Center(
                          child: SingleChildScrollView(
                            controller: scroll,
                            padding: const EdgeInsets.all(25),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 462),
                              child: sheet(true),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }
            return mobile(box);
          },
        ),
      ),
    ),
  );
}

class FlashArt extends StatelessWidget {
  const FlashArt(this.create, {super.key});
  final bool create;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: 324,
        height: 194,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: create ? 0 : 1),
          curve: Curves.easeInOutCubic,
          duration: const Duration(milliseconds: 520),
          builder: (_, v, child) => Motion((t) {
            Widget card(bool front) {
              final x = (front ? 1 : -1) * (1 - 2 * v);
              return Transform.translate(
                offset: Offset(
                  34 * x,
                  (front ? 3 : -6) +
                      5 * math.sin(t + (front ? 0 : 1.3)) -
                      math.sin(math.pi * v) * (front ? 12 : -9),
                ),
                child: Transform.rotate(
                  angle: x * .28 + .035 * math.sin(t),
                  child: Container(
                    width: 102,
                    height: 123,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: front ? null : Colors.white,
                      gradient: front ? glow : null,
                      borderRadius: BorderRadius.circular(23),
                      border: Border.all(
                        width: 2,
                        color: front
                            ? const Color(0xff9966fb)
                            : const Color(0xffe3dbfc),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: front
                              ? const Color(0xff4621ac)
                              : const Color(0xffd3c5f7),
                          offset: const Offset(0, 6),
                        ),
                        const BoxShadow(
                          color: Color(0x346035bd),
                          blurRadius: 20,
                          offset: Offset(1, 16),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        txt(
                          front ? (v < .5 ? 'あ' : 'お') : (v < .5 ? 'A' : 'O'),
                          59,
                          front ? Colors.white : jade,
                          FontWeight.w900,
                        ),
                        Container(
                          width: 38,
                          height: 5,
                          decoration: BoxDecoration(
                            color: front ? const Color(0xffc4afff) : lilac,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        gap(6),
                      ],
                    ),
                  ),
                ),
              );
            }

            return Stack(
              alignment: Alignment.center,
              children: [
                for (final d in [238.0, 290.0])
                  Transform.rotate(
                    angle: -.27,
                    child: Container(
                      width: d,
                      height: d * .42,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.all(
                          Radius.elliptical(d / 2, d * .21),
                        ),
                        border: Border.all(
                          color: const Color(0x24a678ff),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                card(false),
                card(true),
                for (int i = 0; i < 4; i++)
                  Positioned(
                    left: [32.0, 252.0, 53.0, 270.0][i],
                    top: [51.0, 25.0, 139.0, 114.0][i] + 6 * math.sin(t + i),
                    child: Transform.rotate(
                      angle: math.sin(t + i) * .4,
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        color: i.isEven ? const Color(0xffffac36) : violet,
                        size: i < 2 ? 28 : 17,
                      ),
                    ),
                  ),
              ],
            );
          }, seconds: 5),
        ),
      ),
    ),
  );
}
