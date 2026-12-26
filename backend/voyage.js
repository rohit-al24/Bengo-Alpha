import { scenes } from "./scenes.js";
import { check } from "./ai.js";
import { z } from "zod";
import { toHiragana } from "wanakana";

const missions = [
  ["daily", "Finish the daily mix", 1],
  ["study", "Explore five cards", 5],
  ["listening", "Recognize three sounds", 3],
  ["writing", "Type two words", 2],
  ["play", "Finish a game", 1],
  ["reading", "Read three scenes", 3],
  ["rescue", "Correct a mistake", 1],
];
const frames = { Iris: 0, Sunrise: 10, Bamboo: 15, Midnight: 25, Imperial: 40 };
const tiers = [
  "Beginner",
  "Apprentice",
  "Ninja",
  "Ronin",
  "Samurai",
  "Daimyo",
  "Shogun",
];
export const games = {
  slash: "Samurai Slash",
  train: "Tokyo Train Rush",
  ramen: "Ramen House",
  builder: "Sentence Builder",
  sound: "Sound Hunter",
  castle: "Kanji Castle",
  detective: "Grammar Detective",
  type: "Type it",
  raid: "Dragon Raid",
};
export function voyage({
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
}) {
  scenes({ post, one, run, atomic, log, finish, bank });
  const today = (u) => day(u);
  function log(u, skill, tag, hit = true) {
    run(
      "INSERT INTO journal VALUES(?,?,?,?,?,1) ON CONFLICT(uid,day,skill,tag) DO UPDATE SET tries=tries+1,hits=hits+excluded.hits",
      u.id,
      today(u),
      skill,
      tag,
      Number(hit),
    );
  }
  function pay(u, key, amount, xp = 0) {
    if (
      !run("INSERT OR IGNORE INTO wallet VALUES(?,?,?)", u.id, key, amount)
        .changes
    )
      return 0;
    if (xp) credit(u, xp);
    return xp;
  }
  // Legacy keys already include both coins and XP. Splitting new payouts
  // lets a later perfect run earn XP without paying completion coins twice.
  function finish(u, key, coins, xp, perfect) {
    if (one("SELECT 1 FROM wallet WHERE uid=? AND tag=?", u.id, key)) return 0;
    pay(u, "coins:" + key, coins);
    return perfect ? pay(u, key, 0, xp) : 0;
  }
  const balance = (u) =>
    one("SELECT coalesce(sum(amount),0) n FROM wallet WHERE uid=?", u.id).n;
  function board(u, path = lessons.path(u)) {
    const d = today(u),
      events = all("SELECT * FROM journal WHERE uid=? AND day=?", u.id, d),
      earned = all("SELECT tag FROM wallet WHERE uid=?", u.id).map(
        (x) => x.tag,
      );
    const goals = missions.map(([id, label, target]) => ({
      id,
      label,
      target,
      count: events
        .filter((e) => e.tag === id || e.skill === id)
        .reduce((s, x) => s + x.hits, 0),
      claimed: earned.includes(d + "-" + id),
    }));
    return {
      goals,
      coins: balance(u),
      weak: one(
        "SELECT count(*) n FROM learning l JOIN content c ON l.cid=c.id WHERE uid=? AND weak=1 AND c.active AND c.lesson IN(SELECT value FROM json_each(?))",
        u.id,
        JSON.stringify(path.filter((x) => !x.locked).map((x) => x.lesson)),
      ).n,
      skills: all(
        "SELECT skill,sum(tries) tries,sum(hits) hits FROM journal WHERE uid=? AND skill!='task' GROUP BY skill",
        u.id,
      ),
      days: all(
        "SELECT day FROM test_days WHERE uid=? ORDER BY day DESC LIMIT 7",
        u.id,
      ).map((x) => x.day),
      topics: bank.topics(u),
      perfectXP: Object.fromEntries(
        all("SELECT game,xp FROM arcade_rules").map((x) => [x.game, x.xp]),
      ),
      paidGames: Object.keys(games).filter((k) =>
        earned.includes(d + ":game:" + k),
      ),
      paidScenes: earned
        .filter((k) => k.startsWith("trip:"))
        .map((k) => k.slice(5)),
      rounds: Object.fromEntries(
        all("SELECT * FROM arcade_rules").map((r) => [r.game, r.rounds]),
      ),
      routes: all("SELECT * FROM journey WHERE uid=?", u.id),
      frames: Object.entries(frames).map(([name, cost]) => ({
        name,
        cost,
        owned: !cost || earned.includes("buy:" + name),
      })),
    };
  }
  function openCards(u) {
    const open = lessons.path(u).filter((x) => !x.locked);
    return all(
      "SELECT c.*,coalesce(l.weak,0) weak,l.studied,l.stage,l.due FROM content c LEFT JOIN learning l ON l.cid=c.id AND l.uid=? WHERE c.active AND lesson IN (SELECT value FROM json_each(?))",
      u.id,
      JSON.stringify(open.map((x) => x.lesson)),
    );
  }
  function mix(u, rescue) {
    let rows = openCards(u);
    const quiz = [];
    for (const subject of ["word", "grammar", "kanji"]) {
      const pool = rows.filter((c) => c.kind === subject);
      const mixed = shuffle(pool);
      const unique = new Map();
      const take = (xs, count) => {
        for (const c of xs)
          if (!unique.has(c.id) && count > 0) {
            unique.set(c.id, c);
            count--;
          }
      };
      take(
        mixed.filter((c) => c.weak),
        rescue ? 5 : 1,
      );
      if (!rescue) {
        take(
          mixed.filter((c) => c.studied || c.due),
          2,
        );
        take(
          mixed.filter((c) => c.lesson === pool.at(-1)?.lesson),
          1,
        );
        take(mixed, 4);
      }
      for (const c of [...unique.values()].slice(0, rescue ? 5 : 4)) {
        const prepared = lessons.sample([c], u.id, 1)?.[0];
        if (prepared) quiz.push(prepared);
        else if (pool.length > 1) quiz.push(questions([c], pool)[0]);
      }
    }
    if (!rescue && quiz.length < 12) {
      const extra = shuffle(
        rows.filter(
          (c) => c.kind === "word" && !quiz.some((q) => q.item.id === c.id),
        ),
      );
      if (extra.length > 1)
        quiz.push(...questions(extra.slice(0, 12 - quiz.length), extra));
    }
    return shuffle(quiz).slice(0, rescue ? 5 : 12);
  }
  get("collection", (u) => ({
    rows: openCards(u)
      .filter((c) => c.kind === "word")
      .map(({ id, jp, kana, en, ta, level, unit, stage, weak, studied }) => ({
        id,
        jp,
        kana,
        en,
        ta,
        level,
        unit,
        stage,
        weak,
        studied,
      })),
  }));
  get("league", (u) => {
    const d = today(u),
      start = addDays(d, -((new Date(d).getUTCDay() + 6) % 7));
    const list = all(
      `SELECT u.id,u.name,u.avatar,u.level,sum(min(100,j.points)) points FROM users u JOIN
 (SELECT uid,day,sum(hits*2+min(hits,3)) points FROM journal WHERE day BETWEEN ? AND ? AND skill!='task' GROUP BY uid,day) j ON j.uid=u.id
 WHERE u.active AND (u.role='student' OR u.email IS NOT NULL) AND u.level=? AND ((u.id-1)/20)=? GROUP BY u.id ORDER BY points DESC,u.id`,
      start,
      d,
      u.level,
      Math.floor((u.id - 1) / 20),
    );
    return {
      start,
      list: list.map((p) => ({
        ...p,
        tier: tiers[Math.min(6, Math.floor(p.points / 80))],
      })),
    };
  });
  post("mission", (u, b) =>
    atomic(() => {
      const goals = board(u).goals,
        g = goals.find((x) => x.id === b.id);
      check(
        g &&
          g.count >= g.target &&
          !g.claimed &&
          goals.filter((x) => x.claimed).length < 3,
        "This reward is unavailable.",
      );
      pay(u, today(u) + "-" + g.id, 3, 10);
      return board(u);
    }),
  );
  post("frame", (u, b) =>
    atomic(() => {
      const f = board(u).frames.find((x) => x.name === b.name);
      check(f && (f.owned || balance(u) >= f.cost), "Earn more Koban first.");
      if (!f.owned) pay(u, "buy:" + f.name, -f.cost);
      run("UPDATE users SET frame=? WHERE id=?", f.name, u.id);
      return board(u);
    }),
  );
  post("coach", (u, b) => {
    const mode = z
      .enum([
        "Free talk",
        "Teacher",
        "Interview",
        "Travel",
        "Exam coach",
        "Pronunciation",
      ])
      .parse(b.mode);
    const interests = z
      .string()
      .trim()
      .max(100)
      .parse(b.interests ?? "");
    run(
      "UPDATE users SET coach=?,interests=? WHERE id=?",
      mode,
      interests,
      u.id,
    );
    return { mode, interests };
  });
  const skills = {
    castle: "kanji",
    train: "listening",
    sound: "listening",
    builder: "grammar",
    detective: "grammar",
    ramen: "reading",
    scene: "reading",
    type: "writing",
  };
  function convert(x, mixed) {
    let choices = [x.answer, ...x.others],
      answer = x.answer;
    let text = x.game === "scene" ? x.cue + " • " + x.prompt : x.prompt;
    if (x.game === "builder") {
      const parts = x.answer.split("/");
      answer = parts.join("");
      choices = mixed
        ? [
            answer,
            ...parts
              .slice(1)
              .map((_, i) => {
                const v = [...parts];
                [v[i], v[i + 1]] = [v[i + 1], v[i]];
                return v.join("");
              })
              .slice(0, 3),
          ]
        : parts;
    }
    const ruby =
      x.game === "castle"
        ? Object.fromEntries(choices.map((v) => [v, bank.readings[v] ?? ""]))
        : null;
    if (ruby) ruby[answer] = x.cue;
    return {
      text,
      choices: shuffle(choices),
      answer,
      level: x.level,
      source: x.game,
      skill: skills[x.game] ?? "word",
      ruby,
      kana: x.game === "castle" ? x.kana : null,
      alt: x.game === "type" ? x.kana || null : null,
    };
  }
  function fromCourse(u, game, count, allowed, mixed) {
    if (
      !count ||
      !["detective", "slash", "sound", "type", "raid"].includes(game)
    )
      return [];
    const rows = mixed
      ? all(
          "SELECT * FROM content WHERE active AND level IN(SELECT value FROM json_each(?)) AND kind=?",
          JSON.stringify(allowed),
          game === "detective" ? "grammar" : "word",
        )
      : openCards(u);
    if (game === "detective") {
      const patterns = rows.filter((c) => c.kind === "grammar");
      const pool = [];
      for (const id of shuffle([...new Set(patterns.map((c) => c.lesson))])) {
        pool.push(
          ...(lessons.sample(
            patterns.filter((c) => c.lesson === id),
            u.id,
            count - pool.length,
          ) ?? []),
        );
        if (pool.length >= count) break;
      }
      return pool.map((q) => ({
        cid: q.item.id,
        level: q.item.level,
        source: game,
        text: q.custom,
        choices: q.options.map((o) => o.jp),
        answer: q.options.find((o) => o.id === q.correctId).jp,
        skill: "grammar",
      }));
    }
    const words = rows.filter((c) => c.kind === "word" && c.jp.length < 15);
    const meaning = (c) => (u.lang === "Tamil" && c.ta ? c.ta : c.en);
    if (words.length < 4) return [];
    return questions(shuffle(words).slice(0, count), words).map(
      ({ item: c, options }) => ({
        cid: c.id,
        level: c.level,
        source: game,
        text: game === "type" ? meaning(c) : game === "sound" ? c.kana : c.jp,
        choices:
          game === "type" ? options.map((o) => o.jp) : options.map(meaning),
        answer: game === "type" ? c.jp : meaning(c),
        alt: game === "type" ? c.kana : null,
        skill: skills[game] ?? "word",
      }),
    );
  }
  function draw(u, game, n, allowed, mixed = false) {
    const rows = bank
      .pick(u.id, game, allowed, n)
      .map((x) => convert(x, mixed));
    const deck = [
      ...rows,
      ...fromCourse(u, game, n - rows.length, allowed, mixed),
    ];
    if (game === "type" && mixed)
      for (const q of deck)
        if (q.choices.length < 2) {
          const distractors = all(
            "SELECT DISTINCT jp FROM content WHERE active AND kind='word' AND level=? AND jp!=? ORDER BY random() LIMIT 3",
            q.level,
            q.answer,
          );
          q.choices = shuffle([q.answer, ...distractors.map((x) => x.jp)]);
        }
    return shuffle(deck);
  }
  function challenges(u, allowed, n, mode) {
    const sources = shuffle([
      "scene",
      "train",
      "castle",
      "builder",
      "ramen",
      "slash",
      "sound",
      "type",
      "detective",
    ]);
    const dedicated = bank
      .pick(u.id, mode, allowed, Math.ceil(n / 3))
      .map((x) => convert(x, true));
    const list = [];
    for (const source of sources) {
      if (list.length >= n) break;
      list.push(...draw(u, source, 1, allowed, true));
    }
    for (const question of dedicated)
      list.splice(
        Math.floor(Math.random() * Math.min(n, list.length + 1)),
        0,
        question,
      );
    return list.slice(0, n);
  }
  function makeGame(u, game) {
    const n = bank.rounds(game),
      allowed = bank.range(u);
    const deck =
      game === "raid"
        ? challenges(u, allowed, n, game)
        : draw(u, game, n, allowed);
    if (game === "raid" && deck.length < n)
      deck.push(...fromCourse(u, "raid", n - deck.length, allowed, false));
    check(deck.length, "Publish questions for this level first.");
    return deck;
  }
  function start(r, group) {
    const game = r.type;
    const decks = {};
    const shared =
      game === "raid"
        ? null
        : makeGame(
            user(
              [...group].sort((a, b) => b.level.localeCompare(a.level))[0].uid,
            ),
            game,
            group,
          );
    for (const p of group)
      decks[p.uid] =
        game === "raid" ? makeGame(user(p.uid), game, group) : shared;
    const data = {
      decks,
      perfectXP: bank.xp(game),
      players: Object.fromEntries(
        group.map((p) => [
          p.uid,
          { score: 0, combo: 0, turn: 0, last: now(), history: [] },
        ]),
      ),
    };
    run(
      "UPDATE rooms SET state='playing',data=? WHERE id=?",
      JSON.stringify(data),
      r.id,
    );
  }
  function view(r, v, u) {
    if (!["playing", "done"].includes(r.state)) return v;
    const { decks, players, perfectXP } = JSON.parse(r.data),
      p = players[u.id],
      list = decks[u.id],
      q = list[p.turn];
    const people = v.people.map((x) => ({
      ...x,
      score: players[x.uid].score,
      turn: players[x.uid].turn,
    }));
    return {
      ...v,
      people,
      history: p.history,
      perfectXP: perfectXP ?? bank.xp(r.type),
      earnedXP: p.earnedXP ?? 0,
      turn: p.turn,
      total: list.length,
      combo: p.combo,
      goal: Object.values(decks).reduce(
        (n, d) => n + Math.ceil((d.length * 2) / 3) * 100,
        0,
      ),
      question: q
        ? {
            text: q.text,
            choices: r.type === "type" ? [] : q.choices,
            source: q.source,
            ruby: q.ruby,
            kana: q.kana,
            deadline: p.last + 12000,
          }
        : null,
    };
  }
  post("practice", (u, b) =>
    atomic(() => {
      check(
        Object.hasOwn(games, b.game) && b.game !== "raid",
        "Choose a solo game.",
      );
      const rid = Number(
        run(
          "INSERT INTO rooms(owner,type,scene,created) VALUES(?,?,?,?)",
          u.id,
          b.game,
          games[b.game],
          now(),
        ).lastInsertRowid,
      );
      run("INSERT INTO members VALUES(?,?,1,0)", rid, u.id);
      start(member(u, rid), seats(rid));
      return room(u, rid);
    }),
  );
  post("practice/answer", (u, b) =>
    atomic(() => {
      const r = member(u, z.number().int().parse(b.id));
      check(
        Object.hasOwn(games, r.type) && r.state === "playing",
        "Game ended.",
        409,
      );
      const d = JSON.parse(r.data),
        p = d.players[u.id],
        list = d.decks[u.id],
        q = list[p.turn];
      check(q && p.turn === b.turn, "This answer was already counted.", 409);
      const value = z.string().max(500).parse(b.answer).trim();
      const ok =
        (r.type !== "slash" || now() - p.last <= 12500) &&
        (value === q.answer ||
          (q.alt && toHiragana(value) === toHiragana(q.alt)))
          ? true
          : false;
      p.combo = ok ? p.combo + 1 : 0;
      p.score += ok ? 100 + Math.min(p.combo - 1, 5) * 10 : 0;
      p.history.push({ correct: ok, text: q.text, solution: q.answer });
      p.turn++;
      p.last = now();
      log(u, q.skill, "practice", ok);
      if (q.cid) revise(u, q.cid, ok);
      if (p.turn === list.length) {
        log(u, "task", "play");
        const key = today(u) + ":game:" + r.type;
        p.earnedXP = finish(
          u,
          key,
          1,
          d.perfectXP ?? bank.xp(r.type),
          r.type !== "raid" && p.history.every((x) => x.correct),
        );
      }
      const done = Object.entries(d.players).every(
        ([k, x]) => x.turn === d.decks[k].length,
      );
      if (
        done &&
        r.type === "raid" &&
        Object.values(d.players).reduce((n, x) => n + x.score, 0) >=
          Object.values(d.decks).reduce(
            (n, d) => n + Math.ceil((d.length * 2) / 3) * 100,
            0,
          )
      )
        for (const [key, player] of Object.entries(d.players)) {
          const member = user(Number(key));
          pay(member, today(member) + ":raid-win", 4);
          if (player.history.every((x) => x.correct))
            player.earnedXP = finish(
              member,
              today(member) + ":game:raid",
              1,
              d.perfectXP ?? bank.xp("raid"),
              true,
            );
        }
      run(
        "UPDATE rooms SET data=?,state=? WHERE id=?",
        JSON.stringify(d),
        done ? "done" : "playing",
        r.id,
      );
      return room(u, r.id);
    }),
  );
  return { board, mix, log, pay, start, view, challenges };
}
