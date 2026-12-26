import { check } from "./ai.js";
const levels = ["N5", "N4", "N3", "N2", "N1"];
const duration = (d) =>
  (13 -
    2 * Math.min(3, Math.floor(d.turn / 4)) +
    (d.deck[d.turn].item.source
      ? 7
      : d.deck[d.turn].kind === "grammar"
        ? 5
        : 0)) *
  1000;
const compare = (a, b) =>
  b.hp - a.hp || b.score - a.score || b.correct - a.correct;
export function royale({
  bank,
  challenges,
  all,
  one,
  run,
  now,
  atomic,
  shuffle,
  user,
  day,
  onFinish,

  revise,
}) {
  run(
    "CREATE TABLE IF NOT EXISTS victories(uid INTEGER PRIMARY KEY,wins INTEGER DEFAULT 0,streak INTEGER DEFAULT 0)",
  );
  run(
    "CREATE TABLE IF NOT EXISTS battle_rewards(uid INTEGER,room INTEGER,xp INTEGER NOT NULL,detail TEXT NOT NULL,claimed INTEGER DEFAULT 0,PRIMARY KEY(uid,room))",
  );
  run("CREATE INDEX IF NOT EXISTS running_rooms ON rooms(type,state)");
  function allowed(group) {
    return levels.slice(
      0,
      1 + Math.min(...group.map((p) => levels.indexOf(p.level))),
    );
  }
  function cards(range) {
    const pools = new Map();
    for (const level of range) {
      const rows = all(
        "SELECT id,level,kind,jp,kana,en,ta,example FROM content WHERE active AND level=?",
        level,
      );
      const words = rows.filter((x) => x.kind === "word");
      const readings = new Map();
      for (const w of words) {
        if (!readings.has(w.jp)) readings.set(w.jp, new Set());
        readings.get(w.jp).add(w.kana);
      }
      const kanji = words.filter(
        (x) =>
          /[一-龯]/.test(x.jp) &&
          /^[ぁ-ゖァ-ヺー]+$/.test(x.kana) &&
          readings.get(x.jp).size === 1,
      );
      pools.set(level, {
        vocab: shuffle(words),
        kanji: shuffle(kanji),
        grammar: shuffle(rows.filter((x) => x.kind === "grammar")),
      });
    }
    const order = shuffle(range),
      used = new Set();
    return Array.from({ length: bank.rounds("royale") }, (_, i) => {
      const kind = ["vocab", "kanji", "grammar"][i % 3],
        level =
          order[
            (i + (order.length === 3 ? Math.floor(i / 3) : 0)) % order.length
          ];
      const pool = pools.get(level)[kind];
      const item = pool.find((x) => !used.has(x.jp)) || pool[0];
      check(item, "Publish more " + level + " " + kind + " cards first.");
      used.add(item.jp);
      const picks = [item];
      for (const x of shuffle(pool)) {
        if (
          picks.some(
            (y) =>
              y.jp === x.jp ||
              y.kana === x.kana ||
              y.en === x.en ||
              (x.ta && y.ta === x.ta),
          )
        )
          continue;
        picks.push(x);
        if (picks.length === 4) break;
      }
      check(picks.length >= 2, "Publish more distinct " + kind + " cards.");
      const options = shuffle(picks).map(({ id, en, ta, kana }) =>
        kind === "kanji" ? { id, kana } : { id, en, ta },
      );
      return { kind, item, options };
    });
  }
  function selection(cap, requested) {
    check(
      Array.isArray(requested) &&
        requested.length > 0 &&
        requested.length <= 5 &&
        new Set(requested).size === requested.length &&
        requested.every((l) => cap.includes(l)),
      "Choose one or more unlocked levels. The lowest current level is " +
        cap.at(-1) +
        ".",
    );
    return cap.filter((l) => requested.includes(l));
  }
  function lobbyRange(r, cap) {
    const saved = JSON.parse(r.data).range?.filter((l) => cap.includes(l));
    return saved?.length ? saved : cap;
  }
  function configure(r, group, uid, requested) {
    check(
      r.owner === uid && r.type === "royale" && r.state === "waiting",
      "Only the host can change levels before a battle.",
      403,
    );
    const range = selection(allowed(group), requested);
    run("UPDATE rooms SET data=? WHERE id=?", JSON.stringify({ range }), r.id);
  }
  function start(r, group, b) {
    const cap = allowed(group);
    let range;
    if (b.levels !== undefined) range = selection(cap, b.levels);
    else if (b.from !== undefined || b.to !== undefined) {
      const a = cap.indexOf(b.from),
        z = cap.indexOf(b.to);
      check(
        a >= 0 && z >= a,
        "Select a range within every player’s current level.",
      );
      range = cap.slice(a, z + 1);
    } else range = lobbyRange(r, cap);
    const deck = cards(range);
    const mixed = challenges(user(r.owner), range, 9, "royale");
    for (const [i, q] of mixed.entries()) {
      const idx = i + 3;
      const options = q.choices.map((en, k) => ({ en, id: k + 1, ta: "" }));
      const correct = options.find((o) => o.en === q.answer);
      if (!correct || options.length < 2) continue;
      const old = deck[idx];
      if (
        old.item.level !== q.level &&
        deck.filter((other) => other.item.level === old.item.level).length === 1
      )
        continue;
      deck[idx] = {
        kind: "arcade",
        item: {
          id: correct.id,
          source: q.source,
          jp: q.text,
          level: q.level,
          en: q.answer,
          ta: "",
          kana: q.kana ?? "",
          ruby: q.ruby,
        },
        options,
      };
    }
    const variant = b.variant ?? "Classic";
    check(
      ["Classic", "Teams", "Sudden death", "Ranked", "Tournament"].includes(
        variant,
      ),
      "Unknown battle.",
    );
    check(
      variant !== "Teams" || group.length % 2 === 0,
      "Teams need an even number of players.",
    );
    const players = group.map(({ uid }, i) => ({
      team: variant === "Teams" ? 1 + (i % 2) : null,
      uid,
      hp: variant === "Sudden death" ? 1 : 4,
      score: 0,
      combo: 0,
      best: 0,
      knife: false,
      shield: false,
      correct: 0,
      attempts: 0,
      xp: 0,
    }));
    const d = {
      players,
      variant,
      range,
      deck,
      history: [],
      turn: 0,
      phase: "ready",
      locks: {},
      deadline: now() + 4000,
    };
    run(
      "UPDATE rooms SET data=?,state='playing' WHERE id=?",
      JSON.stringify(d),
      r.id,
    );
  }
  function resolve(d) {
    const { item, kind } = d.deck[d.turn],
      active = d.players.filter((p) => p.hp);
    const damage = {},
      results = {};
    for (const p of active) {
      const lock = d.locks[p.uid],
        correct = lock?.choice === item.id;
      const out = (results[p.uid] = {
        correct,
        timeout: !lock,
        points: 0,
        blocked: false,
        lost: 0,
      });
      if (lock) p.attempts++;
      if (correct) {
        p.correct++;
        if (lock.left >= duration(d) / 2) p.fast = (p.fast || 0) + 1;
        p.combo++;
        p.best = Math.max(p.best, p.combo);
        out.points =
          100 +
          Math.round((50 * lock.left) / duration(d)) +
          Math.min(5, p.combo - 1) * 10;
        p.score += out.points;
        if (lock.target) {
          p.knife = false;
          out.hit = lock.target;
          damage[lock.target] = (damage[lock.target] || 0) + 1;
        }
        if (d.variant !== "Sudden death" && p.combo % 2 === 0) p.shield = true;
        if (p.combo % 5 === 0) {
          out.points += 100;
          p.score += 100;
        }
        if (p.combo % 3 === 0) p.knife = true;
      } else {
        p.combo = 0;
        damage[p.uid] = (damage[p.uid] || 0) + (d.turn >= 9 ? 2 : 1);
        if (lock && !item.source) revise(user(p.uid), item.id, false);
      }
    }
    // Resolve every attack together, independent of network order.
    for (const p of active) {
      let loss = damage[p.uid] || 0;
      const out = results[p.uid];
      if (loss && p.shield) {
        loss--;
        out.blocked = true;
        p.shield = false;
      }
      out.lost = Math.min(loss, p.hp);
      p.hp -= out.lost;
      if (!p.hp) p.eliminated = d.turn;
    }
    d.history.push({ item, kind, results });
    d.final =
      new Set(active.filter((p) => p.hp).map((p) => p.team ?? p.uid)).size <=
        1 || d.turn === d.deck.length - 1;
    if (d.variant === "Tournament" && !d.final && (d.turn + 1) % 3 === 0) {
      const live = active.filter((p) => p.hp).sort(compare);
      const last = live.at(-1);
      last.hp = 0;
      last.eliminated = d.turn;
      d.final = live.length <= 2;
    }
    if (d.final) {
      const sorted = [...active].sort(compare);
      d.winners = sorted
        .filter((p) => p.correct && compare(sorted[0], p) === 0)
        .map((p) => p.uid);
      if (d.variant === "Teams") {
        const score = (t) =>
          d.players
            .filter((p) => p.team === t)
            .reduce((s, p) => s + p.hp * 10000 + p.score, 0);
        d.winners = d.players
          .filter((p) => score(p.team) >= score(3 - p.team) && p.attempts)
          .map((p) => p.uid);
      }
    }
  }
  function payout(d, room) {
    for (const p of d.players) {
      if (p.attempts) onFinish(user(p.uid));
      const won = d.winners.includes(p.uid);
      if (d.variant === "Ranked" && p.attempts) {
        const u = user(p.uid);
        run(
          "INSERT INTO journal VALUES(?,?,?, ?,?,?) ON CONFLICT(uid,day,skill,tag) DO UPDATE SET hits=hits+excluded.hits, tries=tries+excluded.tries",
          p.uid,
          day(u),
          "battle",
          "ranked",
          p.correct,
          p.attempts,
        );
      }
      const old =
        one("SELECT streak FROM victories WHERE uid=?", p.uid)?.streak || 0;
      p.streak = won ? old + 1 : 0;
      run(
        "INSERT INTO victories(uid,wins,streak) VALUES(?,?,?) ON CONFLICT(uid) DO UPDATE SET wins=wins+excluded.wins,streak=excluded.streak",
        p.uid,
        Number(won),
        p.streak,
      );
      const detail = {
        Finish: p.attempts ? 5 : 0,
        Answered: p.attempts,
        Correct: 2 * p.correct,
        Speed: p.fast || 0,
        Combo: Math.floor(p.best / 3),
        Victory: won ? 20 : 0,
        Series: won ? Math.min(old, 5) * 2 : 0,
      };
      p.xp = Object.values(detail).reduce((sum, n) => sum + n, 0);
      if (p.xp)
        run(
          "INSERT INTO battle_rewards(uid,room,xp,detail) VALUES(?,?,?,?)",
          p.uid,
          room,
          p.xp,
          JSON.stringify(detail),
        );
    }
  }
  function tick(r) {
    const d = JSON.parse(r.data);
    if (r.state !== "playing" || now() < d.deadline) return d;
    return atomic(() => {
      while (r.state === "playing" && now() >= d.deadline) {
        if (d.phase === "play") {
          resolve(d);
          d.phase = "reveal";
          d.deadline += 4200;
        } else if (d.final) {
          payout(d, r.id);
          r.state = "done";
          d.phase = "done";
        } else {
          if (d.phase === "reveal") d.turn++;
          d.locks = {};
          d.phase = "play";
          d.deadline += duration(d);
        }
      }
      run(
        "UPDATE rooms SET state=?,turn=?,data=? WHERE id=?",
        r.state,
        d.turn,
        JSON.stringify(d),
        r.id,
      );
      return d;
    });
  }
  function move(r, uid, b) {
    check(
      r.type === "royale" && r.state === "playing",
      "Battle unavailable.",
      409,
    );
    const d = tick(r),
      p = d.players.find((x) => x.uid === uid);
    const left = d.deadline - now();
    check(
      left > 0 &&
        d.phase === "play" &&
        b.turn === d.turn &&
        p.hp &&
        !d.locks[uid],
      "Round closed or answer already locked.",
      409,
    );
    check(
      d.deck[d.turn].options.some((x) => x.id === b.choice),
      "Invalid choice.",
    );
    if (b.target != null)
      check(
        p.knife &&
          b.target !== uid &&
          d.players.some(
            (x) => x.uid === b.target && x.hp && (!p.team || x.team !== p.team),
          ),
        "Knife unavailable or target out.",
      );
    d.locks[uid] = { choice: b.choice, left, target: b.target ?? null };
    if (d.players.every((x) => !x.hp || d.locks[x.uid]))
      d.deadline = Math.min(d.deadline, now() + 600);
    run("UPDATE rooms SET data=? WHERE id=?", JSON.stringify(d), r.id);
  }
  function view(r, v, uid) {
    if (r.state === "waiting") {
      const cap = allowed(v.people);
      return { ...v, allowed: cap, range: lobbyRange(r, cap) };
    }
    if (r.state === "closed") return v;
    const d = tick(r),
      q = d.deck[d.turn],
      x = q.item;
    const people = v.people.map((p, i) => ({
      ...p,
      ...d.players[i],
      locked: !!d.locks[p.uid],
    }));
    const question =
      d.phase === "play"
        ? {
            kind: q.kind,
            level: x.level,
            jp: x.jp,
            ...(x.source
              ? { source: x.source, kana: x.kana, ruby: x.ruby }
              : {}),
            options: q.options,
            ...(q.kind === "grammar"
              ? { example: x.example }
              : q.kind === "vocab"
                ? { kana: x.kana }
                : {}),
          }
        : null;
    return {
      ...v,
      state: r.state,
      turn: d.turn,
      total: d.deck.length,
      finalRound: d.final === true,
      range: d.range,
      variant: d.variant,
      phase: d.phase,
      left: Math.max(0, d.deadline - now()),
      duration:
        d.phase === "play" ? duration(d) : d.phase === "ready" ? 4000 : 4200,
      people,
      question,
      choice: d.locks[uid]?.choice,
      target: d.locks[uid]?.target,
      reward:
        d.phase === "done"
          ? one(
              "SELECT room,xp,detail,claimed FROM battle_rewards WHERE uid=? AND room=?",
              uid,
              r.id,
            )
          : undefined,
      winners: d.phase === "done" ? d.winners : undefined,
      history: d.history.map(({ item, kind, results }) => ({
        item,
        kind,
        result: results[uid],
      })),
    };
  }
  function sweep() {
    for (const r of all(
      "SELECT id,data,state FROM rooms WHERE type='royale' AND state='playing' AND json_extract(data,'$.deadline')<=?",
      now(),
    ))
      tick(r);
  }
  return { start, move, view, sweep, configure };
}
