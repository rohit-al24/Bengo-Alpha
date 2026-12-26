import { createHmac, randomBytes } from "node:crypto";
import { test } from "node:test";
import assert from "node:assert/strict";
import request from "supertest";
import { createApp } from "../server.js";
import { matches, makeAI } from "../ai.js";
const word = { jp: "水", kana: "みず", en: "water", ta: "தண்ணீர்" };
const words = [
  word,
  { jp: "を", kana: "を", en: "object marker", ta: "ஐ" },
  { jp: "ください", kana: "ください", en: "please give", ta: "கொடுங்கள்" },
];
const line = {
  jp: "水をください。",
  kana: "みずをください",
  ta: "தண்ணீர் கொடுங்கள்",
  en: "Water, please.",
  words,
};
const fake = {
  title: "Three guests",
  roles: ["Server", "Visitor", "Chef"],
  lines: Array.from({ length: 9 }, (_, i) => ({ ...line, speaker: i % 3 })),
};
const env = {
  ADMIN_PASSWORD: "long-test-password",
  APP_SECRET: "x".repeat(32),
};
const profile = {
  name: "Tester",
  password: "practicePassword",
  lang: "Tamil",
  level: "N5",
  target: "N3",
};
const creds = (username) => ({
  ...profile,
  username,
  email: username + "@test.example",
  confirmPassword: profile.password,
});
function suite(t, sendPush, overrides = {}, gateway) {
  let time = Date.parse("2026-06-01T08:00:00Z"),
    heard = "駅です";
  const prompts = [];
  const app = createApp({
    path: ":memory:",
    env: { ...env, ...overrides },
    now: () => time,
    sendPush,
    request:
      gateway ??
      (async (url, o) => {
        assert.equal(o.headers.Authorization, "Bearer secret-api-test");
        if (url.endsWith("transcriptions"))
          return Response.json({ text: heard });
        const body = JSON.parse(o.body);
        assert.equal(body.store, false);
        prompts.push(JSON.parse(body.input));
        return Response.json({
          output: [
            {
              content: [
                {
                  type: "output_text",
                  text: JSON.stringify(
                    body.instructions.includes("independent Japanese")
                      ? {
                          rows: [
                            {
                              cue: "Ask for a ticket",
                              prompt: "何にしますか。",
                              answer: "切符をください。",
                              others: ["明日です。", "さようなら。"],
                              hint: "切符 means ticket.",
                            },
                          ],
                        }
                      : body.instructions.includes("role-play")
                        ? fake
                        : word,
                  ),
                },
              ],
            },
          ],
        });
      }),
  });
  // Existing gameplay suites exercise all modules. Billing tests use the real defaults.
  if (overrides.BILLING_ENABLED === undefined)
    app.locals.db.exec(
      "UPDATE packs SET body=json_set(body,'$.features',(SELECT json_extract(body,'$.features') FROM packs WHERE id=3)) WHERE id=1",
    );
  t.after(() => app.locals.db.close());
  const api = request(app);
  const call = async (token, url, body, status = 200) => {
    const response = await (
      body ? api.post("/api/" + url).send(body) : api.get("/api/" + url)
    ).set("Authorization", "Bearer " + token);
    assert.equal(
      response.status,
      status,
      JSON.stringify(response.body).slice(0, 300),
    );
    return response.body;
  };
  const reg = async (name) => (await call("", "register", creds(name))).token;
  const staff = async () =>
    (
      await call("", "studio/login", {
        username: "admin",
        password: env.ADMIN_PASSWORD,
      })
    ).token;
  return {
    reg,
    advance: (ms) => (time += ms),
    sweep: app.locals.advanceRoyales,
    remind: app.locals.remind,
    prompts,
    call,
    staff,
    next: () => (time += 86400000),
    pass: () => (heard = "みずをください"),
    db: app.locals.db,
    api,
  };
}
test("strict spoken content and equivalent kana", () => {
  assert(matches("水をください！", line));
  assert(matches("ミズをください", line));
  assert(!matches("水がください", line));
  assert(!matches("", line));
});
test("admin permissions, edits, key protection and sessions", async (t) => {
  const { reg, staff, call, db } = suite(t),
    a = await reg("tester"),
    admin = await staff();
  await call(a, "admin/overview", null, 403);
  const overview = await call(admin, "admin/overview");
  assert.equal(overview.content.filter((c) => c.book).length, 2266 + 164);
  const person = overview.users.find((x) => x.username === "tester");
  assert(!person.hash);
  await call(admin, "admin/user", { ...person, active: true, role: "editor" });
  await call(a, "admin/overview", null, 403);
  const editor = (await call("", "studio/login", creds("tester"))).token;
  await call(editor, "admin/settings", { model: "m", speech: "s" }, 403);
  assert.equal((await call(editor, "admin/overview")).users.length, 0);
  await call(editor, "admin/content", {
    ...word,
    kind: "word",
    level: "N5",
    unit: "Drinks",
  });
  assert(
    (await call(a, "me")).content.some(
      (c) => c.unit === "Drinks" && c.jp === word.jp,
    ),
  );
  await call(admin, "admin/settings", {
    model: "m",
    speech: "s",
    key: "secret-api-test",
  });
  assert(
    !JSON.stringify(await call(admin, "admin/overview")).includes(
      "secret-api-test",
    ),
  );
  assert(
    !db
      .prepare("SELECT secret FROM settings")
      .get()
      .secret.includes("secret-api-test"),
  );
  assert.equal((await call(a, "tutor", { text: "hello" })).reply.jp, "水");
  await call(admin, "admin/user", { ...person, active: false });
  await call(a, "me", null, 401);
});
test("Full vocabulary lesson, checkpoint, retry, tomorrow queue, no double rewards", async (t) => {
  const { reg, call, next } = suite(t),
    a = await reg("learner");
  let state = await call(a, "me");
  const ids = state.sets.find((s) => s.kind === "word").ids;
  const words = state.content.filter((x) => ids.includes(x.id));
  const reward = 10 + words.length - 1;
  for (const x of words.slice(0, -1)) await call(a, "learn", { id: x.id });
  await call(a, "quiz", { mode: "checkpoint" }, 400);
  await call(a, "learn", { id: words.at(-1).id });
  let q = await call(a, "quiz", { mode: "checkpoint" });
  assert.equal(q.total, words.length);
  for (let index = 0; index < words.length; index++) {
    const item = words.find((x) =>
      q.question.reverse ? x.en === q.question.en : x.jp === q.question.jp,
    );
    const choice = index
      ? item.id
      : q.question.options.find((x) => x.id !== item.id).id;
    q = await call(a, "answer", { id: q.id, index, choice });
    if (index === 1) {
      assert.equal((await call(a, "me")).resume, true);
      assert.equal((await call(a, "quiz", { mode: "checkpoint" })).index, 2);
    }
  }
  assert.equal(q.answers.filter((x) => x.correct).length, words.length - 1);
  assert.equal(q.reward, reward);
  assert.equal((await call(a, "me")).user.xp, reward);
  const outsider = await reg("other");
  await call(outsider, "claim", { id: q.id }, 409);
  const claims = await Promise.all([
    call(a, "claim", { id: q.id }),
    call(a, "claim", { id: q.id }),
  ]);
  assert.equal(claims[0].added + claims[1].added, 0);
  const wrong = q.answers[0].item.id;
  const retry = await call(a, "quiz", { mode: "retry", quiz: q.id });
  assert.equal(retry.total, 1);
  assert(retry.question.reverse);
  await call(a, "answer", { id: retry.id, index: 0, choice: wrong });
  state = await call(a, "me");
  assert.equal(state.user.xp, reward);
  await call(a, "answer", { id: retry.id, index: 0, choice: wrong });
  assert.equal((await call(a, "me")).user.xp, reward);
  next();
  state = await call(a, "me");
  assert.equal(state.streak, 0);
  assert.equal(state.content.find((x) => x.id === wrong).due, state.today);
  assert.equal((await call(a, "quiz", { mode: "review" })).total, 12);
});
test("AI-only three-person story, private lines, reveal, wrong readings and replay", async (t) => {
  const { reg, staff, call, pass, prompts } = suite(t);
  const [a, b, c, d] = await Promise.all(
    ["one", "two", "three", "four"].map(reg),
  );
  for (const [token, username] of [
    [b, "two"],
    [c, "three"],
  ]) {
    await call(a, "friends", { action: "request", username });
    await call(token, "friends", { action: "accept", username: "one" });
  }
  const friends = (await call(a, "social")).people.map((x) => x.id);
  const { id } = await call(a, "rooms", {
    type: "story",
    scene: "The café",
    friends,
  });
  await call(a, "start", { id }, 409);
  for (const tok of [b, c]) await call(tok, "join", { id });
  await call(a, "start", { id }, 503);
  await call(await staff(), "admin/settings", {
    model: "m",
    speech: "s",
    key: "secret-api-test",
  });
  const room = await call(a, "start", { id });
  assert.equal(room.roles.length, 3);
  assert.equal(room.scene, fake.title);
  assert.deepEqual(prompts.at(-1).scene.avoidTitles, []);
  const repeat = await call(a, "rooms", { type: "story", friends });
  for (const tok of [b, c]) await call(tok, "join", { id: repeat.id });
  await call(a, "start", { id: repeat.id }, 502);
  assert.deepEqual(prompts.at(-1).scene.avoidTitles, [fake.title]);
  assert.equal((await call(a, "rooms/" + repeat.id)).state, "waiting");
  assert(!room.current.words);
  assert.equal((await call(b, "rooms/" + id)).current, null);
  await call(d, "rooms/" + id, null, 403);
  const bytes = Buffer.alloc(4096);
  bytes.write("RIFF");
  bytes.write("WAVE", 8);
  const audio = bytes.toString("base64");
  await call(b, "read", { id, turn: 0, audio }, 409);
  assert(!(await call(a, "read", { id, turn: 0, audio })).ok);
  assert.equal((await call(b, "rooms/" + id)).history.length, 0);
  pass();
  for (let turn = 0; turn < 9; turn++) {
    const result = await call([a, b, c][turn % 3], "read", { id, turn, audio });
    assert(result.ok);
    assert.equal(result.room.history.length, turn + 1);
    assert.equal(
      (await call(c, "rooms/" + id)).history[turn].words[0].ta,
      "தண்ணீர்",
    );
  }
  await call(c, "read", { id, turn: 8, audio }, 409);
  for (const who of [a, b, c])
    assert.equal((await call(who, "me")).user.xp, 15);
  assert.equal((await call(a, "rooms/" + id)).state, "done");
});
test("duel locks, chat and blocking", async (t) => {
  const { reg, call } = suite(t),
    a = await reg("ada"),
    b = await reg("ben");
  await call(a, "friends", { username: "ben", action: "request" });
  await call(b, "friends", { username: "ada", action: "accept" });
  const uid = (await call(a, "social")).people[0].id;
  await call(a, "chat", { uid, body: "おはよう" });
  const { id } = await call(a, "rooms", {
    friends: [uid],
    type: "match",
    scene: "Duel",
  });
  await call(b, "join", { id });
  let r = await call(a, "start", { id });
  const { content } = await call(a, "me");
  for (let turn = 0; turn < 5; turn++) {
    // Some spellings occur in multiple lessons. Match the actual choices.
    const choice = content.find(
      (x) =>
        x.jp === r.question.jp && r.question.options.some((o) => o.id === x.id),
    ).id;
    const bad = r.question.options.find((x) => x.id !== choice).id;
    const answer = await call(a, "move", { id, turn, choice });
    assert(answer.locked);
    assert.equal(answer.history.length, turn);
    await call(a, "move", { id, turn, choice: bad });
    r = await call(b, "move", { id, turn, choice: bad });
  }
  for (const who of [a, b]) assert.equal((await call(who, "me")).user.xp, 15);
  assert.equal(r.people[0].score, 500);
  assert.equal(r.people[1].score, 0);
  await call(a, "friends", { username: "ben", action: "block" });
  await call(a, "chat", { uid }, 403);
});
test("all five paths, complete coverage, grammar, short bank sets and set boundaries", async (t) => {
  const { reg, call, db, next } = suite(t),
    token = await reg("paths");
  const expected = { N5: 674, N4: 630, N3: 1658, N2: 1776, N1: 3070 };
  for (const [level, total] of Object.entries(expected)) {
    const state = await call(token, "profile", {
      ...profile,
      level,
      target: "N1",
    });
    const count = db
      .prepare(
        "SELECT count(distinct ref) AS n FROM content WHERE level=? AND active",
      )
      .get(level);
    assert.equal(count.n, total);
    const bank = await call(token, "bank");
    assert.equal(
      bank.total + state.content.filter((x) => x.ref).length,
      total + (level === "N5" ? 1 : 0),
    );
    const grammar = state.sets.find((x) => x.kind === "grammar");
    for (const id of grammar.ids) await call(token, "learn", { id });
    let q = await call(token, "quiz", {
      mode: "checkpoint",
      item: grammar.ids[0],
    });
    await call(token, "claim", { id: q.id }, 409);
    assert.equal(q.total, 10);
    while (q.question) {
      assert(q.question.grammar);
      assert(q.question.custom);
      q = await call(token, "answer", {
        id: q.id,
        index: q.index,
        choice: q.question.options[0].id,
      });
    }
    next();
    const saved = await call(token, "quiz", {
      mode: "checkpoint",
      item: grammar.ids[1],
    });
    assert.equal(saved.id, q.id);
    assert.equal((await call(token, "claim", { id: q.id })).added, 0);
    assert.equal(
      (await call(token, "me")).sets.find((x) => x.kind === "grammar").status,
      "claimed",
    );
  }
  const state = await call(token, "profile", { ...profile, level: "N5" });
  const [a, b] = state.path.filter((x) => x.kind === "word");
  const xp = state.user.xp;
  await call(token, "learn", { id: a.ids[0] });
  assert.equal((await call(token, "me")).user.xp, xp);
  await call(token, "learn", { id: b.ids[0] }, 403);
  await call(token, "set/" + b.ids[0], undefined, 403);
  await call(token, "reference/" + b.ids[0], undefined, 403);
  const sheet = await call(token, "reference/" + a.ids[0]);
  assert.equal(
    Buffer.from(sheet.image, "base64").toString("ascii", 8, 12),
    "WEBP",
  );
  await call(token, "quiz", { mode: "checkpoint", item: b.ids[0] }, 403);
  const bank = await call(token, "bank?page=2");
  const small = bank.sets.at(-1);
  assert(small.ids.length <= 20);
  await call(token, "quiz", { mode: "checkpoint", item: small.ids[0] }, 403);
  let quiz = await call(token, "quiz", { mode: "checkpoint", item: a.ids[0] });
  assert.equal(quiz.total, a.ids.length);
  while (quiz.question)
    quiz = await call(token, "answer", {
      id: quiz.id,
      index: quiz.index,
      choice: quiz.question.options[0].id,
    });
  assert.equal((await call(token, "me")).user.xp, xp + quiz.reward);
  assert.equal(
    (await call(token, "quiz", { mode: "checkpoint", item: b.ids[0] })).total,
    b.ids.length,
  );
  const kanji = state.path.find((x) => x.kind === "kanji");
  const k = await call(token, "quiz", {
    mode: "checkpoint",
    item: kanji.ids[0],
  });
  assert(k.question.kanji && k.question.options.every((o) => o.jp));
});
test("fresh bank, active lesson counts, no empty fields or tiny sets", (t) => {
  const { db } = suite(t);
  assert.equal(
    db
      .prepare(
        "SELECT count(*) n FROM content WHERE ta='' AND bank=0 AND book IS NULL OR en='' OR jp='' OR kana=''",
      )
      .get().n,
    0,
  );
  assert.equal(
    db
      .prepare(
        "SELECT min(n) n FROM (SELECT count(*) n FROM content WHERE kind!='kanji' AND book IS NULL GROUP BY level,unit,kind,bank)",
      )
      .get().n,
    4,
  );
  const list = db
    .prepare(
      "SELECT level,unit,bank,count(*) n FROM content WHERE kind='word' AND book IS NULL GROUP BY level,unit,bank",
    )
    .all();
  assert(list.every((x) => x.n <= 20));
  assert.equal(
    db.prepare("SELECT level FROM content WHERE jp='働く'").get().level,
    "N5",
  );
  assert.equal(
    db.prepare("SELECT level FROM content WHERE jp='後輩'").get().level,
    "N2",
  );
});

test("email, private handle, password confirmation, avatar and learning context", async (t) => {
  const { call, staff, db, prompts } = suite(t);
  const body = { ...creds("newbie"), username: undefined, avatar: 3 };
  await call("", "register", { ...body, confirmPassword: "different" }, 400);
  await call("", "register", { ...body, email: "invalid" }, 400);
  const { user, token } = await call("", "register", body);
  assert.equal(user.avatar, 3);
  assert(!user.email && !user.username.includes("@"));
  await call("", "register", { ...body, email: body.email.toUpperCase() }, 409);
  await call(
    "",
    "login",
    { username: user.username, password: body.password },
    401,
  );
  const session = await call("", "login", {
    email: body.email.toUpperCase(),
    password: body.password,
  });
  assert.equal(session.user.id, user.id);
  const me = await call(token, "profile", { ...profile, avatar: 5 });
  assert.equal(me.user.avatar, 5);
  const g = me.content.find((x) => x.kind === "grammar");
  await call(token, "learn", { id: g.id });
  const w = me.content[0];
  db.prepare("INSERT INTO learning(uid,cid,misses) VALUES(?,?,1)").run(
    user.id,
    w.id,
  );
  await call(await staff(), "admin/settings", {
    model: "m",
    speech: "s",
    key: "secret-api-test",
  });
  await call(token, "tutor", { text: "Teach me" });
  const lessons = prompts.at(-1).profile.lessons;
  assert(prompts.at(-1).profile.next.length > 0);
  const ky = await call(token, "tutor", {
    text: "Kyo means today, right?",
    history: ["Sunday", "日曜日"],
  });
  assert.equal(ky.reply.term, "今日");
  assert.equal(ky.reply.locale, "en-US");
  assert.equal(ky.reply.ruby["今日"], "きょう");
  assert.match(ky.reply.spoken, /means today/);
  assert.equal(lessons.grammar.learned[0].jp, g.jp);
  assert.equal(lessons.words.review[0].jp, w.jp);
  assert(!lessons.words.fresh.some((x) => x.jp === w.jp));
  assert(!JSON.stringify(prompts).includes(body.email));
});

test("Japanese hints match each transcription model", async () => {
  const wav = Buffer.alloc(4096);
  wav.write("RIFF");
  wav.write("WAVE", 8);
  for (const [speech, field] of [
    ["gpt-transcribe", "languages[]"],
    ["whisper-1", "language"],
  ]) {
    const ai = makeAI(
      () => ({ key: "test", speech }),
      async (url, { body }) => {
        assert.equal(body.get(field), "ja");
        return Response.json({ text: "水" });
      },
    );
    assert.equal(await ai.hear(wav.toString("base64")), "水");
  }
});
test("Yuki auto-detects languages outside Japanese story mode and retries one 503", async () => {
  const wav = Buffer.alloc(4096);
  wav.write("RIFF");
  wav.write("WAVE", 8);
  let attempts = 0;
  const ai = makeAI(
    () => ({ key: "test", speech: "whisper-1" }),
    async (url, { body }) => {
      assert(!body.has("language"));
      attempts++;
      if (attempts === 1) return new Response("", { status: 503 });
      return Response.json({ text: "How do I talk about football?" });
    },
  );
  assert.equal(
    await ai.hear(wav.toString("base64"), true, AbortSignal.timeout(3000)),
    "How do I talk about football?",
  );
  assert.equal(attempts, 2);
  const busy = makeAI(
    () => ({ key: "test", speech: "whisper-1" }),
    async () =>
      new Response("", { status: 503, headers: { "Retry-After": "20" } }),
  );
  await assert.rejects(
    busy.hear(wav.toString("base64"), true, AbortSignal.timeout(3000)),
    { status: 503, message: /temporarily busy/ },
  );
});
test("Unavailable Lite model falls back to Studio for the same multilingual turn", async () => {
  const wav = Buffer.alloc(4096);
  wav.write("RIFF");
  wav.write("WAVE", 8);
  const calls = [];
  const ai = makeAI(
    () => ({
      provider: "gemini",
      model: "gemini-3.5-flash",
      speech: "gemini-3.5-flash",
      key: "AIza-test",
    }),
    async (url, { body }) => {
      calls.push(url);
      assert(JSON.parse(body).contents[0].parts[1].inlineData.data);
      if (url.includes("lite")) return new Response("", { status: 503 });
      return Response.json({
        candidates: [
          {
            content: {
              parts: [
                {
                  text: JSON.stringify({
                    input: "water",
                    jp: "水",
                    kana: "みず",
                    en: "water",
                    ta: "தண்ணீர்",
                  }),
                },
              ],
            },
          },
        ],
      });
    },
  );
  assert.equal(
    (await ai.tutor({}, null, [], undefined, wav.toString("base64"))).jp,
    "水",
  );
  assert.equal(calls.length, 2);
  assert.match(calls[1], /flash:generateContent/);
});
async function arena(t, level = "N4") {
  const s = suite(t),
    { reg, call } = s;
  const a = await reg("host"),
    b = await reg("guest");
  await call(a, "profile", { ...profile, level: "N1", target: "N1" });
  await call(b, "profile", { ...profile, level, target: "N1" });
  await call(a, "friends", { username: "guest", action: "request" });
  await call(b, "friends", { username: "host", action: "accept" });
  const guest = (await call(a, "social")).people[0].id;
  const { id } = await call(a, "rooms", { friends: [guest], type: "royale" });
  await call(a, "start", { id, from: "N5", to: level }, 409);
  const lobby = await call(b, "join", { id });
  const read = () => call(a, "rooms/" + id);
  const deck = () =>
    JSON.parse(s.db.prepare("SELECT data FROM rooms WHERE id=?").get(id).data)
      .deck;
  return { ...s, a, b, id, guest, lobby, read, deck };
}
test("Battle Royale uses current level cap, host authority, concealed answers and strict deadlines", async (t) => {
  const { a, b, id, guest, call, advance, lobby, read, deck, reg } =
    await arena(t);
  assert.deepEqual(lobby.allowed, ["N5", "N4"]);
  await call(await reg("outside"), "rooms/" + id, null, 403);
  await call(b, "start", { id, from: "N5", to: "N4" }, 409);
  await call(a, "start", { id, from: "N5", to: "N3" }, 400);
  await call(b, "profile", { ...profile, level: "N5" });
  await call(a, "start", { id, from: "N4", to: "N4" }, 400);
  const r = await call(a, "start", { id, from: "N5", to: "N5" });
  assert.equal(r.phase, "ready");
  assert(!r.question);
  const cards = deck();
  assert.equal(cards.length, 12);
  assert(cards.every((x) => x.item.level === "N5"));
  advance(4000);
  let q = await read();
  assert(!q.question.item && !q.question.en && !q.history.length);
  const move = { id, turn: 0, choice: cards[0].item.id };
  await call(a, "battle", { ...move, target: guest }, 400);
  await call(a, "battle", move);
  await call(a, "battle", move, 409);
  assert(!(await call(b, "rooms/" + id)).choice);
  advance(q.left);
  await call(b, "battle", move, 409);
  q = await read();
  assert(q.history[0].result.correct);
  assert.equal(q.people[1].hp, 3);
  advance(q.left);
  q = await read();
  assert.equal(q.question.kind, "kanji");
  assert(!q.question.kana && q.question.options.every((x) => x.kana));
  await call(b, "leave", { id }, 409);
});
test("Battle Royale across every level, simultaneous knife hits, shields, tied winners, single payout", async (t) => {
  const { a, b, id, guest, call, advance, read, deck, sweep } = await arena(
    t,
    "N1",
  );
  await call(a, "start", { id, from: "N5", to: "N1" });
  const cards = deck();
  assert.equal(new Set(cards.map((x) => x.item.level)).size, 5);
  advance(4000);
  for (const [turn, q] of cards.entries()) {
    const r = await read();
    assert.equal(r.question.kind, q.kind);
    if (turn < 3) assert.equal(q.kind, ["vocab", "kanji", "grammar"][turn]);
    if (turn === 3) assert(r.people.every((p) => p.knife && p.shield));
    for (const token of [a, b])
      await call(token, "battle", {
        id,
        turn,
        choice: q.item.id,
        ...(turn === 3 ? { target: token === a ? guest : r.owner } : {}),
      });
    const locked = await read();
    assert(locked.left <= 600);
    advance(locked.left);
    sweep();
    const reveal = await read();
    if (turn === 3)
      assert(reveal.people.every((p) => !p.knife && !p.shield && p.hp === 4));
    advance(reveal.left);
    sweep();
  }
  const end = await read();
  assert.equal(end.state, "done");
  assert.equal(end.winners.length, 2);
  assert.equal(end.people[0].xp, 77);
  assert.equal((await call(a, "me")).user.xp, 0);
  assert.equal((await call(a, "me")).pendingBattles[0].xp, 77);
  assert.equal((await call(a, "battle/claim", { id })).added, 77);
  assert.equal((await call(a, "battle/claim", { id })).added, 0);
  assert.equal((await call(b, "me")).user.xp, 0);
  assert.equal((await read()).reward.claimed, 1);
  assert.deepEqual((await call(a, "me")).pendingBattles, []);
  for (let i = 0; i < 3; i++) {
    sweep();
    await read();
  }
  assert.equal((await call(a, "me")).user.xp, 77);
  assert.equal((await call(a, "me")).victories.streak, 1);
});
test("Battle Royale missed cards, elimination, offline catch-up and inactive players", async (t) => {
  const { a, b, id, call, advance, read, deck, sweep, db } = await arena(t);
  await call(a, "start", { id, from: "N4", to: "N4" });
  advance(4000);
  const x = deck()[0];
  await call(a, "battle", { id, turn: 0, choice: x.item.id });
  await call(b, "battle", {
    id,
    turn: 0,
    choice: x.options.find((o) => o.id !== x.item.id).id,
  });
  advance(500000);
  sweep();
  const end = await read();
  assert.equal(end.state, "done");
  assert.equal(end.people[1].hp, 0);
  assert.equal(end.people[0].xp, 29);
  assert.equal(end.people[1].xp, 6);
  assert.equal(
    db.prepare("SELECT misses FROM learning WHERE cid=?").get(x.item.id).misses,
    1,
  );
});
test("Eight player lobby, invitation withdrawal and spectators", async (t) => {
  const { a, b, reg, call, advance, guest, db } = await arena(t);
  const ids = [guest],
    tokens = [b];
  for (let i = 0; i < 7; i++) {
    const username = "friend" + i,
      token = await reg(username);
    await call(a, "friends", { username, action: "request" });
    await call(token, "friends", { username: "host", action: "accept" });
    ids.push((await call(token, "me")).user.id);
    tokens.push(token);
  }
  await call(a, "rooms", { friends: ids, type: "royale" }, 400);
  const { id } = await call(a, "rooms", {
    friends: ids.slice(0, 7),
    type: "royale",
  });
  await call(a, "dismiss", { id, uid: ids[5] });
  await call(tokens[5], "join", { id }, 403);
  for (const i of [0, 1, 2, 3, 4, 6]) await call(tokens[i], "join", { id });
  await call(tokens[1], "leave", { id });
  const r = await call(a, "start", { id, from: "N5", to: "N5" });
  assert.equal(r.people.length, 6);
  advance(4000);
  const cards = JSON.parse(
    db.prepare("SELECT data FROM rooms WHERE id=?").get(id).data,
  ).deck;
  for (let turn = 0; turn < 4; turn++) {
    const q = await call(a, "rooms/" + id);
    for (const tok of [a, b])
      await call(tok, "battle", { id, turn, choice: cards[turn].item.id });
    advance(q.left + 4200);
  }
  const watch = await call(tokens[2], "rooms/" + id);
  assert.equal(watch.people.find((x) => x.uid === ids[2]).hp, 0);
  assert.equal(watch.state, "playing");
  await call(
    tokens[2],
    "battle",
    { id, turn: 4, choice: cards[4].item.id },
    409,
  );
});
test("Only host selects specific tiers, shared lobby and start enforce current levels", async (t) => {
  const { a, b, id, call, deck } = await arena(t, "N2");
  await call(b, "battle-levels", { id, levels: ["N5"] }, 403);
  for (const bad of [[], ["N1"], ["N5", "N5"], ["N6"], "N5", null]) {
    await call(a, "battle-levels", { id, levels: bad }, 400);
    await call(a, "start", { id, levels: bad }, 400);
  }
  const one = await call(a, "battle-levels", { id, levels: ["N4"] });
  assert.deepEqual(one.range, ["N4"]);
  await call(a, "battle-levels", { id, levels: ["N3", "N5"] });
  assert.deepEqual((await call(b, "rooms/" + id)).range, ["N5", "N3"]);
  await call(a, "start", { id });
  assert.deepEqual([...new Set(deck().map((x) => x.item.level))].sort(), [
    "N3",
    "N5",
  ]);
  await call(a, "battle-levels", { id, levels: ["N4"] }, 403);
});
test("Player cards expose only permitted fields to friends and room members", async (t) => {
  const { a, b, id, guest, reg, call } = await arena(t);
  const c = await reg("observer");
  await call(c, "player/" + guest, null, 403);
  const card = await call(a, "player/" + guest);
  assert.deepEqual(Object.keys(card).sort(), [
    "avatar",
    "learned",
    "level",
    "name",
    "stamps",
    "streak",
    "target",
    "username",
    "wins",
    "xp",
  ]);
  await call(c, "friends", { username: "host", action: "request" });
  await call(a, "friends", { username: "observer", action: "accept" });
  const party = await call(a, "rooms", {
    type: "royale",
    friends: [guest, (await call(c, "me")).user.id],
  });
  await call(c, "join", { id: party.id });
  await call(b, "join", { id: party.id });
  assert.equal((await call(c, "player/" + guest)).username, "guest");
  await call(a, "friends", { username: "guest", action: "block" });
  await call(a, "player/" + guest, null, 403);
});
test("Only the daily mix earns a day, retests avoid XP farming, day boundary uses profile zone", async (t) => {
  const { reg, call, next } = suite(t),
    a = await reg("learner2");
  const me = () => call(a, "me");
  const s = await me();
  assert.equal(new Date(s.resetsAt).toISOString(), "2026-06-01T18:30:00.000Z");
  const finish = async (q) => {
    while (q.question)
      q = await call(a, "answer", {
        id: q.id,
        index: q.index,
        choice: q.question.options[0].id,
      });
    return q;
  };
  for (const id of s.sets.find((x) => x.kind === "grammar").ids)
    await call(a, "learn", { id });
  assert.equal((await me()).streak, 0);
  await finish(await call(a, "quiz", { mode: "daily" }));
  assert.equal((await me()).streak, 1);
  const q = await finish(await call(a, "quiz", { mode: "checkpoint" }));
  assert((await me()).protectedToday);
  next();
  await call(a, "claim", { id: q.id });
  const before = await me();
  assert.equal(before.streak, 1);
  assert(!before.protectedToday);
  await finish(await call(a, "quiz", { mode: "retest", quiz: q.id }));
  assert.equal((await me()).streak, 1);
  assert.equal((await me()).user.xp, before.user.xp);
  await finish(await call(a, "quiz", { mode: "daily" }));
  assert.equal((await me()).streak, 2);
  next();
  next();
  assert.equal((await me()).streak, 0);
});
test("Stories and private relay, first view timing, expiry and access control", async (t) => {
  const { a, b, guest, reg, advance, next, call } = await arena(t),
    c = await reg("stranger");
  const post = async (token, uid) =>
    call(token, "story/post", {
      item: (await call(token, "me")).content[0].id,
      uid,
    });
  const { id } = await post(a);
  await call(c, "story/view", { id }, 403);
  await call(
    a,
    "story/post",
    { item: (await call(a, "me")).content[0].id },
    409,
  );
  const view = await call(b, "story/view", { id });
  assert(!view.item);
  advance(4570);
  const again = await call(b, "story/view", { id });
  assert.equal(view.opened, again.opened);
  const ans = { id, choice: view.options[0].id };
  const result = await call(b, "story/answer", ans);
  await call(b, "story/answer", ans, 409);
  const stats = (await call(a, "story/results")).posts[0];
  assert.equal(stats.viewers.length, 1);
  assert.equal(stats.viewers[0].elapsed, 4570);
  assert.equal(!!stats.viewers[0].correct, result.correct);
  assert.equal((await call(b, "story/results")).posts.length, 0);
  const relay = async () =>
    (await call(a, "social")).people.find((p) => p.id === guest).relay;
  assert.equal((await relay()).days, 0);
  async function reply(sender, receiver) {
    const { id } = await post(sender, (await call(receiver, "me")).user.id);
    await call(c, "story/view", { id }, 403);
    const q = await call(receiver, "story/view", { id });
    await call(receiver, "story/answer", { id, choice: q.options[0].id });
  }
  await reply(b, a);
  assert.equal((await relay()).days, 1);
  next();
  await call(b, "story/view", { id }, 403);
  await reply(b, a);
  await reply(a, b);
  assert.equal((await relay()).days, 2);
  assert.equal((await call(a, "me")).streak, 0);
  next();
  next();
  assert.equal((await relay()).days, 0);
});

test("Word hints and portraits respect friendship, edits and removal", async (t) => {
  const { call, reg } = suite(t);
  const { PNG } = await import("pngjs");
  const photo = PNG.sync
    .write(new PNG({ width: 160, height: 160 }))
    .toString("base64");
  const { token: a, user } = await call("", "register", {
    ...creds("hana"),
    photo,
    avatar: 11,
  });
  assert.ok(user.portrait);
  const b = await reg("nori"),
    cid = (await call(a, "me")).content.find((x) => x.kind === "word").id;
  const hints = async () =>
    (await call(b, "set/" + cid)).rows.find((x) => x.id === cid).notes.friends;
  const write = (body, shared) => call(a, "hint", { cid, body, shared });
  await write("my hint", true);
  assert.deepEqual(await hints(), []);
  await call(b, "portrait/" + user.portrait, null, 403);
  await call(a, "friends", { action: "request", username: "nori" });
  await call(b, "friends", { action: "accept", username: "hana" });
  assert.equal((await hints())[0].body, "my hint");
  assert.ok((await call(b, "portrait/" + user.portrait)).image);
  await write("private");
  assert.deepEqual(await hints(), []);
  assert.equal((await call(a, "hint/" + cid)).mine.body, "private");
  await call(a, "profile", { ...profile, photo: "bad" }, 400);
  await call(a, "profile", { ...profile, photo: null });
  await call(b, "portrait/" + user.portrait, null, 403);
  await write("new", true);
  await call(b, "friends", { action: "block", username: "hana" });
  assert.deepEqual(await hints(), []);
  assert.equal((await write("")).mine, null);
});

test("Incoming count, username uniqueness and accepted XP ranking", async (t) => {
  const { call, reg, db } = suite(t);
  const a = await reg("aki"),
    b = await reg("sora"),
    c = await reg("mei");
  await call("", "register", { ...creds("other"), username: "AKI" }, 409);
  for (const token of [b, c])
    await call(token, "friends", { username: "aki", action: "request" });
  assert.equal((await call(a, "me")).incoming, 2);
  assert.equal((await call(a, "social")).people[0].xp, null);
  await call(a, "friends", { username: "mei", action: "accept" });
  assert.equal((await call(a, "incoming")).count, 1);
  db.prepare("UPDATE users SET xp=41 WHERE username='sora'").run();
  const result = await call(a, "friends", {
    username: "sora",
    action: "accept",
  });
  assert.equal(result.incoming, 0);
  assert.deepEqual(
    result.people.map((p) => p.xp),
    [41, 0],
  );
});

test("Solo completion rewards require a finished game and survive retries", async (t) => {
  const { reg, call } = suite(t),
    a = await reg("player"),
    b = await reg("another");
  const board = await call(a, "lantern/start", {}),
    me = await call(a, "me");
  let pick;
  for (const [i, w] of board.left.entries()) {
    const key = board.right.find(
      (m) => m.en === me.content.find((x) => x.id === w.id).en,
    ).key;
    pick = { token: board.token, id: w.id, key };
    if (!i) {
      await call(b, "lantern/pick", pick, 409);
      const wrong = board.right.find((m) => m.key !== key);
      assert.equal(
        (await call(a, "lantern/pick", { ...pick, key: wrong.key })).correct,
        false,
      );
    }
    const result = await call(a, "lantern/pick", pick);
    assert.equal(result.added, i === 4 ? 5 : 0);
  }
  assert.equal((await call(a, "lantern/pick", pick)).added, 0);
  let q = await call(a, "quiz", { mode: "arcade" }),
    move;
  while (q.question) {
    move = { id: q.id, index: q.index, choice: q.question.options[0].id };
    q = await call(a, "answer", move);
  }
  assert.equal(q.gameXP, 10);
  await call(a, "answer", move);
  const end = await call(a, "me");
  assert.equal(end.user.xp, 15);
  assert.equal(end.streak, 0);
});

test("Battle rewards exclude timeouts and separate speed from accuracy", async (t) => {
  const { a, b, id, call, advance, read, deck, sweep } = await arena(t);
  await call(a, "start", { id, from: "N5", to: "N5" });
  await call(a, "battle/claim", { id }, 409);
  advance(4000);
  await read();
  advance(8000);
  await call(a, "battle", { id, turn: 0, choice: deck()[0].item.id });
  advance(500000);
  sweep();
  const end = await read();
  assert.equal(JSON.parse(end.reward.detail).Speed, 0);
  assert.equal(end.people[0].xp, 28);
  assert.equal(end.people[1].xp, 0);
  await call(b, "battle/claim", { id }, 409);
  assert.equal((await call(a, "battle/claim", { id })).added, 28);
});

test("Admin discovery filters models and keeps provider credentials separate", async (t) => {
  const seen = [];
  const app = createApp({
    env,
    path: ":memory:",
    request: async (url, options) => {
      seen.push({ url, options });
      if (url.endsWith("/models")) {
        if (options.headers.Authorization === "Bearer wrong")
          return Response.json({ error: "private" }, { status: 401 });
        return Response.json({
          data: (url.includes("groq")
            ? ["llama-3.3-70b-versatile", "whisper-large-v3", "llama-guard-3"]
            : [
                "gpt-5.4-mini",
                "gpt-image-1",
                "gpt-transcribe",
                "text-embedding-3-small",
              ]
          ).map((id) => ({ id })),
        });
      }
      if (url.endsWith("/audio/transcriptions"))
        return Response.json({ text: "水" });
      return Response.json({
        choices: [{ message: { content: JSON.stringify(word) } }],
      });
    },
  });
  t.after(() => app.locals.db.close());
  // Provider integration exercises paid voice access with an active Fluent term.
  app.locals.db.exec(
    "INSERT INTO subscriptions SELECT id,3,4102444800000 FROM users WHERE role='admin'",
  );
  const api = request(app);
  const { token } = (
    await api
      .post("/api/studio/login")
      .send({ username: "admin", password: env.ADMIN_PASSWORD })
  ).body;
  const post = (path, body) =>
    api
      .post("/api/" + path)
      .set("Authorization", "Bearer " + token)
      .send(body);
  const models = (provider, key) => post("admin/models", { provider, key });
  await models("other", "wrong").expect(400);
  await models("groq", "sk-test").expect(400);
  await models("openai", "gsk_test").expect(400);
  assert.equal(seen.length, 0);
  await models("groq", "wrong").expect(502);
  await models("groq").expect(400);
  const first = await models("openai", "first").expect(200);
  assert.deepEqual(first.body, {
    text: ["gpt-5.4-mini"],
    speech: ["gpt-transcribe"],
  });
  await post("admin/settings", {
    key: "first",
    model: "gpt-5.4-mini",
    speech: "gpt-transcribe",
  }).expect(200);
  await models("groq").expect(400);
  const second = await models("groq", "second").expect(200);
  assert.deepEqual(second.body, {
    text: ["llama-3.3-70b-versatile"],
    speech: ["whisper-large-v3"],
  });
  await post("admin/settings", {
    provider: "groq",
    key: "second",
    model: second.body.text[0],
    speech: second.body.speech[0],
  }).expect(200);
  await post("admin/test", {}).expect(200);
  assert.equal(
    seen.at(-1).url,
    "https://api.groq.com/openai/v1/chat/completions",
  );
  assert.equal(seen.at(-1).options.headers.Authorization, "Bearer second");
  const bytes = Buffer.alloc(4096);
  bytes.write("RIFF");
  bytes.write("WAVE", 8);
  const beforeVoice = seen.length;
  bytes.writeUInt16LE(16, 34);
  bytes.write("data", 36);
  await post("tutor", {
    audio: bytes.toString("base64"),
    transcribeOnly: true,
  }).expect(400);
  assert.equal(seen.length, beforeVoice);
  for (let i = 44; i < bytes.length; i += 2) {
    bytes.writeInt16LE(Math.round(2000 * Math.sin(i / 12)), i);
  }
  await post("tutor", {
    audio: bytes.toString("base64"),
    transcribeOnly: true,
  }).expect(200, { input: "水" });
  assert.equal(seen.length, beforeVoice + 1);
  await post("tutor", { text: "水" }).expect(200);
  assert.equal(seen.length, beforeVoice + 2);
  await post("tutor", { audio: bytes.toString("base64") }).expect(200);
  assert.equal(
    seen.at(-2).url,
    "https://api.groq.com/openai/v1/audio/transcriptions",
  );
  await models("openai").expect(200);
  assert.equal(seen.at(-1).options.headers.Authorization, "Bearer first");
  await models("groq").expect(200);
  assert.equal(seen.at(-1).options.headers.Authorization, "Bearer second");
});

test("Grammar imports are atomic, sampled without replacement, resumable and scored once", async (t) => {
  const { reg, staff, call } = suite(t),
    a = await reg("grammarKid"),
    admin = await staff();
  const state = await call(a, "me"),
    [g, next] = state.path.filter((s) => s.kind === "grammar");
  const pattern = state.content.find((c) => c.id === g.ids[0]).jp;
  const questions = Array.from({ length: 100 }, (_, i) => ({
    pattern,
    prompt: "問題 " + i,
    choices: ["は", "の", "で"],
    answer: 2,
  }));
  const body = { lesson: g.lesson, questions };
  await call(a, "admin/grammar", body, 403);
  await call(admin, "admin/grammar", body);
  await call(
    admin,
    "admin/grammar",
    { ...body, questions: [questions[0], questions[0]] },
    400,
  );
  assert.equal(
    (await call(admin, "admin/grammar?lesson=" + g.lesson)).length,
    100,
  );
  const start = { mode: "checkpoint", item: g.ids[0] };
  let q = await call(a, "quiz", start);
  assert.equal(q.total, 10);
  assert.deepEqual((await call(a, "quiz", start)).question, q.question);
  const seen = new Set();
  while (q.question) {
    seen.add(q.question.jp);
    assert.equal(q.question.correctId, undefined);
    q = await call(a, "answer", {
      id: q.id,
      index: q.index,
      choice: q.question.options.find((x) => x.jp === "の").id,
    });
  }
  assert.equal(seen.size, 10);
  assert.equal(q.reward, 20);
  assert.equal((await call(a, "me")).user.xp, 20);
  await call(a, "answer", { id: q.id, index: 9, choice: 2 });
  assert.equal((await call(a, "me")).user.xp, 20);
  assert(
    (await call(a, "quiz", { mode: "checkpoint", item: next.ids[0] })).question,
  );
  let again = await call(a, "quiz", { mode: "retest", quiz: q.id });
  while (again.question)
    again = await call(a, "answer", {
      id: again.id,
      index: again.index,
      choice: 1,
    });
  assert.equal((await call(a, "me")).user.xp, 20);
});
test("Gemini and Claude discovery, generation and delegated WAV transcription", async (t) => {
  let combinedCalls = 0;
  const app = createApp({
    env,
    path: ":memory:",
    request: async (url, o) => {
      const google = url.includes("googleapis");
      assert.equal(
        o.headers[google ? "x-goog-api-key" : "x-api-key"],
        google ? "AIza-example" : "sk-ant-example",
      );
      if (url.endsWith("/models"))
        return Response.json(
          google
            ? {
                models: [
                  {
                    name: "models/gemini-3.5-flash",
                    supportedGenerationMethods: ["generateContent"],
                  },
                ],
              }
            : { data: [{ id: "claude-test" }] },
        );
      if (!google) {
        assert(url.endsWith("/messages"));
        return Response.json({
          content: [{ type: "text", text: JSON.stringify(word) }],
        });
      }
      const lite = url.endsWith("/gemini-3.5-flash-lite:generateContent");
      assert(lite || url.endsWith("/gemini-3.5-flash:generateContent"));
      const body = JSON.parse(o.body);
      if (!lite)
        assert.equal(
          body.generationConfig.thinkingConfig.thinkingLevel,
          "minimal",
        );
      const parts = body.contents[0].parts;
      if (parts[1]?.inlineData && body.systemInstruction) {
        assert(lite);
        combinedCalls++;
        assert.match(body.systemInstruction.parts[0].text, /any language/);
        return Response.json({
          candidates: [
            {
              content: {
                parts: [
                  {
                    text: JSON.stringify({
                      ...word,
                      input: "எனக்கு தண்ணீர் வேண்டும்",
                    }),
                  },
                ],
              },
            },
          ],
        });
      }
      return Response.json({
        candidates: [
          {
            content: {
              parts: [
                { text: parts[1]?.inlineData ? "水" : JSON.stringify(word) },
              ],
            },
          },
        ],
      });
    },
  });
  t.after(() => app.locals.db.close());
  // Provider integration exercises paid voice access with an active Fluent term.
  app.locals.db.exec(
    "INSERT INTO subscriptions SELECT id,3,4102444800000 FROM users WHERE role='admin'",
  );
  const api = request(app),
    { token } = (
      await api
        .post("/api/studio/login")
        .send({ username: "admin", password: env.ADMIN_PASSWORD })
    ).body;
  const post = (path, b) =>
    api
      .post("/api/" + path)
      .set("Authorization", "Bearer " + token)
      .send(b);
  for (const [provider, key] of [
    ["gemini", "AIza-example"],
    ["anthropic", "sk-ant-example"],
  ]) {
    const { text } = (await post("admin/models", { provider, key }).expect(200))
      .body;
    assert.equal(text.length, 1);
    await post("admin/settings", {
      provider,
      key,
      model: text[0],
      speech: "gemini-3.5-flash",
      voiceProvider: "gemini",
    }).expect(200);
    await post("admin/test", {}).expect(200);
    const bytes = Buffer.alloc(5000);
    bytes.write("RIFF");
    bytes.write("WAVE", 8);
    await post("tutor", { audio: bytes.toString("base64") }).expect(200);
    if (provider === "gemini") {
      const answer = await post("tutor", {
        audio: bytes.toString("base64"),
        live: true,
      }).expect(200);
      assert.equal(answer.body.input, "எனக்கு தண்ணீர் வேண்டும்");
      assert.equal(combinedCalls, 1);
      assert(!("input" in answer.body.reply));
    }
  }
});

test("Continuous tracks normalize endpoints and open the next tier independently", async (t) => {
  const { reg, call } = suite(t),
    a = await reg("climber");
  const state = await call(a, "profile", {
    ...profile,
    level: "N4",
    target: "N5",
  });
  assert.equal(state.user.level, "N5");
  assert.equal(state.user.target, "N4");
  for (const kind of ["word", "grammar", "kanji"]) {
    const list = state.path.filter((x) => x.kind === kind);
    assert.deepEqual([...new Set(list.map((s) => s.level))], ["N5", "N4"]);
    assert.equal(list[0].locked, false);
    assert(list.slice(1).every((x) => x.locked));
  }
  const grammar = state.path.filter((x) => x.kind === "grammar");
  const dest = grammar.find((x) => x.level === "N4").ids[0];
  await call(a, "set/" + dest, undefined, 403);
  for (const lesson of grammar.filter((x) => x.level === "N5")) {
    let q = await call(a, "quiz", { mode: "checkpoint", item: lesson.ids[0] });
    while (q.question)
      q = await call(a, "answer", {
        id: q.id,
        index: q.index,
        choice: q.question.options[0].id,
      });
  }
  const rows = (await call(a, "set/" + dest)).rows;
  assert(rows.length && rows.every((c) => c.level === "N4"));
  const advanced = await call(a, "learn", { id: dest });
  assert.equal(advanced.user.level, "N5");
  assert(
    advanced.path
      .filter((x) => x.kind !== "grammar" && x.level === "N4")
      .every((x) => x.locked),
  );
  assert.equal(
    (await call(a, "quiz", { mode: "checkpoint", item: dest })).total,
    10,
  );
  const single = await call(a, "profile", {
    ...profile,
    level: "N4",
    target: "N4",
  });
  assert(single.path.every((x) => x.level === "N4"));
  assert.equal(single.path.find((x) => x.kind === "grammar").status, "resume");
});

test("AI only retries failures before a connection is established", async () => {
  for (const code of ["UND_ERR_CONNECT_TIMEOUT", "EAI_AGAIN", "ECONNRESET"]) {
    let calls = 0;
    const ai = makeAI(
      () => ({}),
      async () => {
        if (++calls === 1)
          throw new TypeError("connect failed", { cause: { code } });
        return Response.json({ data: [{ id: "gpt-test" }] });
      },
    );
    const models = ai.models({ provider: "openai", key: "test" });
    if (code === "ECONNRESET") {
      await assert.rejects(models, { status: 503 });
      assert.equal(calls, 1);
    } else {
      assert.deepEqual((await models).text, ["gpt-test"]);
      assert.equal(calls, 2);
    }
  }
});

test("Locked notifications, requests, acceptances, invitations, start and read state", async (t) => {
  const pushed = [];
  const { reg, call, db } = suite(t, async (device, payload) => {
    pushed.push(JSON.parse(payload));
  });
  const a = await reg("noticeA"),
    b = await reg("noticeB");
  const feed = (who) => call(who, "notifications");
  const device = {
    endpoint: "https://fcm.googleapis.com/fcm/send/local-test",
    keys: {
      p256dh: Buffer.from([4, ...Buffer.alloc(64)]).toString("base64url"),
      auth: Buffer.alloc(16).toString("base64url"),
    },
  };
  await call(
    b,
    "notifications/device",
    { ...device, endpoint: "https://localhost/test" },
    400,
  );
  assert((await call(b, "notifications/device", device)).enabled);
  await call(a, "friends", { username: "noticeB", action: "request" });
  assert.equal(pushed.length, 1);
  assert.equal((await feed(b)).unread, 1);
  assert.equal((await feed(a)).items.length, 0);
  await call(b, "friends", { username: "noticeA", action: "accept" });
  assert.equal((await feed(b)).unread, 0);
  assert.equal((await feed(a)).items[0].title, "New friend");
  const uid = (await call(b, "me")).user.id;
  const r = await call(a, "rooms", { type: "match", friends: [uid] });
  const last = (await feed(b)).items[0];
  assert.equal(last.room, r.id);
  await call(b, "join", { id: r.id });
  assert.equal((await feed(a)).items[0].title, "Invitation accepted");
  await call(a, "start", { id: r.id });
  assert.equal(pushed.at(-1).title, "Game started");
  assert.equal(
    (await call(b, "notifications/read", { through: last.id })).unread,
    1,
  );
  await call(b, "notifications/settings", { games: false }, 403);
  await call(b, "notifications/device", { enabled: false }, 403);
  await call(a, "rooms", { type: "royale", friends: [uid] });
  assert.equal(pushed.length, 4);
  await call(b, "logout", {});
  assert.equal(db.prepare("SELECT count(*) n FROM push_devices").get().n, 0);
});
test("Local reminders fire once, skip completed days and require an active streak", async (t) => {
  const { reg, call, db, advance, remind } = suite(t);
  const a = await reg("studyA"),
    b = await reg("studyB"),
    c = await reg("studyC");
  const feed = (who) => call(who, "notifications");
  const insert = db.prepare(
    "INSERT INTO test_days(uid,day) SELECT id,? FROM users WHERE username=?",
  );
  insert.run("2026-05-31", "studyA");
  insert.run("2026-06-01", "studyB");
  remind();
  assert.equal((await feed(a)).unread, 0);
  advance(4.5 * 3600000);
  remind();
  remind();
  assert.equal((await feed(a)).items[0].kind, "motivation");
  advance(3 * 3600000);
  remind();
  remind();
  assert.deepEqual(
    (await feed(a)).items.map((x) => x.kind),
    ["streak", "motivation"],
  );
  assert.equal((await feed(b)).unread, 0);
  assert.equal((await feed(c)).unread, 1);
});

test("50 book lessons, independent tracks, readings and grammar keys", (t) => {
  const { db } = suite(t);
  const rows = db
    .prepare("SELECT * FROM content WHERE book IS NOT NULL AND active")
    .all();
  for (let n = 1; n <= 50; n++) {
    const lesson = rows.filter((w) => w.book === n);
    assert(
      lesson.every(
        (w) =>
          w.level === (n <= 25 ? "N5" : "N4") &&
          w.unit.startsWith("Lesson " + n + " · "),
      ),
    );
    assert.equal(new Set(lesson.map((w) => w.lesson)).size, 3);
    const words = lesson.filter((w) => w.kind === "word");
    assert(words.length >= 17);
    for (const w of words.filter((w) => /[一-龯]/.test(w.jp)))
      assert(lesson.some((r) => r.kind === "kanji" && r.jp === w.jp));
    const grammar = lesson.filter((w) => w.kind === "grammar");
    assert(grammar.length >= 3);
    for (const c of grammar) {
      const q = db
        .prepare("SELECT * FROM grammar_questions WHERE cid=? AND lesson=?")
        .get(c.id, c.lesson);
      assert.equal(
        q.prompt.replace("（　）", JSON.parse(q.choices)[q.answer - 1]),
        c.example,
      );
    }
  }
});

test("Journey: all grammar pools, daily balance, rescue, mission limits, coaching and collectibles", async (t) => {
  const { call, reg, db, staff } = suite(t),
    a = await reg("visitor"),
    s = await call(a, "me");
  const pools = db
    .prepare(
      "select l.id,count(q.id) n from lessons l left join grammar_questions q on q.lesson=l.id where l.kind='grammar' and l.supplement=0 group by l.id",
    )
    .all();
  assert.equal(pools.length, 56);
  assert(pools.every((x) => x.n >= 50));
  const l = s.path.find((x) => x.kind === "grammar" && !x.locked);
  const admin = await staff(),
    path = "admin/grammar?lesson=" + l.lesson;
  const questions = await call(admin, path);
  await call(admin, "admin/grammar", { lesson: l.lesson, questions, draw: 7 });
  const first = await call(a, "quiz", { mode: "checkpoint", item: l.ids[0] });
  assert.equal(first.total, 7);
  await call(admin, "admin/grammar", { lesson: l.lesson, questions, draw: 5 });
  assert.deepEqual(
    await call(a, "quiz", { mode: "checkpoint", item: l.ids[0] }),
    first,
  );
  let q = await call(a, "quiz", { mode: "daily" });
  assert.equal(q.total, 12);
  while (q.question)
    q = await call(a, "answer", {
      id: q.id,
      index: q.index,
      choice: q.question.options[0].id,
    });
  assert.equal(new Set(q.answers.map((x) => x.item.kind)).size, 3);
  assert.equal((await call(a, "me")).user.xp, 15);
  assert.equal((await call(a, "quiz", { mode: "daily" })).id, q.id);
  const board = await call(a, "mission", { id: "daily" });
  assert.equal(board.coins, 8);
  await call(a, "mission", { id: "daily" }, 400);
  assert((await call(a, "collection")).rows.length > 0);
  assert((await call(a, "league")).list.length);
  await call(a, "coach", { mode: "Interview", interests: "Cats" });
  assert.equal((await call(a, "me")).user.coach, "Interview");
});
test("All solo games play to completion and cooperative games require invitations", async (t) => {
  const { reg, call } = suite(t),
    a = await reg("studentA"),
    b = await reg("studentB");
  for (const game of [
    "slash",
    "train",
    "ramen",
    "builder",
    "sound",
    "castle",
    "detective",
    "type",
  ]) {
    let r = await call(a, "practice", { game });
    assert.equal(r.total, 6);
    while (r.question) {
      assert.equal(r.question.answer, undefined);
      r = await call(a, "practice/answer", {
        id: r.id,
        turn: r.turn,
        answer: r.question.choices[0] ?? "test",
      });
    }
    assert.equal(r.state, "done");
  }
  assert((await call(a, "quiz", { mode: "rescue" })).total <= 5);
  assert.equal((await call(a, "social")).rooms.length, 0);
  await call(a, "practice", { game: "raid" }, 400);
  await call(a, "practice", { game: "royale" }, 400);
  await call(a, "friends", { action: "request", username: "studentB" });
  await call(b, "friends", { action: "accept", username: "studentA" });
  const friend = (await call(b, "me")).user.id;
  for (const type of ["raid", "sound", "royale"]) {
    const { id } = await call(a, "rooms", { type, friends: [friend] });
    await call(b, "join", { id });
    const r = await call(a, "start", { id, variant: "Teams" });
    assert.equal(r.people.length, 2);
    if (type === "royale") {
      assert.equal(r.people[1].team, 2);
      continue;
    }
    for (const user of [a, b])
      for (let turn = 0; turn < 6; turn++)
        await call(user, "practice/answer", { id, turn, answer: "test" });
    assert.equal((await call(b, "rooms/" + id)).state, "done");
  }
});
test("Lost luggage branches persist and replay never pays twice", async (t) => {
  const { reg, call } = suite(t),
    a = await reg("reader");
  for (const hotel of [true, false]) {
    const route = "Lost luggage";
    let r = await call(a, "scene", { route, restart: true });
    for (const choice of [
      "かばんがありません。",
      hotel ? "ホテルです。" : "駅です。",
      hotel ? "かばんは届きましたか。" : "忘れ物センターはどこですか。",
      hotel ? "赤です。" : "青です。",
      "本が入っています。",
      "助かりました。ありがとうございます。",
    ]) {
      r = await call(a, "scene", { route, choice, step: r.step });
      assert(r.result.ok);
    }
    assert(r.complete);
    assert.equal((await call(a, "me")).voyage.coins, 10);
  }
  await call(a, "frame", { name: "Sunrise" });
  assert.equal((await call(a, "me")).voyage.coins, 0);
});

test("Account gates, private DOB, confidence scheduling and saved teams", async (t) => {
  const { staff, reg, call, db } = suite(t),
    admin = await staff();
  const a = (
      await call("", "register", { ...creds("firstuser"), dob: "2001-01-01" })
    ).token,
    b = await reg("seconduser");
  const first = (await call(a, "me")).user,
    second = (await call(b, "me")).user;
  assert.equal(first.dob, "2001-01-01");
  await call(admin, "admin/user", { ...first, active: true, aiAccess: false });
  await call(a, "tutor", { text: "Hello" }, 403);
  await call(a, "circles", { name: "Study", ids: [second.id] }, 400);
  await call(a, "friends", { action: "request", username: "seconduser" });
  await call(b, "friends", { action: "accept", username: "firstuser" });
  assert.equal((await call(b, "player/" + first.id)).dob, undefined);
  await call(a, "circles", { name: "Study", ids: [second.id] });
  assert.equal((await call(a, "circles")).groups[0].people[0].id, second.id);
  const cid = (await call(a, "me")).path.find((x) => x.kind === "word").ids[0];
  const changed = await call(a, "confidence", { cid, rating: "Again" });
  assert.equal(changed.voyage.weak, 1);
  assert.equal(changed.user.xp, 0);
  assert.equal((await call(a, "quiz", { mode: "rescue" })).total, 1);
  await call(admin, "admin/user", { ...first, active: false });
  await call(a, "me", null, 401);
  for (const q of db.prepare("SELECT * FROM grammar_questions").all()) {
    const choices = JSON.parse(q.choices);
    assert.equal(new Set(choices).size, choices.length, q.prompt);
    assert(
      choices.length >= 2 && choices.length <= 4 && choices[q.answer - 1],
      q.prompt,
    );
    if (q.prompt.startsWith("Replace the brackets"))
      assert(q.prompt.includes("【"), q.prompt);
  }
});

test("Studio privileges stay separate and duplicate registration stops early", async (t) => {
  const { call, staff, db } = suite(t),
    body = creds("dualrole");
  const { user, token } = await call("", "register", body);
  await call("", "studio/login", body, 403);
  await call(await staff(), "admin/user", {
    ...user,
    active: true,
    role: "admin",
  });
  await call(token, "admin/overview", null, 403);
  const learner = await call("", "login", body);
  assert.equal(learner.user.role, "student");
  assert.equal((await call(learner.token, "me")).user.role, "student");
  await call(learner.token, "admin/overview", null, 403);
  for (const username of [body.email, body.username]) {
    const studio = await call("", "studio/login", {
      username,
      password: body.password,
    });
    assert.equal(studio.user.role, "admin");
    assert.equal(
      (await call(studio.token, "admin/overview")).user.role,
      "admin",
    );
  }
  const email = " " + body.email.toUpperCase() + " ";
  assert.equal(
    (await call("", "check-email", { email: "other@example.org" })).available,
    true,
  );
  for (const path of ["check-email", "register"]) {
    const err = await call(
      "",
      path,
      { ...body, username: "someone_else", email },
      409,
    );
    assert.match(err.error, /already registered/);
  }
  assert.equal(
    db.prepare("SELECT count(*) n FROM users WHERE email=?").get(body.email).n,
    1,
  );
});

test("Studio library, level access, replay rotation and a frozen scene during edits", async (t) => {
  const { reg, staff, db, call } = suite(t),
    a = await reg("gamer"),
    admin = await staff();
  const list = (game) => call(admin, "admin/arcade?game=" + game + "&level=N5");
  await call(a, "admin/arcade?game=train", null, 403);
  await call(a, "admin/arcade", { game: "train", rounds: 8 }, 403);
  const before = await list("train");
  assert(before.rows.length >= 20);
  const row = {
    level: "N4",
    prompt: "特急の時間は？",
    answer: "18:00",
    others: ["9:00", "3:00"],
  };
  await call(admin, "admin/arcade", { game: "train", rounds: 8, rows: [row] });
  assert.equal((await list("train")).rows.length, before.rows.length);
  const decks = [];
  for (let i = 0; i < 2; i++) {
    const r = await call(a, "practice", { game: "train" });
    assert.equal(r.total, 8);
    const deck = Object.values(
      JSON.parse(db.prepare("SELECT data FROM rooms WHERE id=?").get(r.id).data)
        .decks,
    )[0];
    decks.push(...deck.map((q) => q.text));
  }
  assert.equal(new Set(decks).size, 16);
  assert(!decks.includes(row.prompt));
  await call(admin, "admin/arcade", { game: "castle", rows: [row] }, 400);
  const castle = await call(a, "practice", { game: "castle" });
  assert(
    castle.question.kana &&
      castle.question.choices.every((s) => castle.question.ruby[s]),
  );
  await call(admin, "admin/settings", {
    model: "m",
    speech: "s",
    key: "secret-api-test",
  });
  const route = "Festival",
    draft = await call(admin, "admin/arcade/draft", {
      topic: route,
      level: "N5",
    });
  assert.equal(draft.rows.length, 1);
  await call(a, "scene", { route }, 400);
  await call(admin, "admin/arcade", { game: "scene", rows: draft.rows });
  const r = await call(a, "scene", { route });
  assert.equal(r.jp, draft.rows[0].prompt);
  assert(!r.answer);
  const x = (await list("scene")).rows.find((v) => v.topic === route);
  await call(admin, "admin/arcade", {
    game: "scene",
    rows: [{ ...x, prompt: "どうぞ。" }],
  });
  assert.equal((await call(a, "scene", { route })).jp, r.jp);
  assert(
    (await call(a, "scene", { route, step: 0, choice: x.answer })).complete,
  );
  assert.equal(
    (await call(a, "scene", { route, restart: true })).jp,
    "どうぞ。",
  );
});
test("Battle deck includes a playable round from each arcade and scene source", async (t) => {
  const { a, id, call, deck } = await arena(t, "N5");
  await call(a, "start", { id, levels: ["N5"] });
  const questions = deck().slice(3);
  assert.deepEqual(questions.map((q) => q.item.source).sort(), [
    "builder",
    "castle",
    "detective",
    "ramen",
    "scene",
    "slash",
    "sound",
    "train",
    "type",
  ]);
  for (const q of questions) {
    assert(q.options.length >= 2 && q.options.length <= 4);
    assert.equal(q.options.find((o) => o.id === q.item.id).en, q.item.en);
  }
});

test("Three tests earn a city stamp, certificate sets gate issue and links expire", async (t) => {
  const { reg, call, staff, api, advance } = suite(t),
    a = await reg("collector"),
    b = await reg("observer"),
    admin = await staff();
  const state = await call(a, "me");
  const rows = state.path.filter((x) => x.level === "N5" && x.number === 1);
  assert.equal(rows.length, 3);
  assert.equal(state.stamps.length, 56);
  const pdf = (await import("node:fs"))
    .readFileSync(new URL("../public/BenGo-template.pdf", import.meta.url))
    .toString("base64");
  const body = {
    title: "First steps",
    ids: rows.map((x) => x.lesson),
    field: "username",
    pdf,
  };
  await call(a, "admin/certifications", body, 403);
  await call(admin, "admin/certifications", { ...body, pdf: "wrong" }, 400);
  const preview = await call(admin, "admin/certifications", {
    ...body,
    preview: true,
  });
  assert(Buffer.from(preview.pdf, "base64").toString("ascii", 0, 4) === "%PDF");
  const { id } = await call(admin, "admin/certifications", body);
  await call(a, "friends", { action: "request", username: "observer" });
  await call(b, "friends", { action: "accept", username: "collector" });
  for (const s of rows) {
    assert(!(await call(a, "me")).stamps.find((x) => x.key === "N5-1").earned);
    await call(a, "certificate", { id }, 403);
    let q = await call(a, "quiz", { mode: "checkpoint", item: s.ids[0] });
    while (q.question)
      q = await call(a, "answer", {
        id: q.id,
        index: q.index,
        choice: q.question.options[0].id,
      });
  }
  const card = await call(b, "player/" + state.user.id);
  assert.equal(card.stamps.length, 1);
  assert.equal(card.stamps[0].key, "N5-1");
  assert(!card.certificates);
  await call(b, "certificate", { id }, 403);
  const issue = await call(a, "certificate", { id });
  assert.equal(issue.name, "collector");
  await api
    .get(issue.url + "?pdf=save")
    .expect("Content-Type", /pdf/)
    .expect(200);
  const catalog = await call(a, "path-awards", {});
  assert(catalog.stamps[0].title);
  assert(catalog.certificates[0].preview.startsWith("/9j/"));
  assert.equal(catalog.certificates[0].edition, 1);
  const saved = await call(admin, "admin/certifications", {
    id,
    preview: true,
  });
  assert(saved.pdf.startsWith("JVBER"));
  await call(a, "admin/certifications", { id, pdf, edition: 1 }, 403);
  await call(
    admin,
    "admin/certifications",
    { id, pdf: "invalid", edition: 1 },
    400,
  );
  await call(admin, "admin/certifications", {
    id,
    pdf,
    edition: 1,
    preview: true,
  });
  await call(admin, "admin/certifications", { id, pdf, edition: 1 });
  const updated = (await call(a, "path-awards", {})).certificates[0];
  assert(updated.updated && updated.available && updated.edition === 2);
  await call(b, "certificate", { id }, 403);
  assert.equal((await call(a, "certificate", { id })).name, "collector");
  assert(!(await call(a, "me")).certificates[0].updated);
  await call(admin, "admin/certifications", { id, active: false });
  assert((await call(a, "me")).certificates[0].issued);
  advance(601000);
  await api.get(issue.url + "?pdf=save").expect(410);
});

test("Perfect XP follows saved settings and a retry cannot double pay", async (t) => {
  const { reg, call, staff, db } = suite(t),
    a = await reg("perfect"),
    admin = await staff();
  const uid = (await call(a, "me")).user.id;
  await call(admin, "admin/arcade", { game: "train", rounds: 1, xp: 17 });
  await call(admin, "admin/arcade", { game: "train", xp: -1 }, 400);
  await call(admin, "admin/arcade", { game: "scene", xp: 23 });
  const initial = (await call(a, "me")).user.xp;
  for (const [correct, expected] of [
    [false, 0],
    [true, 17],
    [true, 0],
  ]) {
    const r = await call(a, "practice", { game: "train" });
    const answer = JSON.parse(
      db.prepare("select data from rooms where id=?").get(r.id).data,
    ).decks[uid][0].answer;
    const end = await call(a, "practice/answer", {
      id: r.id,
      turn: 0,
      answer: correct ? answer : "wrong",
    });
    assert.equal(end.earnedXP, expected);
  }
  const route = "Lost luggage";
  for (const [miss, expected] of [
    [true, 0],
    [false, 23],
    [false, 0],
  ]) {
    let s = await call(a, "scene", { route, restart: true });
    if (miss) {
      await call(a, "scene", {
        route,
        step: 0,
        choice: s.choices.find((x) => x !== "かばんがありません。"),
      });
      assert.equal((await call(a, "scene", { route })).mistakes, 1);
    }
    for (const choice of [
      "かばんがありません。",
      "ホテルです。",
      "かばんは届きましたか。",
      "赤です。",
      "本が入っています。",
      "助かりました。ありがとうございます。",
    ])
      s = await call(a, "scene", { route, step: s.step, choice });
    assert.equal(s.earnedXP, expected);
  }
  assert.equal((await call(a, "me")).user.xp, initial + 40);
  assert.equal((await call(a, "me")).voyage.coins, 11);
});

test("Dragon Raid pays only perfect players on a winning team", async (t) => {
  const { reg, call, staff, db } = suite(t),
    a = await reg("raiderone"),
    b = await reg("raidertwo"),
    admin = await staff();
  await call(admin, "admin/arcade", { game: "raid", rounds: 3, xp: 28 });
  await call(a, "friends", { action: "request", username: "raidertwo" });
  await call(b, "friends", { action: "accept", username: "raiderone" });
  const first = (await call(a, "me")).user.id,
    second = (await call(b, "me")).user.id;
  const { id } = await call(a, "rooms", { type: "raid", friends: [second] });
  await call(b, "join", { id });
  await call(a, "start", { id });
  const { decks } = JSON.parse(
    db.prepare("SELECT data FROM rooms WHERE id=?").get(id).data,
  );
  for (const [token, uid] of [
    [a, first],
    [b, second],
  ])
    for (const [turn, q] of decks[uid].entries()) {
      await call(token, "practice/answer", {
        id,
        turn,
        answer: uid === second && turn === 0 ? "wrong" : q.answer,
      });
    }
  assert.equal((await call(a, "rooms/" + id)).earnedXP, 28);
  assert.equal((await call(b, "rooms/" + id)).earnedXP, 0);
});

const merchant = {
  BILLING_ENABLED: "true",
  UPI_VPA: "demo@bank",
  UPI_MERCHANT: "Example Shop",
  UPI_MCC: "8299",
};
test("UPI quote, manual verification, referral and access expiry", async (t) => {
  const { call, reg, staff, advance, db } = suite(t, null, merchant),
    admin = await staff(),
    a = await reg("buyer"),
    b = await reg("invitefriend");
  const offer = {
    pack: 3,
    months: 3,
    code: (await call(b, "membership")).referral,
  };
  await call(a, "admin/payments", null, 403);
  await call(b, "membership/quote", offer, 400);
  await call(a, "tutor", { text: "hello" }, 403);
  await call(a, "rooms", { type: "royale", friends: [1] }, 403);
  await call(a, "scene", { route: "Lost luggage" }, 403);
  const quote = await call(a, "membership/quote", offer);
  assert.equal(quote.amount, 72657);
  await call(a, "membership/order", { ...offer, amount: 1 }, 409);
  const order = await call(a, "membership/order", {
    ...offer,
    amount: quote.amount,
  });
  const params = new URL(order.uri).searchParams;
  assert.equal(params.get("am"), "726.57");
  assert.equal(params.get("pa"), merchant.UPI_VPA);
  assert.equal(params.get("tr"), order.id);
  assert(order.qr.startsWith("iVBOR"));
  const utr = "123456789123",
    proof = { id: order.id, utr };
  await call(b, "membership/receipt", proof, 409);
  await call(a, "membership/receipt", proof);
  assert.equal((await call(a, "membership")).current.id, 1);
  const review = {
    ...proof,
    approve: true,
    amount: quote.amount,
    confirmed: true,
  };
  await call(a, "admin/payments/review", review, 403);
  await call(admin, "admin/payments/review", { ...review, amount: 2 }, 400);
  await call(
    admin,
    "admin/payments/review",
    { ...review, utr: "123456789111" },
    400,
  );
  await call(admin, "admin/payments/review", review);
  await call(admin, "admin/payments/review", review, 409);
  assert.equal((await call(a, "me")).membership.id, 3);
  assert.equal((await call(b, "me")).user.xp, 100);
  await call(a, "scene", { route: "Lost luggage" });
  await call(a, "membership/quote", offer, 400);
  const second = await call(b, "membership/order", {
    pack: 3,
    months: 1,
    amount: 29900,
  });
  await call(b, "membership/receipt", { id: second.id, utr });
  await call(
    admin,
    "admin/payments/review",
    { ...review, id: second.id, amount: 29900 },
    409,
  );
  await call(admin, "admin/payments/review", { id: second.id, approve: false });
  assert(
    !JSON.stringify(db.prepare("select * from orders").all()).includes(utr),
  );
  advance(94 * 86400000);
  const renewed = (
    await call("", "login", {
      email: creds("buyer").email,
      password: profile.password,
    })
  ).token;
  await call(renewed, "scene", { route: "Lost luggage" }, 403);
  assert.equal((await call(renewed, "incoming")).membership.id, 1);
  await call(renewed, "tutor", { text: "hello" }, 403);
  await call(renewed, "lantern/start", {}, 403);
  await call(renewed, "rooms", { type: "match" }, 403);
});
test("Promo cap reservation, expiry, plan edits and disabled checkout", async (t) => {
  const { call, reg, staff, advance } = suite(t, null, merchant),
    admin = await staff(),
    a = await reg("promoone"),
    b = await reg("promotwo");
  const pack = (await call(admin, "admin/payments")).plans[1];
  await call(admin, "admin/payments/plan", { ...pack, price: 10000 });
  await call(admin, "admin/payments/promo", {
    code: "HELLO",
    percent: 25,
    cap: 1,
    active: true,
    expires: Date.parse("2027-01-01"),
  });
  const deal = { code: "hello", months: 1, pack: 2, amount: 7500 };
  const o = await call(a, "membership/order", deal);
  await call(b, "membership/order", deal, 409);
  advance(31 * 60000);
  await call(a, "membership/receipt", { id: o.id, utr: "123456789123" }, 409);
  const next = await call(b, "membership/order", deal);
  await call(b, "membership/receipt", { id: next.id, cancel: true });
  await call(a, "membership/order", deal);
  const other = suite(t);
  await other.call(await other.reg("disabled"), "membership/order", deal, 409);
});

test("Studio pause preserves membership restrictions and allows resuming checkout", async (t) => {
  const { call, reg, staff } = suite(t, null, merchant),
    a = await reg("pausedbuyer"),
    admin = await staff();
  const deal = { pack: 2, months: 1, amount: 14900 };
  await call(a, "admin/payments/pause", { paused: true }, 403);
  await call(admin, "admin/payments/pause", { paused: true });
  await call(a, "membership/order", deal, 409);
  await call(a, "scene", { route: "Lost luggage" }, 403);
  await call(admin, "admin/payments/pause", { paused: false });
  await call(a, "membership/order", deal);
});

test("Free accounts can review upgrades while collection is offline and cannot start paid modules", async (t) => {
  const { call, reg } = suite(t, null, { BILLING_ENABLED: "false" });
  const a = await reg("freebuyer");
  const membership = (await call(a, "me")).membership;
  assert.equal(membership.id, 1);
  assert(!Object.values(membership.features).some(Boolean));
  const offer = { pack: 2, months: 3, amount: 40230 };
  const quote = await call(a, "membership/quote", offer);
  assert.equal(quote.amount, 40230);
  assert.equal(quote.accepting, false);
  assert.equal(quote.ends, Date.parse("2026-09-01T08:00:00Z"));
  await call(a, "membership/order", offer, 409);
  for (const path of [
    "practice",
    "scene",
    "tutor",
    "lantern/start",
    "lantern/pick",
    "quiz",
    "rooms",
  ])
    await call(a, path, { mode: "arcade", type: "match" }, 403);
  await call(a, "quiz", { mode: "daily" });
});

test("Studio setup validates merchant, requires fresh admin credentials and controls UPI orders", async (t) => {
  const { reg, staff, call } = suite(t, null, { BILLING_ENABLED: "false" });
  const a = await reg("shopbuyer"),
    admin = await staff(),
    path = "admin/payments/setup";
  const setup = {
    vpa: "demo@bank",
    mc: "8299",
    payee: "Demo Shop",
    enabled: true,
    confirmed: true,
    password: env.ADMIN_PASSWORD,
    version: 0,
  };
  await call(a, path, setup, 403);
  await call(admin, path, { ...setup, password: "wrong" }, 403);
  await call(admin, path, { ...setup, mc: "829" }, 400);
  await call(admin, path, { ...setup, confirmed: false }, 400);
  await call(admin, path, setup);
  const status = await call(admin, "admin/payments");
  assert(status.accepting);
  assert.equal(status.setup.version, 1);
  assert(!JSON.stringify(status).includes(env.ADMIN_PASSWORD));
  const order = await call(a, "membership/order", {
    pack: 2,
    months: 1,
    amount: 14900,
  });
  assert.equal(new URL(order.uri).searchParams.get("pa"), setup.vpa);
  await call(admin, path, { ...setup, vpa: "other@bank", version: 1 }, 409);
  await call(admin, path, { ...setup, enabled: false, version: 1 });
  assert.equal((await call(a, "membership")).current.accepting, false);
});
test("Razorpay test orders, signed webhook, reconciled access and isolation", async (t) => {
  let remote = "order_mock123";
  const key = "rzp_test_example",
    secret = randomBytes(18).toString("hex"),
    webhook = randomBytes(20).toString("hex");
  let payment = {
    order_id: remote,
    id: "pay_abc",
    currency: "INR",
    amount: 14900,
    status: "authorized",
    captured: false,
  };
  const gateway = async (url, o) => {
    assert.equal(
      o.headers.Authorization,
      "Basic " + Buffer.from(key + ":" + secret).toString("base64"),
    );
    if (url.endsWith("orders?count=1")) return Response.json({ items: [] });
    if (url.endsWith("/orders"))
      return Response.json({ ...JSON.parse(o.body), id: remote });
    assert(url.endsWith("/orders/" + remote + "/payments"));
    return Response.json({ items: [payment] });
  };
  const { call, api, staff, reg, db } = suite(
      t,
      null,
      { BILLING_ENABLED: "false" },
      gateway,
    ),
    admin = await staff(),
    a = await reg("tester1"),
    b = await reg("other1");
  const setup = {
      action: "connect",
      key,
      secret,
      webhook,
      password: env.ADMIN_PASSWORD,
      username: "tester1",
    },
    route = "admin/payments/razorpay";
  await call(a, route, setup, 403);
  await call(admin, route, { ...setup, key: "rzp_live_invalid" }, 400);
  await call(admin, route, setup);
  const config = await call(admin, "admin/payments");
  assert.equal(config.razorpay.username, "tester1");
  assert(!JSON.stringify(config).includes(secret));
  assert(
    !db
      .prepare("select sealed from rzp_test_config")
      .get()
      .sealed.includes(secret),
  );
  const offer = { pack: 2, amount: 14900, months: 1, sandbox: true };
  await call(b, "membership/order", offer, 409);
  await call(a, "membership/order", { ...offer, amount: 1 }, 409);
  const order = await call(a, "membership/order", offer),
    id = order.id;
  assert(order.sandbox);
  const html = await api.get("/checkout/" + id).expect(200);
  assert(html.text.includes(remote) && !html.text.includes(secret));
  const status = "membership/razorpay/status";
  await call(b, status, { id }, 404);
  assert.equal((await call(a, status, { id })).status, "pending");
  const send = (event, signed = true) => {
    const raw = JSON.stringify(
      { event, payload: { payment: { entity: payment } } },
      null,
      2,
    );
    return api
      .post("/api/webhooks/razorpay")
      .set("Content-Type", "application/json")
      .set(
        "x-razorpay-signature",
        createHmac("sha256", signed ? webhook : "bad")
          .update(raw)
          .digest("hex"),
      )
      .send(raw);
  };
  await send("payment.captured", false).expect(401);
  await send("payment.failed").expect(200);
  payment = { ...payment, status: "captured", captured: true, amount: 5 };
  await send("payment.captured").expect(409);
  await call(a, "scene", { route: "Lost luggage" }, 403);
  payment.amount = 14900;
  await send("payment.captured").expect(200);
  const first = (await call(a, "membership")).current;
  assert.equal(first.id, 2);
  await send("payment.captured").expect(200);
  await send("order.paid").expect(200);
  assert.equal((await call(a, status, { id })).status, "simulated");
  assert.equal((await call(a, "membership")).current.expires, first.expires);
  await call(a, "scene", { route: "Lost luggage" });
  await call(b, "scene", { route: "Lost luggage" }, 403);
  assert.equal((await call(admin, "admin/payments")).totals.gross, 0);
  remote = "order_mock456";
  payment = { ...payment, id: "pay_second", order_id: remote };
  const renewal = await call(a, "membership/order", offer);
  const body = { id: renewal.id };
  const checks = await Promise.all([
    call(a, status, body),
    call(a, status, body),
  ]);
  assert(checks.every((c) => c.status === "simulated"));
  assert.equal(
    (await call(a, "membership")).current.expires,
    Date.parse("2026-08-01T08:00:00Z"),
  );
  await call(admin, route, {
    action: "disconnect",
    password: env.ADMIN_PASSWORD,
  });
  assert.equal((await call(a, "membership")).current.id, 1);
});

test("full free access freezes only active plans, blocks checkout and restores restrictions", async (t) => {
  const { call, reg, staff, advance, db } = suite(t, null, merchant);
  const admin = await staff(), buyer = await reg("freebuyer"), basic = await reg("freebasic");
  const route = "admin/payments/free-access";
  const at = Date.parse("2026-06-01T08:00:00Z"), day = 86400000;
  const insert = db.prepare("INSERT INTO subscriptions SELECT id,2,? FROM users WHERE username=?");
  insert.run(at + 10000, "freebuyer");
  insert.run(at, "freebasic");
  await call(basic, route, { enabled: true }, 403);
  await call(admin, route, { enabled: true });
  advance(day);
  await call(admin, route, { enabled: true });
  assert.equal((await call(admin, "admin/payments")).totals.members, 1);
  const state = await call(basic, "membership");
  assert.equal(state.current.fullFree, true);
  assert.equal(state.current.accepting, false);
  assert.equal(state.current.expires, null);
  assert.deepEqual(state.plans, []);
  assert(Object.values(state.current.features).every(Boolean));
  const offer = { pack: 2, months: 1, amount: 14900 };
  for (const path of ["quote", "order", "receipt"]) {
    await call(basic, "membership/" + path, offer, 409);
  }
  const newcomer = await reg("freenewcomer");
  assert.equal((await call(newcomer,"incoming")).membership.fullFree, true);
  await call(admin, route, { enabled: false });
  advance(1000);
  await call(admin, route, { enabled: false });
  const restored = (await call(buyer, "incoming")).membership;
  assert.equal(restored.id, 2);
  assert.equal(restored.expires, at + day + 10000);
  assert.equal((await call(basic, "me")).membership.id, 1);
  await call(newcomer, "scene", { route: "Lost luggage" }, 403);
  await call(newcomer, "membership/order", offer);
  advance(10000);
  assert.equal((await call(buyer, "incoming")).membership.id, 1);
});
