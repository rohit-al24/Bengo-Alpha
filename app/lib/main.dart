import 'dart:async';
import 'package:flutter/services.dart'
    show HapticFeedback, SystemSound, SystemSoundType, rootBundle;
import 'dart:ui' as ui;
import 'package:image_picker/image_picker.dart';
import 'dart:math' as math;
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'art.dart';
import 'push_stub.dart' if (dart.library.js_interop) 'push_web.dart';
part 'notifications.dart';
part 'trail.dart';
part 'study.dart';
part 'rooms.dart';
part 'motion.dart';
part 'yuki.dart';
part 'entry.dart';
part 'royale.dart';
part 'players.dart';
part 'relay.dart';
part 'custom.dart';
part 'games.dart';
part 'voyage.dart';
part 'arcade.dart';
part 'awards.dart';
part 'guides.dart';
part 'membership.dart';

typedef Obj = Map<String, dynamic>;
Obj decodeApiResponse(int status, List<int> bytes) {
  Object? data;
  try {
    data = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    // Proxies can return plain text, empty bodies or an HTML error page.
  }
  if (status >= 400) {
    if (data is Obj &&
        data['error'] is String &&
        data['error'].trim().isNotEmpty) {
      throw data['error'];
    }
    if (status == 502 || status == 503 || status == 504) {
      throw 'Service temporarily unavailable ($status). Please try again.';
    }
    throw 'Request failed ($status). Please try again.';
  }
  if (data is! Obj) throw 'Invalid server response. Please try again.';
  return data;
}

const levels = ['N5', 'N4', 'N3', 'N2', 'N1'];
const languages = ['Both', 'Tamil', 'English'];
const store = FlutterSecureStorage();
String defaultServer() {
  const custom = String.fromEnvironment('BENGO_URL');
  return custom.isNotEmpty
      ? custom
      : kIsWeb
      ? Uri.base.origin
      : 'http://10.0.2.2:8080';
}

void main() => runApp(const BenGo());

class BenGo extends StatelessWidget {
  const BenGo({super.key, this.probe = checkService});
  final Future<bool> Function() probe;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: brandName,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Roboto',
      fontFamilyFallback: const ['BenTamil', 'BenJP'],
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(seedColor: jade, surface: paper),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: Color(0xffd6cfee)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: jade, width: 1.8),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xffdbd6f1)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: ink,
        behavior: SnackBarBehavior.floating,
      ),
    ),
    home: Launch(child: Home(probe: probe)),
  );
}

Widget gap([double h = 14]) => SizedBox(height: h, width: h);
Widget txt(
  Object? s, [
  double size = 15,
  Color color = ink,
  FontWeight weight = FontWeight.w600,
]) => Text(
  '$s',
  style: TextStyle(
    fontSize: size,
    height: 1.38,
    color: color,
    fontWeight: weight,
  ),
);
Widget title(Object? s) => txt(s, 25, ink, FontWeight.w900);
Widget sub(Object? s) => txt(s, 14, muted, FontWeight.w500);
Widget label(String s) => Text(
  s.toUpperCase(),
  style: const TextStyle(
    color: jade,
    fontWeight: FontWeight.w900,
    letterSpacing: 1.35,
    fontSize: 12,
  ),
);
Widget panel(
  List<Widget> children, {
  Color color = Colors.white,
  double pad = 18,
}) => Container(
  width: double.infinity,
  padding: EdgeInsets.all(pad),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(24),
    border: Border.all(color: const Color(0x196543bf), width: 1.1),
    boxShadow: depth,
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: children,
  ),
);
Widget action(
  String text,
  IconData icon,
  VoidCallback? tap, {
  Color color = jade,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 4),
  child: FilledButton.icon(
    onPressed: tap,
    icon: Icon(icon, size: 21),
    label: Text(
      text,
      style: const TextStyle(
        fontFamily: 'Roboto',
        fontFamilyFallback: ['BenTamil', 'BenJP'],
      ),
      textAlign: TextAlign.center,
    ),
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(51),
      backgroundColor: color,
      foregroundColor: color == jade || color == red || color == ink
          ? Colors.white
          : ink,
      disabledBackgroundColor: const Color(0xffeae6ff),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      textStyle: const TextStyle(
        fontFamily: 'Roboto',
        fontFamilyFallback: ['BenTamil', 'BenJP'],
        fontWeight: FontWeight.w800,
        fontSize: 15,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
      shadowColor: jade,
      elevation: 4,
    ),
  ),
);
Widget tile(
  String name,
  String detail,
  IconData icon,
  VoidCallback? onTap, {
  Color color = mint,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 13),
  child: Material(
    color: Colors.white,
    shadowColor: const Color(0x556043bd),
    elevation: 3,
    borderRadius: BorderRadius.circular(20),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: ink),
      ),
      title: txt(name, 16),
      subtitle: sub(detail),
      trailing: const Icon(Icons.chevron_right_rounded, color: muted),
      onTap: onTap,
    ),
  ),
);
Widget input(
  TextEditingController c,
  String name, {
  bool password = false,
  TextInputType? type,
}) => TextField(
  controller: c,
  obscureText: password,
  keyboardType: type,
  autocorrect: false,
  decoration: InputDecoration(labelText: name),
);
Widget dropdown(
  String name,
  String value,
  List<String> choices,
  ValueChanged<String> onChange,
) => DropdownButtonFormField<String>(
  key: ValueKey('$name$value'),
  initialValue: value,
  isExpanded: true,
  decoration: InputDecoration(labelText: name),
  items: [for (final x in choices) DropdownMenuItem(value: x, child: Text(x))],
  onChanged: (x) => onChange(x!),
);
Widget meter(double value) => TweenAnimationBuilder<double>(
  tween: Tween(end: value),
  duration: const Duration(milliseconds: 500),
  curve: Curves.easeOut,
  builder: (_, v, child) => LinearProgressIndicator(
    value: v.clamp(0, 1),
    minHeight: 11,
    borderRadius: BorderRadius.circular(10),
    color: jade,
    backgroundColor: const Color(0xffeae6ff),
  ),
);
Widget pill(String text, {Color color = mint}) => Container(
  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(14),
  ),
  child: txt(text, 13),
);

class Home extends StatefulWidget {
  const Home({super.key, this.probe = checkService});
  final Future<bool> Function() probe;
  @override
  State<Home> createState() => Hub();
}

class Hub extends State<Home> with WidgetsBindingObserver {
  final handle = TextEditingController(), directory = TextEditingController();
  String inboxBack = 'Friends';
  Obj notifications = {};
  int lastBanner = 0;
  int pollTick = 0;
  final email = TextEditingController(),
      confirm = TextEditingController(),
      password = TextEditingController(),
      name = TextEditingController(),
      chat = TextEditingController();
  final tts = FlutterTts();
  String token = '',
      level = 'N5',
      target = 'N3',
      lang = 'Both',
      page = 'Today',
      parent = 'Today',
      kind = 'word',
      rtype = 'story',
      note = '';
  int card = 0, focus = 0, avatar = 0;
  final images = <String, Future<Uint8List>>{};
  Uint8List? draftPhoto;
  bool photoChanged = false, planStep = false;
  void resetPhoto() {
    draftPhoto = null;
    photoChanged = false;
  }

  bool setup = false, authenticating = false;
  int playTab = 0, cardPage = 0;
  String variant = "Classic", typed = "", dob = "", filterCards = "";
  List<String> parts = [];
  Obj extra = {}, ruby = {};
  bool faceStep = false;
  Obj get board => data["voyage"] ?? {};
  bool signingUp = false,
      busy = false,
      ready = false,
      revealed = false,
      showReading = true;
  Obj data = {}, social = {}, quiz = {}, room = {}, partner = {};
  List<Obj> messages = [];
  Set<int> invites = {};
  Timer? timer;
  bool polling = false;
  int revision = 0;
  bool rangeMode = true;
  int serverOffset = 0;
  final wordQuery = TextEditingController();
  Obj? toFriend;
  Obj storyAuthor = {}, wordStory = {};
  List<Obj> reports = [];
  int? armedRoom, armedTurn, knifeTarget;
  Obj get me => data['user'] ?? {};
  List<Obj> get content => List<Obj>.from(data['content'] ?? []);

  List<Obj> deck = [];
  Obj lantern = {};
  Obj selected = {}, bank = {};
  final bankSearch = TextEditingController();
  List<Obj> get friends => List<Obj>.from(social['people'] ?? []);
  String meaning(Obj x, {bool ex = false}) {
    final en = x[ex ? 'exampleEn' : 'en'], ta = x[ex ? 'exampleTa' : 'ta'];
    if (ta == null || ta.toString().trim().isEmpty) {
      return lang == 'Tamil' ? 'EN • $en' : en ?? '';
    }
    return [
      if (lang != 'Tamil') en,
      if (lang != 'English') ta,
    ].where((s) => s != null && s != '').join('\n');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    rootBundle
        .loadString("assets/ruby.json")
        .then((v) => update(() => ruby = jsonDecode(v)));
    restore();
    timer = Timer.periodic(const Duration(milliseconds: 1600), (_) => poll());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        data.isNotEmpty &&
        page == 'Today') {
      run(refresh);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    wordQuery.dispose();
    bankSearch.dispose();
    tts.stop();
    for (final c in [handle, directory, email, confirm, password, name, chat]) {
      c.dispose();
    }
    super.dispose();
  }

  bool offline = false;
  int pathVisit = 0;
  final guideMemory = <String, String>{};
  int guideRequest = 0;
  String track = "word";
  int? newlyOpened;
  Future<void> restore() async {
    if (ready) update(() => ready = false);
    offline = false;
    try {
      if (!await widget.probe().timeout(const Duration(seconds: 6))) {
        throw const FormatException();
      }
    } catch (_) {
      update(() {
        offline = true;
        ready = true;
      });
      return;
    }
    if (!mounted) return;
    try {
      if ((await store.read(key: 'server') ?? defaultServer()) !=
          defaultServer()) {
        await store.delete(key: 'token');
      }
      token = await store.read(key: 'token') ?? '';
      if (token != '') {
        try {
          await refresh().timeout(const Duration(seconds: 10));
        } catch (_) {
          if (token.isNotEmpty) offline = true;
        }
      }
    } catch (e) {
      note = e.toString();
    }
    if (mounted) setState(() => ready = true);
    if (mounted &&
        !offline &&
        data.isNotEmpty &&
        kIsWeb &&
        Uri.base.queryParameters['inbox'] == '1') {
      openInbox();
    } else if (mounted && !offline && data.isNotEmpty) {
      unawaited(firstGuide('Today'));
    }
  }

  Future<Obj> api(String path, [Obj? body]) async {
    final base = defaultServer().trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(base);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.userInfo != '' ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' &&
                ['localhost', '127.0.0.1', '10.0.2.2'].contains(uri.host)))) {
      throw 'Connection unavailable.';
    }
    final headers = {
      'Content-Type': 'application/json',
      if (token != '' && !['login', 'register'].contains(path))
        'Authorization': 'Bearer $token',
    };
    final dest = Uri.parse('$base/api/$path');
    late http.Response res;
    try {
      res =
          await (body == null
                  ? http.get(dest, headers: headers)
                  : http.post(dest, headers: headers, body: jsonEncode(body)))
              .timeout(Duration(seconds: path == 'tutor' ? 15 : 80));
    } on TimeoutException {
      throw 'The server took too long. Please try again.';
    } on http.ClientException {
      throw 'Could not connect. Check your connection and try again.';
    }
    if (res.statusCode == 401 && token != '') {
      token = '';
      data = {};
      await store.delete(key: 'token');
      if (mounted) setState(() {});
    }
    final out = decodeApiResponse(res.statusCode, res.bodyBytes);
    if (out['serverTime'] != null) {
      serverOffset = out['serverTime'] - DateTime.now().millisecondsSinceEpoch;
    }
    return out;
  }

  void update(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  void toast(Object e) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> run(Future<void> Function() fn) async {
    if (busy) return;
    update(() {
      busy = true;
      note = '';
      revision++;
    });
    try {
      await fn();
    } catch (e) {
      toast(e);
    } finally {
      update(() => busy = false);
    }
  }

  Future<void> refresh() async {
    progress(await api('me'));
    resetPhoto();
    avatar = me['avatar'] ?? 0;
    name.text = me['name'];
    level = me['level'];
    target = me['target'];
    rangeMode = level != target;
    lang = me['lang'];
  }

  Future<void> poll() async {
    if (!mounted || busy || polling || data.isEmpty) return;
    final stamp = revision;
    polling = true;
    try {
      if (page == 'Today' &&
          data['resetsAt'] != null &&
          DateTime.now().millisecondsSinceEpoch + serverOffset >=
              data['resetsAt']) {
        final fresh = await api('me');
        if (stamp == revision) update(() => progress(fresh));
      }
      if (page == 'Friends' || page == 'Inbox') {
        final s = await api('social');
        if (stamp == revision && jsonEncode(s) != jsonEncode(social)) {
          update(() {
            social = s;
            data['incoming'] = s['incoming'];
          });
        }
      }
      final expiry = data['membership']?['expires'];
      final expired =
          expiry != null &&
          DateTime.now().millisecondsSinceEpoch + serverOffset >= expiry;
      if (++pollTick % 4 == 0 || expired) {
        final pending = await api('incoming');
        if (stamp == revision && mounted) {
          final fresh = pending['membership'];
          if (fresh != null &&
              jsonEncode(fresh) != jsonEncode(data['membership'])) {
            final changed =
                data['membership']?['id'] != fresh['id'] ||
                data['membership']?['features']?['yuki'] !=
                    fresh['features']['yuki'];
            update(() => data['membership'] = fresh);
            if (fullFree && (page == 'Membership' || page == 'Choose pack')) {
              go('Today');
            }
            final feature = activeFeature;
            if (feature != null && needsPack(feature)) return;
            if (changed && page != 'Membership' && page != 'Choose pack') {
              await refresh();
            }
          }
          if (stamp == revision && mounted) await receiveNotifications(pending);
        }
      }
      if (page == 'Room' && !['done', 'closed'].contains(room['state'])) {
        final r = await api("rooms/${room['id']}");
        if (stamp == revision && jsonEncode(r) != jsonEncode(room)) {
          if (r["state"] == "done") {
            await refresh();
          }
          if (stamp == revision) update(() => room = r);
        }
      }
      if (page == 'Chat') {
        final s = await api('chat', {'uid': partner['id']});
        if (stamp == revision &&
            jsonEncode(s['messages']) != jsonEncode(messages)) {
          update(() => messages = List<Obj>.from(s['messages']));
        }
      }
      if (note == 'Connection interrupted. Reconnecting…') {
        update(() => note = '');
      }
    } catch (_) {
      if (stamp == revision && note == '') {
        update(() => note = 'Connection interrupted. Reconnecting…');
      }
    } finally {
      polling = false;
    }
  }

  Future<void> say(String words) async {
    try {
      await tts.stop();
      await tts.setLanguage('ja-JP');
      await tts.setSpeechRate(.43);
      await tts.speak(words);
    } catch (_) {
      toast('Please install a Japanese voice on your device.');
    }
  }

  String roomFeature(String type) => type == 'story'
      ? 'story'
      : type == 'royale'
      ? 'battle'
      : 'arcade';
  String? get activeFeature => switch (page) {
    'Yuki' || 'Tutor' => 'yuki',
    'Scene' => 'scenes',
    'Pairs' => 'arcade',
    'Quiz' when quiz['mode'] == 'arcade' => 'arcade',
    'Room' => roomFeature(room['type']),
    'Create' => roomFeature(rtype),
    _ => null,
  };
  bool get fullFree => data['membership']?['fullFree'] == true;

  bool needsPack(String key) {
    if (fullFree) return false;
    final membership = data['membership'];
    final expiry = membership?['expires'];
    if (membership != null &&
        (membership['features']?[key] != true ||
            (expiry != null &&
                DateTime.now().millisecondsSinceEpoch + serverOffset >=
                    expiry))) {
      go('Membership');
      toast('Choose a pack with ${packFeatures[key]}.');
      return true;
    }
    return false;
  }

  void go(String p) {
    if (fullFree && (p == 'Membership' || p == 'Choose pack')) p = 'Today';
    if ((p == 'Yuki' || p == 'Tutor') && needsPack('yuki')) return;
    update(() {
      page = p;
      note = '';
      revision++;
    });
    if (p == 'Certificates' || p == 'Path') unawaited(loadAwards(p));
    if (p == 'Play' && playTab == 1) unawaited(firstGuide('Play'));
  }

  void tab(String p) {
    if (p == 'Path') pathVisit++;
    if (p == 'Yuki') {
      focus = 0;
      parent = page;
    }
    go(p);
    if (p == 'Play') {
      run(refresh);
    }
    if (p == 'Friends') {
      run(() async {
        social = await api('social');
        data['incoming'] = social['incoming'];
      });
    } else if (p == 'Today') {
      run(refresh);
    }
  }

  void back() {
    if (page == "Room" && mini.containsKey(room['type']) || page == "Scene") {
      tab("Play");
      return;
    }
    if (page == 'Stamps' || page == 'Certificates') {
      go('Passport');
      return;
    }
    if (page == "Collection" || page == "Shop") {
      go("Passport");
      return;
    }
    if (page == 'Inbox') {
      tab(inboxBack);
      return;
    }
    if ([
      'Circles',
      'Chat',
      'Room',
      'Create',
      'Compose',
      'Word',
      'Results',
    ].contains(page)) {
      tab('Friends');
    } else if (page == 'Tutor' || page == 'Yuki') {
      go(parent);
    } else if (page == 'Pairs') {
      go('Play');
    } else if (page == 'Quiz' && quiz['mode'] == 'checkpoint') {
      go('Path');
    } else if (page == 'Cards' || page == 'Bank') {
      go('Path');
    } else {
      tab('Today');
    }
  }

  Obj get prefs => {
    'avatar': avatar,
    if (photoChanged)
      'photo': draftPhoto == null ? null : base64Encode(draftPhoto!),
    'name': name.text.trim(),
    'level': level,
    'target': target,
    'lang': lang,
  };
  Future<void> login() async {
    if (signingUp && name.text.trim().isEmpty) throw 'Choose a display name.';
    final start = DateTime.now();
    update(() => authenticating = true);
    try {
      token = '';
      final res = await api(signingUp ? 'register' : 'login', {
        'email': email.text.trim(),
        'password': password.text,
        if (signingUp) ...{
          'username': handle.text.trim(),
          if (dob.isNotEmpty) 'dob': dob,
          'confirmPassword': confirm.text,
          ...prefs,
        },
      });
      token = res['token'];
      password.clear();
      confirm.clear();
      await store.write(key: 'server', value: defaultServer());
      await store.write(key: 'token', value: token);
      await refresh();
      final left = 750 - DateTime.now().difference(start).inMilliseconds;
      if (left > 0) await Future<void>.delayed(Duration(milliseconds: left));
      setup = false;
      final pickPack =
          signingUp &&
          !fullFree &&
          data['membership'] != null &&
          directCheckout;
      go(pickPack ? 'Choose pack' : 'Today');
      celebrate('welcome');
      if (!pickPack) unawaited(firstGuide('Today', welcome: true));
    } catch (e) {
      if (signingUp && e.toString().contains('already registered')) {
        duplicateAddress = email.text.trim().toLowerCase();
        setup = false;
      } else {
        setup = signingUp;
      }
      faceStep = planStep = false;
      rethrow;
    } finally {
      update(() => authenticating = false);
    }
  }

  String? duplicateAddress;
  Future<void> nextProfile() async {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.text.trim())) {
      toast('Enter a valid email address.');
      return;
    }
    if (password.text.length < 8) {
      toast('Choose a password with at least 8 characters.');
      return;
    }
    if (password.text != confirm.text) {
      toast('Passwords must match.');
      return;
    }
    final address = email.text.trim().toLowerCase();
    try {
      await api('check-email', {'email': address});
    } catch (e) {
      if (e.toString().contains('already registered')) {
        update(() => duplicateAddress = address);
        return;
      }
      rethrow;
    }
    if (!mounted || !signingUp || address != email.text.trim().toLowerCase()) {
      return;
    }
    update(() {
      duplicateAddress = null;
      setup = true;
      planStep = faceStep = false;
    });
  }

  List<Widget> profileFields() => [
    courseSelector(),
    gap(),
    dropdown('Explanations', lang, languages, (x) => update(() => lang = x)),
    gap(),
  ];
  List<Widget> settings() => [
    title('My profile'),
    gap(),
    profileBanner(),
    gap(),
    if (!fullFree && data['membership'] != null) ...[
      tile(
        'Membership',
        data['membership']['expires'] != null
            ? '${data["membership"]["name"]} · Valid until ${paidDate(data["membership"]["expires"])}'
            : '${data["membership"]["name"]} · Upgrade',
        Icons.workspace_premium_rounded,
        () => go('Membership'),
        color: butter,
      ),
      gap(),
    ],
    galleryLink(),
    certLink(),
    gap(),
    if (me["dob"] != null) sub("Born ${me['dob']}  ·  Age ${age(me['dob'])}"),
    tile(
      'My passport',
      'Stamps, skills and collectibles',
      Icons.auto_stories,
      () => go('Passport'),
    ),
    tile(
      'Yuki • ${me["coach"] ?? "Free talk"}',
      'Mode and interests',
      Icons.graphic_eq,
      coachSettings,
    ),
    gap(18),
    panel([label('Profile picture'), gap(), identity()]),
    gap(18),
    panel([label('Study preferences'), gap(), ...profileFields()]),
    gap(),
    action(
      'Save changes',
      Icons.check,
      () => run(() async {
        data = await api('profile', prefs);
        go('Today');
      }),
    ),
    gap(),

    action('Sign out', Icons.logout, () async {
      try {
        await api('logout', {});
      } catch (_) {}
      await store.delete(key: 'token');
      update(() {
        token = '';
        data = {};
        signingUp = false;
        room = {};
        social = {};
        notifications = {};
        lastBanner = 0;
        handle.clear();
        directory.clear();
        email.clear();
        name.clear();
        password.clear();
        confirm.clear();

        chat.clear();
        bankSearch.clear();
        selected = {};
        lantern = {};
        deck = [];
        bank = {};
        partner = {};
        setup = false;
        level = 'N5';
        target = 'N3';
        rangeMode = true;
        images.clear();
        resetPhoto();
        avatar = 0;
        quiz = {};
        toFriend = null;
        wordQuery.clear();
        reports = [];
        storyAuthor = {};
        wordStory = {};
        messages = [];
        invites = {};
        page = 'Today';
        revision++;
      });
    }, color: mint),
  ];
  @override
  Widget build(BuildContext context) {
    final authNeeded = data.isEmpty;
    if (authenticating) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              spinner(),
              gap(18),
              title(signingUp ? 'Creating your account…' : 'Signing in…'),
            ],
          ),
        ),
      );
    }
    if (!ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (offline) return ServiceUnavailable(retry: restore);
    if (authNeeded) return Access(this);
    if (page == 'Membership' || page == 'Choose pack') {
      return Membership(this, newAccount: page == 'Choose pack');
    }
    if (!authNeeded && (page == 'Yuki' || page == 'Tutor')) {
      return Yuki(host: this, focus: focus);
    }
    const tabs = ['Today', 'Path', 'Yuki', 'Play', 'Friends'];
    final i = tabs.indexOf(page), root = i >= 0 || authNeeded;
    final children = switch (page) {
      'Today' => today(),
      'Circles' => circles(),
      'Stamps' => stampBook(),
      'Certificates' => certificateBook(),
      'Passport' => passport(),
      'Shop' => shop(),
      'Collection' => collection(),
      'League' => league(),
      'Scene' => sceneView(),
      'Missions' => missions(),
      'Path' => <Widget>[],
      'Cards' => cards(),
      'Bank' => bankScreen(),
      'Play' => play(),
      'Pairs' => [
        PairBoard(
          key: ValueKey(lantern['token']),
          host: this,
          meaning: (x) => meaning(x),
          speak: say,
          retry: (x) => coach(x),
        ),
      ],
      'Quiz' => test(),
      'Friends' => friendsPage(),
      'Inbox' => inbox(),
      'Word' => wordPage(),
      'Compose' => composePage(),
      'Results' => resultsPage(),
      'Room' => roomPage(),
      'Create' => createRoom(),
      'Chat' => chatPage(),

      _ => settings(),
    };
    return PopScope(
      canPop: root,
      onPopInvokedWithResult: (did, result) {
        if (!did && !busy) back();
      },
      child: Scaffold(
        // Extend the landscape under the dock. SafeArea keeps controls above it.
        extendBody: true,
        body: FujiBackdrop(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      page == 'Room' &&
                          room['type'] == 'royale' &&
                          room['state'] != 'waiting'
                      ? 1120
                      : page == 'Quiz' || page == 'Bank'
                      ? 760
                      : 590,
                ),
                child: Column(
                  children: [
                    ClipRect(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            color: Color(0xc7ffffff),
                            border: Border(
                              bottom: BorderSide(color: Color(0x32aaa5d9)),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(18, 7, 16, 7),
                            child: Row(
                              children: [
                                if (!root)
                                  IconButton(
                                    onPressed: busy ? null : back,
                                    icon: const Icon(Icons.arrow_back_rounded),
                                  ),
                                logo(40),
                                gap(7),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: wordmark(21),
                                  ),
                                ),
                                if (!authNeeded) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xffffedd9),
                                      borderRadius: BorderRadius.circular(17),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.local_fire_department_rounded,
                                          color: Color(0xfffa692b),
                                          size: 19,
                                        ),
                                        txt("${data['streak']}d", 13),
                                      ],
                                    ),
                                  ),
                                  if (root) requestIcon(),
                                  IconButton(
                                    onPressed: busy
                                        ? null
                                        : () {
                                            if (page == 'Room') {
                                              showPlayer(me);
                                              return;
                                            }
                                            resetPhoto();
                                            avatar = me['avatar'] ?? 0;
                                            level = me['level'];
                                            target = me['target'];
                                            rangeMode = level != target;
                                            name.text = me['name'];
                                            lang = me['lang'];
                                            go('Profile');
                                          },
                                    tooltip: 'Profile',
                                    icon: framed(me, 36),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (page == 'Room' &&
                        room['type'] == 'royale' &&
                        room['state'] == 'playing')
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: BattleClock(
                          key: ValueKey("${room['phase']}${room['turn']}"),
                          r: room,
                          sync: poll,
                        ),
                      )
                    else if (busy)
                      const LinearProgressIndicator(minHeight: 3),
                    if (note != '')
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: txt(note, 13, red),
                      ),
                    Expanded(
                      child: AbsorbPointer(
                        absorbing: busy,
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey(
                            '$page$authNeeded$signingUp$setup-${page == "Room" && room["type"] == "royale"
                                ? "${room['turn']}-${room['phase']}"
                                : page == "Quiz"
                                ? quiz["index"]
                                : page == "Bank"
                                ? bank["page"]
                                : page == "Cards"
                                ? card
                                : 0}',
                          ),
                          tween: Tween(begin: 0, end: 1),
                          duration: Duration(
                            milliseconds:
                                MediaQuery.disableAnimationsOf(context)
                                ? 0
                                : page == 'Word'
                                ? 470
                                : 320,
                          ),
                          curve: Curves.easeOutCubic,
                          builder: (_, v, child) => page == 'Word'
                              ? Opacity(
                                  opacity: v,
                                  child: Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.identity()
                                      ..setEntry(3, 2, .001)
                                      ..rotateY((1 - v) * .8)
                                      ..translateByDouble(
                                        75 * (1 - v),
                                        0,
                                        0,
                                        1,
                                      ),
                                    child: child,
                                  ),
                                )
                              : Transform.translate(
                                  offset: Offset(0, 16 * (1 - v)),
                                  child: Opacity(opacity: v, child: child),
                                ),
                          child: page == 'Path'
                              ? LessonTrail(
                                  this,
                                  visit: pathVisit,
                                  key: ValueKey(
                                    [track, me['level'], me['target']].join(),
                                  ),
                                )
                              : ListView(
                                  padding: EdgeInsets.fromLTRB(
                                    16,
                                    page == 'Quiz' ? 4 : 12,
                                    16,
                                    22,
                                  ),
                                  children: children,
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: root && !authNeeded
            ? dock(tabs, i, busy ? null : (j) => tab(tabs[j]))
            : null,
      ),
    );
  }
}
