import { billing } from "./billing.js";
import { awards } from "./certificates.js";
import { arcadeBank } from "./arcade.js";
import { voyage, games } from "./voyage.js";
import { notifications } from "./notifications.js";
import { curriculum } from "./lessons.js";
import { PNG } from "pngjs";
import { royale } from "./royale.js";
import { stories } from "./stories.js";
import express from "express";
import { rateLimit } from "express-rate-limit";
import helmet from "helmet";
import cors from "cors";
import { createHash, randomBytes, randomInt } from "node:crypto";
import { readFile } from "node:fs/promises";
import { mkdirSync, existsSync } from "node:fs";
import { fileURLToPath, pathToFileURL } from "node:url";
import { resolve } from "node:path";
import { z } from "zod";
import { open, password, verify } from "./db.js";
import { makeAI, keyStore, check, matches } from "./ai.js";

const level = z.enum(["N5", "N4", "N3", "N2", "N1"]),
  short = z.string().trim().min(1).max(60),
  id = z.number().int().positive();
const role = z.enum(["student", "editor", "admin"]),
  lang = z.enum(["Both", "Tamil", "English"]);
const profile = z.object({
  name: short,
  level,
  target: level,
  lang,
  zone: short.optional(),
  avatar: z.number().int().min(0).max(11).optional(),
  photo: z
    .string()
    .max(150000)
    .transform((value, ctx) => {
      try {
        const bytes = Buffer.from(value, "base64");
        if (
          bytes.readUInt32BE(16) === 160 &&
          bytes.readUInt32BE(20) === 160 &&
          bytes.toString("ascii", 12, 16) === "IHDR"
        ) {
          const img = PNG.sync.read(bytes);
          if (img.width === 160 && img.height === 160)
            return PNG.sync.write(img).toString("base64");
        }
      } catch {}
      ctx.addIssue({ code: "custom", message: "Invalid portrait." });
      return z.NEVER;
    })
    .nullish(),
});
const credentials = z.object({
  username: z
    .string()
    .trim()
    .regex(/^[a-zA-Z0-9_]{3,24}$/),
  password: z.string().min(8).max(120),
});
const email = z.string().trim().max(254).email().toLowerCase();
const content = z.object({
  id: id.optional(),
  level,
  unit: short,
  kind: z.enum(["word", "grammar"]),
  jp: short,
  kana: z.string().trim().min(1).max(200),
  en: z.string().trim().min(1).max(500),
  ta: z.string().trim().max(500),
  example: z.string().max(300).default(""),
  exampleEn: z.string().max(300).default(""),
  exampleTa: z.string().max(300).default(""),
  active: z.boolean().default(true),
});
const publicFields =
  "id,username,name,role,active,level,target,lang,zone,xp,avatar,aiAccess";
const sha = (s) => createHash("sha256").update(s).digest("hex");
const addDays = (date, n) =>
  new Date(Date.parse(date) + 86400000 * n).toISOString().slice(0, 10);
const json = JSON.stringify;
function shuffle(a) {
  a = [...a];
  for (let i = a.length - 1; i > 0; i--) {
    let j = randomInt(i + 1);
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

function questions(list, pool) {
  return list.map((item) => {
    const options = [item];
    for (const y of shuffle(pool)) {
      if (
        y.kind !== item.kind ||
        (item.kind === "kanji" && options.some((o) => o.kana === y.kana)) ||
        options.some(
          (x) =>
            x.id === y.id ||
            x.jp === y.jp ||
            x.en === y.en ||
            (x.ta && x.ta === y.ta),
        )
      )
        continue;
      options.push(y);
      if (options.length === 4) break;
    }
    check(
      options.length > 1,
      "Publish at least two distinct items of this kind to create a test.",
    );
    return { item, options: shuffle(options) };
  });
}
function prompt(q, reverse = false) {
  const { item: x, options } = q,
    grammar = x.kind === "grammar";
  if (q.custom)
    return {
      custom: true,
      jp: q.custom,
      grammar: true,
      example: "",
      options: q.options,
    };
  if (x.kind === "kanji")
    return {
      kanji: true,
      jp: x.jp,
      options: options.map(({ id, kana }) => ({ id, jp: kana })),
    };
  if (reverse)
    return {
      en: x.en,
      ta: x.ta,
      reverse: true,
      grammar,
      options: options.map(({ id, jp, kana }) => ({ id, jp, kana })),
    };
  return {
    jp: x.jp,
    kana: x.kana,
    grammar,
    example: x.example,
    options: options.map(({ id, en, ta }) => ({ id, en, ta })),
  };
}
function validated(b) {
  if (b.level < b.target) [b.level, b.target] = [b.target, b.level];
  if (b.zone)
    try {
      new Intl.DateTimeFormat("en", { timeZone: b.zone });
    } catch {
      check(
        false,
        "Unknown time zone. Use Asia/Kolkata or another IANA time zone.",
      );
    }
  return b;
}

export function createApp({
  env = process.env,
  path,
  request,
  sendPush,
  now = () => Date.now(),
} = {}) {
  check(
    env.APP_SECRET?.length >= 32,
    "Set APP_SECRET to a persistent random secret of 32+ characters.",
  );
  const dir = resolve(env.DATA_DIR || "store");
  if (!path) mkdirSync(dir, { recursive: true });
  const { db, all, one, run } = open(path || resolve(dir, "bengo.sqlite"));
  const app = express(),
    vault = keyStore(env.APP_SECRET);
  app.locals.db = db;
  db.exec(`
CREATE TABLE IF NOT EXISTS portraits(uid INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE, ref TEXT UNIQUE, image TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS hints(cid INTEGER REFERENCES content(id) ON DELETE CASCADE,uid INTEGER REFERENCES users(id) ON DELETE CASCADE, body TEXT NOT NULL, shared INTEGER NOT NULL DEFAULT 0,PRIMARY KEY(cid,uid));`);
  function savePhoto(uid, photo) {
    if (photo === null) run("DELETE FROM portraits WHERE uid=?", uid);
    else if (photo)
      run(
        "INSERT OR REPLACE INTO portraits VALUES(?,?,?)",
        uid,
        randomBytes(16).toString("hex"),
        photo,
      );
  }
  if (!one("SELECT id FROM users WHERE role='admin'")) {
    const u = credentials.parse({
      username: env.ADMIN_USER || "admin",
      password: env.ADMIN_PASSWORD,
    });
    check(
      u.password.length >= 14,
      "Set a strong ADMIN_PASSWORD of at least 14 characters on first boot.",
    );
    run(
      "INSERT INTO users(username,hash,name,role) VALUES(?,?,?,'admin')",
      u.username,
      password(u.password),
      "Administrator",
    );
  }
  const providerName = z.enum(["openai", "groq", "gemini", "anthropic"]);
  if (
    !one("SELECT 1 FROM pragma_table_info('settings') WHERE name='provider'")
  ) {
    db.exec(
      "BEGIN IMMEDIATE;ALTER TABLE settings ADD COLUMN provider TEXT NOT NULL DEFAULT 'openai'; ALTER TABLE settings ADD COLUMN groqSecret TEXT NOT NULL DEFAULT '';COMMIT;",
    );
  }
  const columns = {
    openai: "secret",
    groq: "groqSecret",
    gemini: "geminiSecret",
    anthropic: "anthropicSecret",
  };
  if (
    !one(
      "SELECT 1 FROM pragma_table_info('settings') WHERE name='geminiSecret'",
    )
  )
    db.exec(
      "BEGIN IMMEDIATE; ALTER TABLE settings ADD COLUMN geminiSecret TEXT DEFAULT '';ALTER TABLE settings ADD COLUMN anthropicSecret TEXT DEFAULT '';ALTER TABLE settings ADD COLUMN voiceProvider TEXT DEFAULT 'openai';COMMIT;",
    );
  const config = (override) => {
    const x = one("SELECT * FROM settings WHERE id=1");
    const provider = override ?? x.provider;
    return {
      model: x.model,
      speech: x.speech,
      provider,
      voiceProvider: x.voiceProvider,
      key:
        vault.open(x[columns[provider]]) ||
        env[provider.toUpperCase() + "_API_KEY"] ||
        "",
    };
  };
  const awardsService = awards({ db, one, all, run, now, app });
  const ai = makeAI(config, request);
  // Only selected curriculum data goes to the model, never account identifiers or friend messages.
  function lessonMemory(u) {
    const pick = (kind, condition, order, n) =>
      all(
        "SELECT c.jp,c.kana,c.en,c.unit,c.kind FROM content c LEFT JOIN learning l ON l.cid=c.id AND l.uid=? WHERE c.active AND c.level=? AND c.kind=? AND " +
          condition +
          " ORDER BY " +
          order +
          " LIMIT ?",
        u.id,
        u.level,
        kind,
        n,
      );
    const byKind = (kind) => ({
      review: pick(
        kind,
        "l.misses>0 AND l.stage<3",
        "l.stage,l.misses DESC,l.due",
        4,
      ),
      learned: pick(
        kind,
        "l.studied=1",
        "coalesce(l.last,l.due) DESC,random()",
        4,
      ),
      fresh: pick(kind, "l.cid IS NULL", "c.bank,random()", 2),
    });
    return { words: byKind("word"), grammar: byKind("grammar") };
  }
  function pastTitles(group) {
    const titles = new Set();
    for (const p of group) {
      const recent = all(
        "SELECT json_extract(r.data,'$.title') title FROM members m JOIN rooms r ON m.room=r.id WHERE m.uid=? AND m.joined=1 AND r.type='story' AND json_extract(r.data,'$.title') IS NOT NULL ORDER BY r.id DESC LIMIT 16",
        p.uid,
      );
      for (const row of recent) titles.add(row.title);
    }
    return [...titles];
  }
  const day = (u) =>
    new Intl.DateTimeFormat("sv-SE", { timeZone: u.zone }).format(
      new Date(now()),
    );
  const user = (uid) =>
    one(
      "SELECT " +
        publicFields +
        ",dob,coach,interests,frame,(SELECT ref FROM portraits WHERE uid=users.id) portrait FROM users WHERE id=?",
      uid,
    );
  const connected = (a, b) =>
    one(
      "SELECT 1 FROM friends WHERE state='accepted' AND ((sender=? AND receiver=?) OR (sender=? AND receiver=?))",
      a,
      b,
      b,
      a,
    );
  const words = (u) =>
    all(
      "SELECT * FROM content WHERE active AND kind='word' AND bank=0 AND level=? ORDER BY position,id",
      u.level,
    );
  function credit(u, xp) {
    run("UPDATE users SET xp=xp+? WHERE id=?", xp, u.id);
  }
  function revise(u, cid, ok, pass = false) {
    const d = day(u);
    const old = one("SELECT * FROM learning WHERE uid=? AND cid=?", u.id, cid);
    const stage = ok
      ? Math.min(5, (old?.stage || 0) + (old?.last === d ? 0 : 1))
      : 0;
    const due = addDays(d, [1, 1, 3, 7, 14, 30][stage]);
    run(
      "INSERT INTO learning(uid,cid,stage,due,misses,last,passed) VALUES(?,?,?,?,?,?,?) ON CONFLICT(uid,cid) DO UPDATE SET stage=excluded.stage,due=excluded.due,misses=excluded.misses,last=excluded.last,passed=excluded.passed",
      u.id,
      cid,
      stage,
      due,
      (old?.misses || 0) + (ok ? 0 : 1),
      d,
      Number(old?.passed || pass),
    );
    run(
      "UPDATE learning SET weak=? WHERE uid=? AND cid=?",
      Number(!ok),
      u.id,
      cid,
    );
  }

  const fields =
    "SELECT c.*,l.due,l.stage,l.misses,coalesce(l.studied,0) studied FROM content c LEFT JOIN learning l ON l.cid=c.id AND l.uid=? WHERE c.active AND c.level=? ";
  function cards(u, bank = 0, unit = null) {
    return all(
      fields +
        "AND c.bank=? " +
        (unit === null ? "" : "AND c.unit=? ") +
        "ORDER BY c.position,c.id",
      u.id,
      u.level,
      bank,
      ...(unit === null ? [] : [unit]),
    );
  }
  const lessons = curriculum({ db, all, one, run, atomic, shuffle });
  const dueRows = (u, d) =>
    all(
      "SELECT c.*,l.due,l.stage,l.misses,l.studied FROM learning l JOIN content c ON c.id=l.cid WHERE l.uid=? AND l.due<=? AND c.active ORDER BY l.due ASC,l.misses DESC LIMIT 100",
      u.id,
      d,
    );
  function getSet(u, item) {
    const set = lessons.locate(u, item);
    return {
      set,
      rows: all(
        fields + "AND c.lesson=? ORDER BY c.position,c.id",
        u.id,
        set.level,
        set.lesson,
      ),
    };
  }
  const relay = stories({
    db,
    all,
    one,
    run,
    now,
    connected,
    questions,
    id,
    atomic,
    addDays,
  });
  const formatters = new Map();
  function midnight(u, d) {
    if (!formatters.has(u.zone))
      formatters.set(
        u.zone,
        new Intl.DateTimeFormat("sv-SE", { timeZone: u.zone }),
      );
    const f = formatters.get(u.zone);
    let low = Math.floor(now() / 1000),
      high = low + 108000;
    while (high - low > 1) {
      const mid = Math.floor((low + high) / 2);
      if (f.format(new Date(mid * 1000)) === d) low = mid;
      else high = mid;
    }
    return high * 1000;
  }
  function state(u) {
    const d = day(u),
      days = new Set(
        all(
          "SELECT day FROM test_days WHERE uid=? ORDER BY day DESC",
          u.id,
        ).map((x) => x.day),
      );
    let streak = 0,
      start = days.has(d) ? d : addDays(d, -1);
    while (days.has(addDays(start, -streak))) streak++;
    const content = cards(u),
      allSets = lessons.path(u, true),
      path = allSets.filter((s) => !s.supplement),
      sets = path.filter((s) => !s.bank && !s.locked);
    const started = allSets.filter(
      (s) =>
        s.bank &&
        !s.locked &&
        s.status !== "claimed" &&
        (s.learned || s.status !== "learn"),
    );
    const due = dueRows(u, d);
    const membership = commerce.current(u);
    return {
      membership,
      ...awardsService.summary(u.id),
      voyage: journey.board(u, path),
      pendingBattles: all(
        "SELECT room,xp,detail,claimed FROM battle_rewards WHERE uid=? AND claimed=0 ORDER BY room DESC",
        u.id,
      ),
      incoming: incoming(u),
      unread: alerts.unread(u.id),
      lastAlert: alerts.latest(u.id)?.id ?? 0,
      user: { ...user(u.id), role: "student" },
      victories: one("SELECT wins,streak FROM victories WHERE uid=?", u.id) || {
        wins: 0,
        streak: 0,
      },
      today: d,
      protectedToday: days.has(d),
      resetsAt: midnight(u, d),
      serverTime: now(),
      replay:
        one(
          "SELECT id,json_extract(items,'$[0].item.unit') title FROM quizzes WHERE uid=? AND mode='checkpoint' AND done=1 ORDER BY id DESC LIMIT 1",
          u.id,
        ) || null,
      streak,
      sets,
      path,
      started,
      due,
      resume: sets.some((x) => x.status === "resume"),
      ai:
        !!u.aiAccess &&
        !!config().key &&
        (!membership.enabled || membership.features.yuki),
      content,
      dailyDone: !!one(
        "SELECT 1 FROM quizzes WHERE uid=? AND mode='daily' AND day=? AND done",
        u.id,
        d,
      ),
    };
  }
  function incoming(u) {
    return one(
      "SELECT count(*) n FROM friends f JOIN users s ON s.id=f.sender WHERE f.receiver=? AND f.state='pending' AND s.active",
      u.id,
    ).n;
  }
  function social(u) {
    const people = all(
      "SELECT u.id,u.name,u.level,CASE WHEN f.state='accepted' THEN u.xp END xp,u.username,u.avatar,u.frame,(SELECT ref FROM portraits WHERE uid=u.id) portrait,f.state,f.sender FROM friends f JOIN users u ON u.id=CASE WHEN sender=? THEN receiver ELSE sender END WHERE (sender=? OR receiver=?) AND u.active AND state!='blocked' ORDER BY xp DESC,u.name COLLATE NOCASE,u.id",
      u.id,
      u.id,
      u.id,
    );
    const rooms = all(
      "SELECT r.id,r.scene,r.type,r.state,r.owner,m.joined FROM rooms r JOIN members m ON m.room=r.id WHERE m.uid=? AND (SELECT count(*) FROM members WHERE room=r.id)>1 AND r.state!='closed' ORDER BY r.state='done',r.id DESC LIMIT 25",
      u.id,
    );
    return {
      incoming: incoming(u),
      stories: relay.feed(u, people),
      people,
      rooms,
    };
  }
  function member(u, rid, allowInvite = false) {
    const r = one(
      "SELECT r.*,m.joined,m.seat FROM rooms r JOIN members m ON r.id=m.room WHERE r.id=? AND m.uid=?",
      rid,
      u.id,
    );
    check(r && (allowInvite || r.joined), "Room unavailable.", 403);
    if (!allowInvite) commerce.gateRoom(u, r.type);
    return r;
  }
  const seats = (rid) =>
    all(
      "SELECT m.uid,m.joined,m.seat,u.name,u.username,u.level,u.avatar,(SELECT ref FROM portraits WHERE uid=u.id) portrait FROM members m JOIN users u ON u.id=m.uid WHERE m.room=? ORDER BY m.seat",
      rid,
    );
  const bank = arcadeBank({ db, one, all, run, shuffle, atomic, ai });
  const battle = royale({
    challenges: (...args) => journey.challenges(...args),
    bank,
    all,
    one,
    run,
    now,
    atomic,
    shuffle,
    user,
    day,
    onFinish: (u) => journey.log(u, "task", "play"),
    revise,
  });
  app.locals.advanceRoyales = battle.sweep;
  function room(u, rid) {
    const r = member(u, rid),
      data = JSON.parse(r.data),
      people = seats(rid);
    const view = {
      id: rid,
      owner: r.owner,
      scene: r.scene,
      type: r.type,
      state: r.state,
      turn: r.turn,
      seat: r.seat,
      people,
    };
    if (Object.hasOwn(games, r.type)) return journey.view(r, view, u);
    if (r.type === "royale") return battle.view(r, view, u.id);
    if (!["playing", "done"].includes(r.state)) return view;
    if (r.type === "story") {
      const current = data.lines[r.turn];
      return {
        ...view,
        title: data.title,
        roles: data.roles,
        total: data.lines.length,
        history: data.lines.slice(0, r.turn),
        speaker: current?.speaker,
        current:
          current?.speaker === r.seat
            ? { jp: current.jp, kana: current.kana }
            : null,
      };
    }
    const answers = all("SELECT * FROM answers WHERE room=?", rid);
    const q = data.items[r.turn];
    return {
      ...view,
      total: data.items.length,
      people: people.map((p) => ({
        ...p,
        score:
          answers.filter((a) => a.uid === p.uid && a.correct && a.turn < r.turn)
            .length * 100,
      })),
      question: q ? prompt(q) : null,
      locked: answers.some((a) => a.uid === u.id && a.turn === r.turn),
      history: data.items.slice(0, r.turn).map(({ item }, i) => ({
        ...item,
        correct:
          answers.find((a) => a.uid === u.id && a.turn === i)?.correct === 1,
      })),
    };
  }
  function quizView(q) {
    const items = JSON.parse(q.items),
      answers = JSON.parse(q.answers);
    return {
      id: q.id,
      mode: q.mode,
      setTitle: q.setKey
        ? (one(
            "SELECT title FROM lessons WHERE id=?",
            items[0].item.lesson ?? null,
          )?.title ?? items[0].item.unit)
        : null,
      reward:
        q.setKey && q.done ? 10 + answers.filter((a) => a.correct).length : 0,
      gameXP: q.mode === "arcade" && q.done ? 10 : 0,
      claimed: !!q.claimed,
      total: items.length,
      index: answers.length,
      question: items[answers.length]
        ? prompt(
            items[answers.length],
            (q.mode === "retry" &&
              items[answers.length].item.kind !== "grammar") ||
              (["arcade", "review", "checkpoint", "daily", "retest"].includes(
                q.mode,
              ) &&
                answers.length % 2 === 1),
          )
        : null,
      answers,
    };
  }
  app.use(
    helmet({
      contentSecurityPolicy: {
        directives: {
          "script-src": ["'self'", "'wasm-unsafe-eval'"],
          "connect-src": ["'self'", "blob:"],
          "img-src": ["'self'", "blob:", "data:"],
          "worker-src": ["'self'", "blob:"],
          "frame-src": ["'self'", "blob:"],
        },
      },
    }),
  );
  if (env.WEB_ORIGIN) app.use(cors({ origin: env.WEB_ORIGIN }));
  app.use(express.static(fileURLToPath(new URL("./public/", import.meta.url))));
  const web = env.WEB_DIR || "../app/build/web";
  if (existsSync(web)) app.use("/learn", express.static(web));
  app.get("/favicon.ico", (_, res) => res.status(204).end());
  app.get("/health", (_, res) => res.json({ ok: true }));
  const commerce = billing({
    db,
    one,
    all,
    run,
    atomic,
    now,
    credit,
    env,
    verify,
    request,
    vault,
  });
  commerce.mount(app);
  app.use("/api/admin/certifications", express.json({ limit: "8mb" }));
  app.use("/api", express.json({ limit: "1200kb" }), (req, res, next) => {
    res.set("Cache-Control", "no-store");
    next();
  });
  const route = (method, url, fn) =>
    app[method]("/api/" + url, async (req, res) =>
      res.json(await fn(req.user, req.body || {}, req)),
    );
  const post = (url, fn) => route("post", url, fn),
    get = (url, fn) => route("get", url, fn);
  app.use(
    ["/api/login", "/api/studio/login", "/api/register", "/api/check-email"],
    rateLimit({
      windowMs: 60000,
      limit: 35,
      message: { error: "Too many sign-in attempts." },
    }),
  );
  function session(u, studio = false) {
    const token = randomBytes(32).toString("hex");
    run("DELETE FROM sessions WHERE expires<?", now());
    run(
      "INSERT INTO sessions(token,uid,expires,studio) VALUES(?,?,?,?)",
      sha(token),
      u.id,
      now() + 86400000 * 14,
      Number(studio),
    );
    return {
      user: { ...user(u.id), role: studio ? u.role : "student" },
      token,
    };
  }
  const duplicateEmail = "This email is already registered. Sign in instead.";
  function checkEmail(address) {
    check(
      !one("SELECT 1 FROM users WHERE email=?", address),
      duplicateEmail,
      409,
    );
  }
  post("check-email", (_, body) => {
    checkEmail(email.parse(body.email));
    return { available: true };
  });
  post("register", (_, body) => {
    const c = credentials
        .extend({ email, confirmPassword: z.string().max(120) })
        .parse({
          ...body,
          username: body.username ?? "sora_" + randomBytes(4).toString("hex"),
        }),
      b = validated(profile.parse(body));
    check(c.password === c.confirmPassword, "Passwords must match.");
    checkEmail(c.email);
    check(
      !one("SELECT 1 FROM users WHERE username=?", c.username),
      "This username is taken. Choose another.",
      409,
    );
    const dob = body.dob == null ? null : z.iso.date().parse(body.dob);
    check(
      !dob ||
        (dob >= "1900-01-01" && dob <= day({ zone: b.zone || "Asia/Kolkata" })),
      "Check birth date.",
    );
    const result = run(
      "INSERT INTO users(username,hash,name,level,target,lang,zone,email,avatar,dob) VALUES(?,?,?,?,?,?,?,?,?,?)",
      c.username,
      password(c.password),
      b.name,
      b.level,
      b.target,
      b.lang,
      b.zone || "Asia/Kolkata",
      c.email,
      b.avatar ?? 0,
      dob,
    );
    savePhoto(result.lastInsertRowid, b.photo);
    return session(user(result.lastInsertRowid));
  });
  function login(body, studio) {
    const b = credentials
        .extend({ username: z.union([credentials.shape.username, email]) })
        .parse({ ...body, username: body.email ?? body.username }),
      u = b.username.includes("@")
        ? one("SELECT * FROM users WHERE email=?", b.username)
        : one(
            "SELECT * FROM users WHERE username=? AND (email IS NULL OR ?)",
            b.username,
            Number(studio),
          );
    check(
      u?.active && verify(b.password, u.hash),
      "Check your email and password.",
      401,
    );
    if (studio)
      check(
        ["admin", "editor"].includes(u.role),
        "A staff account is required.",
        403,
      );
    return session(u, studio);
  }
  post("login", (_, body) => login(body, false));
  post("studio/login", (_, body) => login(body, true));
  app.use("/api", (req, res, next) => {
    const token = sha(
      (req.headers.authorization || "").replace(/^Bearer /, ""),
    );
    const s = one(
      "SELECT uid,studio FROM sessions WHERE token=? AND expires>?",
      token,
      now(),
    );
    const u = s && user(s.uid);
    check(u?.active, "Please sign in again.", 401);
    if (!s.studio) u.role = "student";
    req.user = u;
    req.token = token;
    next();
  });
  post("logout", (_, b, r) => {
    run("DELETE FROM sessions WHERE token=?", r.token);
    return { ok: true };
  });
  app.use(
    ["/api/membership", "/api/admin/payments"],
    rateLimit({
      windowMs: 60000,
      limit: 60,
      keyGenerator: (r) => String(r.user.id),
      message: { error: "Please wait a minute and try again." },
    }),
  );
  commerce.learner(get, post);
  app.use(["/api/practice", "/api/lantern"], (req, res, next) => {
    commerce.requireFeature(req.user, "arcade");
    next();
  });
  app.use("/api/scene", (req, res, next) => {
    commerce.requireFeature(req.user, "scenes");
    next();
  });
  app.use("/api/tutor", (req, res, next) => {
    commerce.requireFeature(req.user, "yuki");
    next();
  });
  const alerts = notifications({
    db,
    all,
    one,
    run,
    now,
    day,
    addDays,
    env,
    get,
    post,
    vault,
    send: sendPush,
  });
  app.locals.remind = alerts.remind;
  const journey = voyage({
    bank,
    one,
    all,
    run,
    day,
    addDays,
    now,
    shuffle,
    lessons,
    questions,
    credit,
    revise,
    user,
    atomic,
    member,
    seats,
    room,
    post,
    get,
  });
  awardsService.learner(post);
  get("me", (u) => state(u));
  post("profile", (u, body) => {
    const b = validated(profile.parse(body));
    run(
      "UPDATE users SET name=?,level=?,target=?,lang=?,zone=?,avatar=? WHERE id=?",
      b.name,
      b.level,
      b.target,
      b.lang,
      b.zone || u.zone,
      b.avatar ?? u.avatar,
      u.id,
    );
    savePhoto(u.id, b.photo);
    return state(user(u.id));
  });

  get("bank", (u, b, r) => {
    const selectedLevel = level.parse(r.query.level ?? u.level);
    check(
      selectedLevel >= u.target && selectedLevel <= u.level,
      "Level outside study plan.",
    );
    const rows = all(
      "SELECT c.id,c.level,c.kind,c.bank,c.unit,c.jp,c.kana,c.en,c.ta,l.studied FROM content c LEFT JOIN learning l ON l.cid=c.id AND l.uid=? WHERE c.active=1 AND c.bank=1 AND c.level=? ORDER BY c.position,c.id",
      u.id,
      selectedLevel,
    );
    const query = String(r.query.q || "")
      .trim()
      .toLowerCase();
    const page = Math.max(0, Number.parseInt(r.query.page) || 0);
    const hits = new Map(
      rows
        .filter(
          (x) =>
            !query ||
            [x.jp, x.kana, x.en, x.ta].some((s) =>
              s.toLowerCase().includes(query),
            ),
        )
        .map((x) => [x.id, x.jp]),
    );
    const list = lessons
      .path(u, true)
      .filter((s) => s.ids.some((id) => hits.has(id)));
    return {
      level: selectedLevel,
      total: rows.length,
      count: list.length,
      page,
      sets: list.slice(page * 12, page * 12 + 12).map((s) => ({
        ...s,
        preview: s.ids
          .filter((id) => hits.has(id))
          .slice(0, 3)
          .map((id) => hits.get(id))
          .join("  "),
      })),
    };
  });

  get("portrait/:ref", (u, b, r) => {
    const row = one(
      "SELECT uid,image FROM portraits JOIN users ON users.id=portraits.uid WHERE ref=? AND users.active",
      r.params.ref,
    );
    check(
      row &&
        (row.uid === u.id ||
          connected(u.id, row.uid) ||
          one(
            "SELECT 1 FROM members a JOIN members b ON a.room=b.room JOIN rooms r ON r.id=a.room WHERE a.uid=? AND b.uid=? AND a.joined AND b.joined AND r.state!='closed' AND NOT EXISTS (SELECT 1 FROM friends WHERE state='blocked' AND ((sender=a.uid AND receiver=b.uid) OR (sender=b.uid AND receiver=a.uid)))",
            u.id,
            row.uid,
          )),
      "Portrait unavailable.",
      403,
    );
    return { image: row.image };
  });
  function notes(uid, cid) {
    const mine = one(
      "SELECT body,shared FROM hints WHERE cid=? AND uid=?",
      cid,
      uid,
    );
    const friends = all(
      `SELECT u.id,u.name,u.username,u.avatar,p.ref portrait,h.body FROM hints h JOIN users u ON u.id=h.uid LEFT JOIN portraits p ON p.uid=u.id
 WHERE h.cid=? AND h.shared AND u.active AND EXISTS (SELECT 1 FROM friends f WHERE f.state='accepted' AND ((f.sender=u.id AND f.receiver=?) OR (f.receiver=u.id AND f.sender=?))) ORDER BY u.name,u.id`,
      cid,
      uid,
      uid,
    );
    return { mine: mine ?? null, friends };
  }
  get("reference/:id", async (u, b, r) => {
    const item = id.parse(Number(r.params.id));
    lessons.locate(u, item);
    const n = one("SELECT book FROM content WHERE id=?", item).book;
    check(n && n !== 4, "No reference sheet for this lesson.", 404);
    return {
      image: await readFile(
        new URL("./data/reference/" + n + ".webp", import.meta.url),
        "base64",
      ),
    };
  });
  get("set/:id", (u, b, r) => {
    const result = getSet(u, id.parse(Number(r.params.id)));
    for (const x of result.rows)
      if (x.kind === "word") x.notes = notes(u.id, x.id);
    return result;
  });
  get("hint/:id", (u, b, r) => notes(u.id, id.parse(Number(r.params.id))));
  post("hint", (u, b) => {
    const x = z
      .object({
        cid: id,
        body: z.string().trim().max(240),
        shared: z.boolean().default(false),
      })
      .parse(b);
    check(
      one(
        "SELECT 1 FROM content WHERE id=? AND kind='word' AND active AND level BETWEEN ? AND ?",
        x.cid,
        u.target,
        u.level,
      ),
      "Choose a word in your level.",
    );
    if (x.body)
      run(
        "INSERT OR REPLACE INTO hints(cid,uid,body,shared) VALUES(?,?,?,?)",
        x.cid,
        u.id,
        x.body,
        +x.shared,
      );
    else run("DELETE FROM hints WHERE cid=? AND uid=?", x.cid, u.id);
    return notes(u.id, x.cid);
  });

  run(
    "CREATE TABLE IF NOT EXISTS circles(owner INTEGER,name TEXT,ids TEXT,PRIMARY KEY(owner,name))",
  );
  get("circles", (u) => ({
    groups: all("SELECT name,ids FROM circles WHERE owner=?", u.id).map(
      (g) => ({
        name: g.name,
        people: JSON.parse(g.ids)
          .filter((id) => connected(u.id, id) && user(id)?.active)
          .map((id) => ({
            id,
            name: user(id).name,
            done: !!one(
              "SELECT 1 FROM test_days WHERE uid=? AND day=?",
              id,
              day(u),
            ),
          })),
      }),
    ),
  }));
  post("circles", (u, b) => {
    const name = z.string().trim().min(1).max(24).parse(b.name);
    const ids = z.array(id).max(7).parse(b.ids);
    check(
      new Set(ids).size === ids.length && ids.every((i) => connected(u.id, i)),
      "Choose accepted friends.",
    );
    if (!ids.length)
      run("DELETE FROM circles WHERE owner=? AND name=?", u.id, name);
    else
      run(
        "INSERT OR REPLACE INTO circles VALUES(?,?,?)",
        u.id,
        name,
        json(ids),
      );
    return { ok: true };
  });
  post("confidence", (u, b) => {
    const cid = id.parse(b.cid);
    lessons.locate(u, cid);
    const due = addDays(
      day(u),
      z.enum(["Again", "Hard", "Easy"]).parse(b.rating) === "Again"
        ? 0
        : b.rating === "Hard"
          ? 1
          : 3,
    );
    run(
      "INSERT INTO learning(uid,cid,due,weak) VALUES(?,?,?,?) ON CONFLICT(uid,cid) DO UPDATE SET due=excluded.due,weak=max(weak,excluded.weak)",
      u.id,
      cid,
      due,
      Number(b.rating === "Again"),
    );
    return state(u);
  });
  post("learn", (u, b) => {
    const c = { id: id.parse(b.id) };
    lessons.locate(u, c.id);
    if (
      run(
        "INSERT INTO learning(uid,cid,due,studied) VALUES(?,?,?,1) ON CONFLICT(uid,cid) DO UPDATE SET studied=1 WHERE studied=0",
        u.id,
        c.id,
        addDays(day(u), 1),
      ).changes
    )
      journey.log(u, "task", "study");

    return state(u);
  });
  post("quiz", (u, b) => {
    const mode = z
        .enum([
          "daily",
          "rescue",
          "checkpoint",
          "review",
          "arcade",
          "retry",
          "retest",
        ])
        .parse(b.mode),
      d = day(u);
    if (mode === "arcade") commerce.requireFeature(u, "arcade");
    let batch,
      prepared,
      setKey = null;
    if (mode === "checkpoint") {
      const selected = b.item
        ? id.parse(b.item)
        : lessons
            .path(u)
            .filter((x) => !x.locked)
            .find((x) => ["resume", "test", "claim"].includes(x.status))
            ?.ids[0];
      check(selected, "Complete a whole set first.");
      const { set, rows } = getSet(u, selected);
      setKey = set.key;
      const existing = one(
        "SELECT * FROM quizzes WHERE uid=? AND setKey=?",
        u.id,
        setKey,
      );
      if (existing) return quizView(existing);
      prepared = lessons.sample(rows, u.id);
      batch = shuffle(rows);
    } else {
      const existing = one(
        "SELECT * FROM quizzes WHERE uid=? AND day=? AND mode=? AND (done=0 OR mode='daily') AND (mode IN ('daily','rescue') OR json_extract(items,'$[0].item.level')=?) ORDER BY id DESC LIMIT 1",
        u.id,
        d,
        mode,
        u.level,
      );
      if (existing && mode !== "retry" && mode !== "retest")
        return quizView(existing);
      if (mode === "retest") {
        const old = one(
          "SELECT items FROM quizzes WHERE uid=? AND id=? AND mode='checkpoint' AND done=1",
          u.id,
          id.parse(b.quiz),
        );
        check(old, "Complete the original set test first.");
        const saved = JSON.parse(old.items);
        const pending = one(
          "SELECT * FROM quizzes WHERE uid=? AND mode='retest' AND done=0 AND json_extract(items,'$[0].item.id') IN (SELECT json_extract(value,'$.item.id') FROM json_each(?)) ORDER BY id DESC LIMIT 1",
          u.id,
          old.items,
        );
        if (pending) return quizView(pending);
        if (saved[0]?.item.kind === "grammar") {
          const id = saved[0].item.id;
          const { rows } = getSet(u, id);
          prepared = lessons.sample(rows, u.id);
          batch = shuffle(rows);
        } else
          batch = shuffle(
            saved.map((x) =>
              one("SELECT * FROM content WHERE id=? AND active", x.item.id),
            ),
          );
        check(
          batch.every(Boolean),
          "A teacher has changed this set. Choose another set.",
        );
      }
      if (mode === "review") batch = dueRows(u, d).slice(0, 12);
      if (mode === "retry") {
        const prev = one(
          "SELECT * FROM quizzes WHERE id=? AND uid=? AND done=1",
          id.parse(b.quiz),
          u.id,
        );
        check(prev, "Complete the quiz first.");
        const missed = JSON.parse(prev.answers);
        const original = JSON.parse(prev.items);
        if (original.some((x) => x.custom))
          prepared = shuffle(original.filter((_, i) => !missed[i].correct));
        batch = shuffle(
          JSON.parse(prev.answers)
            .filter((x) => !x.correct)
            .map((x) => x.item),
        );
      }
      if (mode === "daily" || mode === "rescue") {
        prepared = journey.mix(u, mode === "rescue");
        batch = prepared.map((x) => x.item);
      }
      if (mode === "arcade") batch = shuffle(words(u)).slice(0, 10);
    }
    check(batch.length, "No words due right now.");
    const pools = new Map();
    const items =
      prepared ??
      batch.map((x) => {
        const key = json([x.level, x.kind, x.bank ? x.unit : null]);
        if (!pools.has(key)) {
          const pool = all(
            "SELECT * FROM content WHERE active AND level=? AND kind=? AND (bank=0 OR kind='kanji' OR unit=?) ORDER BY position,id",
            x.level,
            x.kind,
            x.unit,
          );
          pools.set(key, pool);
        }
        const pool = pools.get(key);
        const local = pool.filter((y) => y.lesson === x.lesson);
        return questions(
          [x],
          (x.book || x.kind === "grammar") && local.length > 1 ? local : pool,
        )[0];
      });
    const result = run(
      "INSERT INTO quizzes(uid,mode,day,items,setKey) VALUES(?,?,?,?,?)",
      u.id,
      mode,
      d,
      json(items),
      setKey,
    );
    return quizView(
      one("SELECT * FROM quizzes WHERE id=?", result.lastInsertRowid),
    );
  });
  function atomic(fn) {
    db.exec("BEGIN IMMEDIATE");
    try {
      const value = fn();
      db.exec("COMMIT");
      return value;
    } catch (e) {
      db.exec("ROLLBACK");
      throw e;
    }
  }

  post("battle/claim", (u, b) =>
    atomic(() => {
      const rid = id.parse(b.id);
      const reward = one(
        "SELECT xp FROM battle_rewards WHERE uid=? AND room=?",
        u.id,
        rid,
      );
      check(reward, "No battle reward available.", 409);
      const changed = run(
        "UPDATE battle_rewards SET claimed=1 WHERE uid=? AND room=? AND claimed=0",
        u.id,
        rid,
      ).changes;
      if (changed) credit(u, reward.xp);
      return { added: changed ? reward.xp : 0, xp: user(u.id).xp };
    }),
  );
  run(
    "CREATE TABLE IF NOT EXISTS lantern_games(uid INTEGER PRIMARY KEY,token TEXT,deck TEXT,matched TEXT,tries INTEGER DEFAULT 0)",
  );
  post("lantern/start", (u) => {
    const deck = [],
      seen = new Set();
    for (const w of shuffle(words(u))) {
      if (seen.has(w.jp) || seen.has(w.en) || (w.ta && seen.has(w.ta)))
        continue;
      for (const key of [w.jp, w.en, w.ta]) seen.add(key);
      deck.push({
        id: w.id,
        jp: w.jp,
        kana: w.kana,
        en: w.en,
        ta: w.ta,
        key: randomBytes(10).toString("hex"),
      });
      if (deck.length === 5) break;
    }
    check(deck.length === 5, "Five distinct words are required.");
    const token = randomBytes(16).toString("hex");
    run(
      "INSERT OR REPLACE INTO lantern_games(uid,token,deck,matched) VALUES(?,?,?,'[]')",
      u.id,
      token,
      json(deck),
    );
    return {
      token,
      left: deck.map(({ id, jp, kana }) => ({ id, jp, kana })),
      right: shuffle(deck.map(({ key, en, ta }) => ({ key, en, ta }))),
    };
  });
  post("lantern/pick", (u, b) =>
    atomic(() => {
      const game = one(
        "SELECT * FROM lantern_games WHERE uid=? AND token=?",
        u.id,
        short.parse(b.token),
      );
      check(game, "Start another round.", 409);
      const deck = JSON.parse(game.deck),
        matched = JSON.parse(game.matched);
      const word = deck.find((x) => x.id === b.id),
        meaning = deck.find((x) => x.key === b.key);
      check(word && meaning, "Unknown pair.");
      const correct = word === meaning,
        already = matched.includes(word.id);
      check(
        correct || (!already && !matched.includes(meaning.id)),
        "That lantern is already lit.",
        409,
      );
      if (correct && !already) matched.push(word.id);
      const done = matched.length === deck.length;
      const added = done && !already ? 5 : 0;
      if (!already)
        run(
          "UPDATE lantern_games SET matched=?,tries=tries+1 WHERE uid=?",
          json(matched),
          u.id,
        );
      if (added) {
        credit(u, added);
        journey.log(u, "task", "play");
      }
      return {
        correct,
        done,
        added,
        xp: user(u.id).xp,
        tries: game.tries + Number(!already),
      };
    }),
  );
  post("claim", (u, b) =>
    atomic(() => {
      const q = one(
        "SELECT * FROM quizzes WHERE id=? AND uid=? AND done AND setKey IS NOT NULL",
        id.parse(b.id),
        u.id,
      );
      check(q, "Complete your set test before claiming XP.", 409);
      const reward = quizView(q).reward;
      const changed = run(
        "UPDATE quizzes SET claimed=1 WHERE id=? AND claimed=0",
        q.id,
      ).changes;
      if (changed) credit(u, reward);
      return { added: changed ? reward : 0, xp: user(u.id).xp, claimed: true };
    }),
  );
  post("answer", (u, b) =>
    atomic(() => {
      const q = one(
        "SELECT * FROM quizzes WHERE id=? AND uid=?",
        id.parse(b.id),
        u.id,
      );
      check(q, "Missing quiz.");
      if (q.mode === "arcade") commerce.requireFeature(u, "arcade");
      const items = JSON.parse(q.items),
        answers = JSON.parse(q.answers);
      if (q.done || answers.length !== b.index) return quizView(q);
      const { item, options } = items[answers.length];
      check(
        options.some((x) => x.id === b.choice),
        "Invalid answer.",
      );
      const current = items[answers.length];
      const correct = (current.correctId ?? item.id) === b.choice;
      answers.push({
        item,
        correct,
        ...(current.custom
          ? {
              prompt: current.custom,
              solution: options.find((o) => o.id === current.correctId).jp,
            }
          : {}),
      });
      const done = answers.length === items.length;
      run(
        "UPDATE quizzes SET answers=?,done=? WHERE id=?",
        json(answers),
        Number(done),
        q.id,
      );
      if (q.mode !== "arcade" || !correct)
        revise(u, item.id, correct, q.mode === "checkpoint");
      journey.log(
        u,
        item.kind,
        ["retry", "rescue"].includes(q.mode) ? "rescue" : "test",
        correct,
      );
      if (done) {
        if (q.mode === "daily") {
          run("UPDATE quizzes SET day=? WHERE id=?", day(u), q.id);
          journey.log(u, "task", "daily");
          journey.pay(u, day(u) + ":daily", 5, 15);
          run("INSERT OR IGNORE INTO test_days VALUES(?,?)", u.id, day(u));
        } else if (q.mode === "arcade") {
          credit(u, 10);
          journey.log(u, "task", "play");
        }
        if (
          q.mode === "checkpoint" &&
          q.setKey &&
          run("UPDATE quizzes SET claimed=1 WHERE id=? AND claimed=0", q.id)
            .changes
        )
          credit(u, 10 + answers.filter((a) => a.correct).length);
      }
      return quizView(one("SELECT * FROM quizzes WHERE id=?", q.id));
    }),
  );
  get("player/:uid", (u, b, r) => {
    const uid = id.parse(Number(r.params.uid));
    const p = user(uid);
    const pair = one(
      "SELECT state FROM friends WHERE (sender=? AND receiver=?) OR (sender=? AND receiver=?)",
      u.id,
      uid,
      uid,
      u.id,
    );
    const roomMate = one(
      "SELECT 1 FROM members a JOIN members b ON a.room=b.room JOIN rooms r ON r.id=a.room WHERE a.uid=? AND b.uid=? AND a.joined=1 AND b.joined=1 AND r.state!='closed'",
      u.id,
      uid,
    );
    check(
      p?.active &&
        pair?.state !== "blocked" &&
        (uid === u.id || pair || roomMate),
      "Player unavailable.",
      403,
    );
    const { name, username, avatar, level } = p;
    const card = { name, username, avatar, level };
    if (uid !== u.id && pair?.state !== "accepted" && !roomMate) return card;
    const { n } = one(
      "SELECT count(*) n FROM learning WHERE uid=? AND studied=1",
      uid,
    );
    if (p.portrait) card.portrait = p.portrait;
    const stats = one("SELECT wins,streak FROM victories WHERE uid=?", uid);
    return {
      ...card,
      stamps: awardsService.stamps(uid).filter((s) => s.earned),
      target: p.target,
      xp: p.xp,
      learned: n,
      wins: stats?.wins || 0,
      streak: stats?.streak || 0,
    };
  });
  get("incoming", (u) => ({
    membership: commerce.current(u),
    count: incoming(u),
    unread: alerts.unread(u.id),
    latest: alerts.latest(u.id),
  }));
  get("social", (u) => social(u));
  post("story/post", (u, b) => relay.postWord(u, b));
  post("story/view", (u, b) => relay.open(u, b));
  post("story/answer", (u, b) => relay.open(u, b, true));
  get("story/results", (u) => relay.reports(u));
  post("friends", (u, b) => {
    const f = one(
      "SELECT id FROM users WHERE username=? AND active",
      short.parse(b.username),
    );
    check(f && f.id !== u.id, "Enter another active username.");
    const pair = one(
      "SELECT * FROM friends WHERE (sender=? AND receiver=?) OR (sender=? AND receiver=?)",
      f.id,
      u.id,
      u.id,
      f.id,
    );
    if (b.action === "request") {
      check(!pair, "Request unavailable or already sent.");
      run("INSERT INTO friends VALUES(?,?,'pending')", u.id, f.id);
      alerts.notify(
        f.id,
        "friends",
        "Friend request",
        u.name + " wants to learn with you.",
        { actor: u.id },
      );
    } else if (b.action === "accept") {
      check(
        pair?.sender === f.id && pair.state === "pending",
        "Invitation unavailable.",
      );
      run(
        "UPDATE friends SET state='accepted' WHERE sender=? AND receiver=?",
        f.id,
        u.id,
      );
      run(
        "UPDATE alerts SET seen=1 WHERE uid=? AND actor=? AND kind='friends'",
        u.id,
        f.id,
      );
      alerts.notify(
        f.id,
        "friends",
        "New friend",
        u.name + " accepted your friend request.",
        { actor: u.id },
      );
    } else {
      check(
        pair &&
          pair.state !== "blocked" &&
          ["remove", "block"].includes(b.action),
        "Request unavailable.",
      );
      run(
        "DELETE FROM friends WHERE sender=? AND receiver=?",
        pair.sender,
        pair.receiver,
      );
      run(
        "DELETE FROM alerts WHERE (uid=? AND actor=?) OR (uid=? AND actor=?)",
        f.id,
        u.id,
        u.id,
        f.id,
      );
      if (b.action === "block")
        run("INSERT INTO friends VALUES(?,?,'blocked')", u.id, f.id);
      run(
        "UPDATE rooms SET state='closed' WHERE id IN (SELECT a.room FROM members a JOIN members b ON a.room=b.room WHERE a.uid=? AND b.uid=?)",
        u.id,
        f.id,
      );
    }
    return social(u);
  });
  post("chat", (u, b) => {
    const f = id.parse(b.uid);
    check(connected(u.id, f), "Only accepted friends can chat.", 403);
    if (b.body)
      run(
        "INSERT INTO messages(sender,receiver,body) VALUES(?,?,?)",
        u.id,
        f,
        z.string().trim().min(1).max(800).parse(b.body),
      );
    return {
      messages: all(
        "SELECT * FROM messages WHERE (sender=? AND receiver=?) OR (sender=? AND receiver=?) ORDER BY id DESC LIMIT 100",
        u.id,
        f,
        f,
        u.id,
      ).reverse(),
    };
  });
  post("rooms", (u, b) => {
    const type = z
      .enum(["story", "match", "royale", ...Object.keys(games)])
      .parse(b.type);
    commerce.gateRoom(u, type);
    const ids = z
      .array(id)
      .min(1)
      .max(type === "royale" || type === "raid" ? 7 : type === "story" ? 3 : 1)
      .parse(b.friends);
    check(
      ids.every((x) => connected(u.id, x) && user(x).active) &&
        new Set(ids).size === ids.length,
      "Invite different accepted friends.",
    );
    const rid = run(
      "INSERT INTO rooms(owner,type,scene,created) VALUES(?,?,?,?)",
      u.id,
      type,
      games[type] ??
        (type === "story"
          ? "Surprise story"
          : type === "royale"
            ? "Battle Royale"
            : "Vocabulary duel"),
      now(),
    ).lastInsertRowid;
    [u.id, ...ids].forEach((x, i) =>
      run("INSERT INTO members VALUES(?,?,?,?)", rid, x, Number(!i), i),
    );
    const game =
      games[type] ??
      (type === "match"
        ? "a vocabulary duel"
        : type === "royale"
          ? "Battle Royale"
          : "Story Theatre");
    for (const uid of ids)
      alerts.notify(
        uid,
        "games",
        "Game invitation",
        u.name + " invited you to " + game + ".",
        { actor: u.id, room: rid },
      );
    return room(u, rid);
  });
  get("rooms/:id", (u, b, r) => room(u, Number(r.params.id)));
  post("join", (u, b) => {
    const r = member(u, id.parse(b.id), true);
    commerce.gateRoom(u, r.type);
    check(r.state === "waiting", "Room no longer waiting.");
    if (
      run(
        "UPDATE members SET joined=1 WHERE room=? AND uid=? AND joined=0",
        r.id,
        u.id,
      ).changes
    ) {
      run("UPDATE alerts SET seen=1 WHERE uid=? AND room=?", u.id, r.id);
      alerts.notify(
        r.owner,
        "games",
        "Invitation accepted",
        u.name + " joined " + r.scene + ".",
        { actor: u.id, room: r.id },
      );
    }
    return room(u, r.id);
  });
  post("battle-levels", (u, b) => {
    const r = member(u, id.parse(b.id));
    battle.configure(r, seats(r.id), u.id, b.levels);
    return room(u, r.id);
  });
  post("battle", (u, b) => {
    const r = member(u, id.parse(b.id));
    battle.move(r, u.id, b);
    return room(u, r.id);
  });
  post("dismiss", (u, b) => {
    const r = member(u, id.parse(b.id));
    check(
      r.owner === u.id &&
        r.type === "royale" &&
        r.state === "waiting" &&
        seats(r.id).length > 2,
      "Cannot remove this invitation.",
    );
    check(
      run(
        "DELETE FROM members WHERE room=? AND uid=? AND joined=0",
        r.id,
        id.parse(b.uid),
      ).changes,
      "Player already joined.",
    );
    return room(u, r.id);
  });
  post("leave", (u, b) => {
    const r = member(u, id.parse(b.id), true);
    if (r.type === "royale") {
      check(
        r.state === "waiting",
        "Started battles continue until the end.",
        409,
      );
      if (r.owner !== u.id && seats(r.id).length > 2) {
        run("DELETE FROM members WHERE room=? AND uid=?", r.id, u.id);
        return social(u);
      }
    }
    run("UPDATE rooms SET state='closed' WHERE id=?", r.id);
    return social(u);
  });
  app.use(
    [
      "/api/start",
      "/api/read",
      "/api/tutor",
      "/api/admin/test",
      "/api/admin/arcade/draft",
    ],
    rateLimit({
      keyGenerator: (req) => String(req.user.id),
      windowMs: 3600000,
      limit: 100,
      message: { error: "Hourly practice limit reached." },
    }),
  );
  post("start", async (u, b) => {
    const r = member(u, id.parse(b.id)),
      group = seats(r.id);
    check(
      r.owner === u.id && r.state === "waiting" && group.every((p) => p.joined),
      "The host can start when everyone has joined.",
      409,
    );
    for (const p of group) commerce.gateRoom({ id: p.uid }, r.type);
    function notifyStart() {
      for (const p of group)
        if (p.uid !== u.id)
          alerts.notify(
            p.uid,
            "games",
            "Game started",
            r.scene + " is ready. Join your friends!",
            { actor: u.id, room: r.id, ttl: 90 },
          );
    }
    if (Object.hasOwn(games, r.type)) {
      journey.start(r, group);
      notifyStart();
      return room(u, r.id);
    }
    if (r.type === "royale") {
      check(
        group.length >= 2 && group.length <= 8,
        "Invite at least one friend.",
      );
      battle.start(r, group, b);
      notifyStart();
      return room(u, r.id);
    }
    if (r.type === "story")
      check(
        group.every((p) => user(p.uid).aiAccess),
        "Every actor needs AI access.",
        403,
      );
    const easiest = group
      .map((x) => x.level)
      .sort()
      .at(-1);
    const pool = words({ level: easiest });
    check(pool.length >= 4, "Add more lessons to this level.");
    run("UPDATE rooms SET state='generating' WHERE id=?", r.id);
    try {
      const isStory = r.type === "story";
      const scene = isStory
        ? {
            avoidTitles: pastTitles(group),
            seed: randomBytes(6).toString("hex"),
            practice: shuffle(
              group.flatMap((p) => {
                const m = lessonMemory({ id: p.uid, level: p.level });
                return [m.words, m.grammar].flatMap((x) =>
                  [...x.review.slice(0, 2), ...x.learned.slice(0, 2)].map(
                    (i) => i.jp,
                  ),
                );
              }),
            ),
          }
        : null;
      const data =
        r.type === "match"
          ? { items: questions(shuffle(pool).slice(0, 5), pool) }
          : await ai.story(
              scene,
              group.map((x) => x.level),
              shuffle(pool)
                .slice(0, 20)
                .map((x) => x.jp),
            );
      if (isStory) {
        const normalized = (t) =>
          t
            .normalize("NFKC")
            .toLowerCase()
            .replace(/[^\p{L}\p{N}]/gu, "");
        check(
          normalized(data.title) &&
            !pastTitles(group).some(
              (t) => normalized(t) === normalized(data.title),
            ),
          "That story was already played. Generate again for a different adventure.",
          502,
        );
      }
      check(
        run(
          "UPDATE rooms SET data=?,scene=?,state='playing' WHERE id=? AND state='generating'",
          json(data),
          isStory ? data.title : r.scene,
          r.id,
        ).changes,
        "Room closed.",
        409,
      );
      notifyStart();
      return room(u, r.id);
    } catch (e) {
      run(
        "UPDATE rooms SET state='waiting' WHERE id=? AND state='generating'",
        r.id,
      );
      throw e;
    }
  });
  run("UPDATE rooms SET state='waiting' WHERE state='generating'");
  function advance(r, done) {
    atomic(() => {
      check(
        run(
          "UPDATE rooms SET turn=turn+1,state=? WHERE id=? AND state='playing' AND turn=?",
          done ? "done" : "playing",
          r.id,
          r.turn,
        ).changes,
        "Turn already completed.",
        409,
      );
      if (done)
        for (const p of seats(r.id)) {
          credit(user(p.uid), 15);
          journey.log(user(p.uid), "task", "play");
        }
    });
  }
  post("read", async (u, b) => {
    check(u.aiAccess, "AI access is disabled.", 403);
    const r = member(u, id.parse(b.id)),
      data = JSON.parse(r.data);
    check(
      r.type === "story" &&
        r.state === "playing" &&
        r.turn === b.turn &&
        data.lines[r.turn].speaker === r.seat,
      "Wait for your turn.",
      409,
    );
    const heard = await ai.hear(z.string().parse(b.audio));
    const ok = matches(heard, data.lines[r.turn]);
    journey.log(u, "speaking", "voice", ok);
    if (ok) advance(r, r.turn + 1 === data.lines.length);
    return { ok, heard, room: room(u, r.id) };
  });
  post("move", (u, b) => {
    const r = member(u, id.parse(b.id));
    check(
      r.type === "match" && r.state === "playing" && r.turn === b.turn,
      "Round has changed.",
      409,
    );
    const { items } = JSON.parse(r.data),
      q = items[r.turn];
    check(
      q.options.some((x) => x.id === b.choice),
      "Invalid choice.",
    );
    const correct = b.choice === q.item.id;
    if (
      run(
        "INSERT OR IGNORE INTO answers VALUES(?,?,?,?)",
        r.id,
        r.turn,
        u.id,
        Number(correct),
      ).changes &&
      !correct
    )
      revise(u, q.item.id, false);
    if (
      one(
        "SELECT count(*) n FROM answers WHERE room=? AND turn=?",
        r.id,
        r.turn,
      ).n === seats(r.id).length
    )
      advance(r, r.turn + 1 === items.length);
    return room(u, r.id);
  });
  post("tutor", async (u, b) => {
    check(u.aiAccess, "Yuki is disabled for this account.", 403);
    const source = config();
    const signal = AbortSignal.timeout(12000);
    const audio = b.audio ? z.string().parse(b.audio) : null;
    const combined =
      audio &&
      b.live === true &&
      !b.transcribeOnly &&
      source.provider === "gemini" &&
      source.speech === source.model;
    let input = combined
      ? undefined
      : audio
        ? await ai.hear(audio, true, signal)
        : z.string().trim().min(1).max(600).parse(b.text);
    check(combined || input, "I could not hear you. Please try again.");
    if (audio && b.transcribeOnly === true) return { input };
    const focus = b.focus
      ? one(
          "SELECT jp,kana,en,ta,example,kind,level FROM content WHERE active AND id=?",
          id.parse(b.focus),
        )
      : undefined;
    const history = z
      .array(z.string().max(600))
      .max(8)
      .parse(b.history || []);
    const reply = await ai.tutor(
      {
        mode: u.coach,
        next: lessons
          .path(u)
          .filter((x) => !x.locked && !["claimed", "claim"].includes(x.status))
          .slice(0, 3)
          .map(({ level, kind, title, number, status }) => ({
            level,
            kind,
            title,
            number,
            status,
          })),
        interests: u.interests,
        lastTerm: one("SELECT term FROM practice WHERE uid=?", u.id)?.term,
        level: focus?.level ?? u.level,
        lang: u.lang,
        lessons: lessonMemory({ ...u, level: focus?.level ?? u.level }),
      },
      focus,
      history,
      input,
      combined ? audio : null,
      signal,
    );
    if (combined) {
      input = reply.input;
      delete reply.input;
    }
    if (reply.term)
      run("INSERT OR REPLACE INTO practice VALUES(?,?)", u.id, reply.term);
    return { input, reply };
  });
  app.use("/api/admin", (req, res, next) => {
    check(
      ["editor", "admin"].includes(req.user.role),
      "Staff account required.",
      403,
    );
    check(
      req.user.role === "admin" ||
        ["/overview", "/content", "/grammar", "/arcade"].includes(req.path),
      "Admin only.",
      403,
    );
    next();
  });
  app.use(
    ["/api/admin/payments/setup", "/api/admin/payments/razorpay"],
    rateLimit({
      windowMs: 60000,
      limit: 6,
      keyGenerator: (r) => String(r.user.id),
      message: { error: "Wait a minute before trying setup again." },
    }),
  );
  commerce.admin(get, post);
  awardsService.admin(get, post);
  bank.admin(get, post);
  get("admin/grammar", (_, b, r) =>
    lessons.bank(id.parse(Number(r.query.lesson))),
  );
  post("admin/grammar", (_, b) =>
    atomic(() => lessons.replace(id.parse(b.lesson), b.questions, b.draw)),
  );
  get("admin/overview", (u) => {
    const admin = u.role === "admin",
      c = config();
    return {
      user: u,
      lessons: all(
        "SELECT * FROM lessons WHERE kind='grammar' AND supplement=0 ORDER BY level DESC,ordinal",
      ),
      content: all(
        "SELECT * FROM content WHERE kind!='kanji' AND lesson IN (SELECT id FROM lessons WHERE supplement=0 OR kind='word') ORDER BY bank,position,id",
      ),
      users: admin ? all("SELECT " + publicFields + " FROM users") : [],
      rooms: admin
        ? all(
            "SELECT id,type,scene,state,turn,created FROM rooms ORDER BY id DESC LIMIT 100",
          )
        : [],
      ai: admin
        ? {
            configured: !!c.key,
            provider: c.provider,
            available: {
              openai: !!config("openai").key,
              groq: !!config("groq").key,
              gemini: !!config("gemini").key,
              anthropic: !!config("anthropic").key,
            },
            model: c.model,
            speech: c.speech,
            voiceProvider: c.voiceProvider,
          }
        : null,
    };
  });
  post("admin/content", (u, b) =>
    atomic(() => {
      const c = content.parse(b);
      check(
        c.ta ||
          (c.id &&
            one(
              "SELECT bank OR book IS NOT NULL AS bank FROM content WHERE id=?",
              c.id,
            )?.bank),
        "Enter a Tamil meaning.",
      );
      const values = [
        c.level,
        c.unit,
        c.kind,
        c.jp,
        c.kana,
        c.en,
        c.ta,
        c.example,
        c.exampleEn,
        c.exampleTa,
        Number(c.active),
      ];
      const old = c.id && one("SELECT * FROM content WHERE id=?", c.id);
      check(!c.id || old?.kind === c.kind, "Invalid card.");
      let lesson = old?.lesson;
      if (!old || old.unit !== c.unit || old.level !== c.level) {
        check(
          !old || !one("SELECT 1 FROM grammar_questions WHERE cid=?", old.id),
          "Remove imported questions for this pattern before moving it.",
        );
        lesson =
          one(
            "SELECT lesson FROM content WHERE level=? AND kind=? AND unit=? AND bank=? GROUP BY lesson HAVING count(*)<20 ORDER BY lesson LIMIT 1",
            c.level,
            c.kind,
            c.unit,
            old?.bank || 0,
          )?.lesson ?? lessons.create(c.level, c.kind, c.unit);
      }
      if (c.id)
        run(
          "UPDATE content SET level=?,unit=?,kind=?,jp=?,kana=?,en=?,ta=?,example=?,exampleEn=?,exampleTa=?,active=?,lesson=? WHERE id=?",
          ...values,
          lesson,
          c.id,
        );
      else
        run(
          "INSERT INTO content(level,unit,kind,jp,kana,en,ta,example,exampleEn,exampleTa,active,lesson) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)",
          ...values,
          lesson,
        );
      return { ok: true };
    }),
  );
  post("admin/user", (u, b) => {
    const p = validated(
      profile
        .extend({
          id,
          role,
          aiAccess: z
            .union([z.boolean(), z.literal(1), z.literal(0)])
            .optional(),
          active: z.boolean(),
        })
        .parse(b),
    );
    check(
      user(p.id) && (p.id !== u.id || (p.role === "admin" && p.active)),
      "Keep your own administrator account active.",
    );
    run(
      "UPDATE users SET role=?,name=?,level=?,target=?,lang=?,zone=?,active=?,aiAccess=coalesce(?,aiAccess) WHERE id=?",
      p.role,
      p.name,
      p.level,
      p.target,
      p.lang,
      p.zone || "Asia/Kolkata",
      Number(p.active),
      p.aiAccess == null ? null : Number(p.aiAccess),
      p.id,
    );
    if (!p.active) {
      run("DELETE FROM sessions WHERE uid=?", p.id);
      run(
        "UPDATE rooms SET state='closed' WHERE id IN (SELECT room FROM members WHERE uid=?)",
        p.id,
      );
    }
    return { ok: true };
  });

  const apiKey = z.string().trim().max(500).optional();
  post("admin/models", async (u, b) => {
    const { provider, key } = z
      .object({ provider: providerName, key: apiKey })
      .parse(b);
    const secret = key || config(provider).key;
    check(secret, "Enter an API key to load models.");
    return ai.models({ provider, key: secret });
  });
  post("admin/settings", (u, b) => {
    const modelId = z.string().trim().min(1).max(120);
    const s = z
      .object({
        provider: providerName.default("openai"),
        key: apiKey,
        clear: z.boolean().optional(),
        model: modelId,
        speech: modelId,
        voiceProvider: z.enum(["openai", "groq", "gemini"]).optional(),
      })
      .parse(b);
    const column = columns[s.provider];
    if (s.clear) {
      run("UPDATE settings SET " + column + "='' WHERE id=1");
      return { ok: true };
    }
    if (s.provider === "anthropic")
      check(
        s.voiceProvider && config(s.voiceProvider).key,
        "Save a transcription provider key first.",
      );
    check(s.key || config(s.provider).key, "Enter an API key.");
    const encrypted = s.key ? vault.seal(s.key) : null;
    run(
      "UPDATE settings SET provider=?,model=?,speech=?,voiceProvider=?," +
        column +
        "=COALESCE(?," +
        column +
        ") WHERE id=1",
      s.provider,
      s.model,
      s.speech,
      s.voiceProvider || s.provider,
      encrypted,
    );
    return { ok: true };
  });
  post("admin/test", async () => ({
    reply: await ai.tutor(
      { level: "N5", lang: "Both" },
      null,
      [],
      "Ask me how to order water.",
    ),
  }));
  app.use((req, res) => res.status(404).json({ error: "Route not found." }));
  app.use((err, req, res, next) => {
    if (err.message === "UNIQUE constraint failed: users.email")
      return res.status(409).json({ error: duplicateEmail });
    const invalid = err instanceof z.ZodError;
    const status = invalid ? 400 : err.status || 500;
    if (status === 500) console.error(err.code || err.name);
    res.status(status).json({
      error: invalid
        ? "Check " +
          (err.issues[0]?.path.join(".") || "fields") +
          ": " +
          err.issues[0]?.message
        : status === 500
          ? "Unable to complete request."
          : err.type
            ? "Check request format."
            : err.message,
    });
  });
  return app;
}
if (
  process.argv[1] &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  if (process.env.NODE_TLS_REJECT_UNAUTHORIZED === "0")
    process.env.NODE_TLS_REJECT_UNAUTHORIZED = "1";
  const port = Number(process.env.PORT || 8080),
    host = process.env.HOST || "127.0.0.1";
  const app = createApp();
  setInterval(() => {
    try {
      app.locals.advanceRoyales();
    } catch (e) {
      console.error("Royale timer", e.code || e.name);
    }
  }, 500).unref();
  const reminders = () => {
    try {
      app.locals.remind();
    } catch (e) {
      console.error("Reminder check", e.code || e.name);
    }
  };
  reminders();
  setInterval(reminders, 60000).unref();
  app.listen(port, host, () =>
    console.log("BenGo Studio http://" + host + ":" + port),
  );
}
