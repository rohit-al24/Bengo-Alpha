part of 'main.dart';

Widget collectible(int i, double size, {bool animals = false}) => ClipOval(
  child: SizedBox.square(
    dimension: size,
    child: OverflowBox(
      alignment: Alignment(i % 3 - 1.0, i < 3 ? -1 : 1),
      minWidth: size * 3,
      maxWidth: size * 3,
      minHeight: size * 2,
      maxHeight: size * 2,
      child: Image.asset(
        animals ? 'assets/animals.png' : 'assets/characters.png',
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
      ),
    ),
  ),
);

class FujiBackdrop extends StatelessWidget {
  const FujiBackdrop({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(
        child: LayoutBuilder(
          builder: (_, box) {
            final wide = box.maxWidth >= 840;
            final height = wide
                ? box.maxHeight
                : math.min(box.maxHeight, box.maxWidth * .65);
            return DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xffeaf6ff),
                    Color(0xfff4f9ff),
                    Color(0xffdbedf8),
                  ],
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!wide)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Opacity(
                        opacity: .15,
                        child: Image.asset(
                          'assets/fuji.png',
                          width: box.maxWidth,
                          height: box.maxHeight * .46,
                          fit: BoxFit.cover,
                          alignment: Alignment.bottomCenter,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: height,
                    child: ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(
                        sigmaX: wide ? 1 : 3,
                        sigmaY: wide ? 1 : 3,
                        tileMode: TileMode.clamp,
                      ),
                      child: Image.asset(
                        'assets/fuji.png',
                        fit: wide ? BoxFit.fill : BoxFit.cover,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  if (wide)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: const [
                            Color(0x24ffffff),
                            Color(0xeaf5faff),
                            Color(0xeaf5faff),
                            Color(0x24ffffff),
                          ],
                          stops: [
                            0,
                            (.5 - 295 / box.maxWidth),
                            (.5 + 295 / box.maxWidth),
                            1,
                          ],
                        ),
                      ),
                    )
                  else ...[
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: height,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xbeeff8ff),
                              Color(0x9aeff8ff),
                              Color(0xbceff8ff),
                              Color(0xffeff8ff),
                            ],
                            stops: [0, .32, .54, 1],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: height,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xdaf1f9ff), Color(0x00f1f9ff)],
                            stops: [.12, .76],
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      top: height,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xffeff8ff),
                              Color(0xfff4f9ff),
                              Color(0x10cbedff),
                            ],
                            stops: [0, .4, 1],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
      child,
    ],
  );
}

extension Wardrobe on Hub {
  Widget portrait(Obj p, double size) {
    final ref = p['portrait'];
    final fallback = userIcon(p['avatar'] ?? 0, size);
    if (ref == null) return fallback;
    if (!images.containsKey(ref) && images.length >= 80) {
      images.remove(images.keys.first);
    }
    return FutureBuilder<Uint8List>(
      key: ValueKey(ref),
      future: images.putIfAbsent(
        ref,
        () async => base64Decode((await api('portrait/$ref'))['image']),
      ),
      builder: (_, snap) =>
          snap.hasData ? photoView(snap.data!, size) : fallback,
    );
  }

  Widget photoView(Uint8List bytes, double size) => ClipOval(
    child: Image.memory(
      bytes,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, e, st) => face(0, size),
    ),
  );
  Future<void> choosePhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (file == null || !mounted) return;
    if (await file.length() > 12000000) {
      throw 'Choose a photo smaller than 12 MB.';
    }
    try {
      final codec = await ui.instantiateImageCodec(
        await file.readAsBytes(),
        targetWidth: 512,
        allowUpscaling: false,
      );
      try {
        final frame = await codec.getNextFrame();
        final img = frame.image;
        final side = math.min(img.width, img.height).toDouble();
        final rec = ui.PictureRecorder();
        Canvas(rec).drawImageRect(
          img,
          Rect.fromCenter(
            center: Offset(img.width / 2, img.height / 2),
            width: side,
            height: side,
          ),
          const Rect.fromLTWH(0, 0, 160, 160),
          Paint()..filterQuality = FilterQuality.high,
        );
        final picture = rec.endRecording();
        final small = await picture.toImage(160, 160);
        final bytes = await small.toByteData(format: ui.ImageByteFormat.png);
        small.dispose();
        picture.dispose();
        img.dispose();
        if (bytes != null) {
          update(() {
            draftPhoto = bytes.buffer.asUint8List();
            photoChanged = true;
          });
        }
      } finally {
        codec.dispose();
      }
    } catch (_) {
      throw 'Could not read this photo. Try a JPEG or PNG.';
    }
  }

  Widget identity() {
    final custom =
        draftPhoto != null || (!photoChanged && me['portrait'] != null);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(5),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: depth,
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: KeyedSubtree(
              key: ValueKey((avatar, draftPhoto, custom)),
              child: draftPhoto != null
                  ? photoView(draftPhoto!, 92)
                  : custom
                  ? portrait(me, 92)
                  : userIcon(avatar, 92),
            ),
          ),
        ),
        gap(8),
        TextButton.icon(
          onPressed: busy ? null : () => run(choosePhoto),
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(custom ? 'Change photo' : 'Upload a photo'),
        ),
        if (custom)
          TextButton(
            onPressed: () => update(() {
              draftPhoto = null;
              photoChanged = true;
            }),
            child: const Text('Use avatar instead'),
          ),
        gap(6),
        label('Choose a character'),
        gap(10),
        avatars(),
        gap(),
        sub('Your picture is visible to friends and fellow room players.'),
        gap(16),
        if (!setup) input(name, 'Display name'),
        gap(18),
      ],
    );
  }

  Widget profileBanner() => Container(
    decoration: BoxDecoration(
      gradient: glow,
      borderRadius: BorderRadius.circular(28),
      boxShadow: depth,
    ),
    padding: const EdgeInsets.all(20),
    child: Column(
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              child: portrait(me, 66),
            ),
            gap(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  txt(me['name'], 22, Colors.white, FontWeight.w900),
                  txt("@${me['username']}", 14, lilac),
                ],
              ),
            ),
          ],
        ),
        gap(16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            pill(pathName(me)),
            pill("${me['xp']} XP", color: butter),
            pill("${data['streak']} day streak"),
          ],
        ),
        gap(15),
        Row(
          children: [
            Expanded(
              child: stat(
                'Battle wins',
                data['victories']?['wins'] ?? 0,
                Icons.emoji_events_rounded,
              ),
            ),
            gap(10),
            Expanded(
              child: stat(
                'Win streak',
                data['victories']?['streak'] ?? 0,
                Icons.bolt_rounded,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

extension MemoryNotes on Hub {
  Widget hintStrip(Obj x) {
    final list = List<Obj>.from(x['notes']?['friends'] ?? []);
    final count = math.min(3, list.length);
    final mine = x['notes']?['mine'];
    return Center(
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.center,
        children: [
          FilledButton.tonalIcon(
            onPressed: busy ? null : () => openHints(x),
            icon: Icon(
              mine == null ? Icons.lightbulb_outline : Icons.lightbulb,
            ),
            label: Text(mine == null ? 'Add hint' : 'My hint'),
          ),
          if (count > 0) ...[
            gap(10),
            Tooltip(
              message: 'Read friends’ hints',
              child: InkWell(
                onTap: () => openHints(x),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 38,
                      width: 38 + 23.0 * (count - 1),
                      child: Stack(
                        children: [
                          for (int i = 0; i < count; i++)
                            Positioned(
                              left: i * 23.0,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white,
                                  boxShadow: depth,
                                ),
                                child: portrait(list[i], 32),
                              ),
                            ),
                        ],
                      ),
                    ),
                    gap(5),
                    txt(
                      list.length > 3
                          ? '+${list.length - 3}'
                          : list.length == 1
                          ? '1 hint'
                          : '$count hints',
                      13,
                      jade,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> openHints(Obj x) => run(() async {
    final notes = await api("hint/${x['id']}");
    update(() => x['notes'] = notes);
    if (!mounted) return;
    final mine = notes['mine'];
    var shared = mine?['shared'] == 1;
    String draft = mine?['body'] ?? '';
    final result = await showModalBottomSheet<Obj>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            22,
            0,
            22,
            22 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title("${x['jp']} · Memory hint"),
              gap(12),
              TextFormField(
                initialValue: draft,
                onChanged: (v) => change(() => draft = v),
                minLines: 2,
                maxLines: 4,
                maxLength: 240,
                decoration: const InputDecoration(
                  labelText: 'Your hint',
                  hintText: 'A sound, a story or a Tamil or English clue…',
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Share with friends'),
                subtitle: Text(
                  shared
                      ? 'All accepted friends can read this.'
                      : 'Only you can see this.',
                ),
                value: shared,
                onChanged: (v) => change(() => shared = v),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.check),
                label: const Text('Save hint'),
                onPressed: draft.trim().isEmpty
                    ? null
                    : () {
                        if (draft.trim().isNotEmpty) {
                          Navigator.pop(ctx, {
                            'body': draft.trim(),
                            'shared': shared,
                          });
                        }
                      },
              ),
              if (mine != null)
                TextButton(
                  onPressed: () => Navigator.pop(ctx, {'body': ''}),
                  child: const Text('Delete hint'),
                ),
              gap(),
              label('Friends’ hints'),
              gap(8),
              if (notes['friends'].isEmpty)
                sub('No shared hints for this word yet.'),
              for (final f in notes['friends'])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: playerFace(f),
                  title: txt(f['name'], 15, jade),
                  subtitle: txt(f['body'], 16),
                ),
            ],
          ),
        ),
      ),
    );
    if (result == null) return;
    final saved = await api('hint', {'cid': x['id'], ...result});
    update(() => x['notes'] = saved);
    toast(saved['mine'] == null ? 'Hint deleted' : 'Hint saved');
  });
}
