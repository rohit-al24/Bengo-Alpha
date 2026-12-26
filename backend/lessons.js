import { upgrade } from "./grammar.js";
import { seedMinna } from "./minna.js";
import { createHash } from "node:crypto";
import { z } from "zod";
import { check } from "./ai.js";

export function curriculum({ db, all, one, run, atomic, shuffle }) {
  function create(level, kind, title, legacyKey = null) {
    const ordinal = one(
      "SELECT coalesce(max(ordinal),0)+1 n FROM lessons WHERE level=? AND kind=? AND ordinal>0",
      level,
      kind,
    ).n;
    return Number(
      run(
        "INSERT INTO lessons(level,kind,title,ordinal,legacyKey) VALUES(?,?,?,?,?)",
        level,
        kind,
        title,
        ordinal,
        legacyKey,
      ).lastInsertRowid,
    );
  }
  if (!one("SELECT 1 FROM flags WHERE name='lessons1'"))
    atomic(() => {
      db.exec(`CREATE TABLE lessons(id INTEGER PRIMARY KEY,level TEXT,kind TEXT,title TEXT,ordinal INTEGER,legacyKey TEXT,UNIQUE(level,kind,ordinal));
    ALTER TABLE content ADD COLUMN lesson INTEGER REFERENCES lessons(id);
    CREATE INDEX lesson_cards ON content(lesson,active);
    CREATE TABLE grammar_questions(id INTEGER PRIMARY KEY,lesson INTEGER REFERENCES lessons(id),cid INTEGER REFERENCES content(id),prompt TEXT,choices TEXT,answer INTEGER,UNIQUE(lesson,prompt));`);
      const assign = db.prepare("UPDATE content SET lesson=? WHERE id=?");
      for (const level of ["N5", "N4", "N3", "N2", "N1"]) {
        const groups = new Map();
        for (const row of all(
          "SELECT * FROM content WHERE level=? ORDER BY bank,position,id",
          level,
        )) {
          const k = JSON.stringify([level, row.kind, row.unit, row.bank]);
          if (!groups.has(k)) groups.set(k, []);
          groups.get(k).push(row);
        }
        for (const [k, rows] of groups) {
          const { kind, unit } = rows[0],
            size = kind === "grammar" ? (rows.length === 4 ? 2 : 3) : 20;
          for (let i = 0; i < rows.length; i += size) {
            const ids = rows.slice(i, i + size).map((x) => x.id);
            const old = rows
              .slice(i, i + 20)
              .filter((x) => x.active)
              .map((x) => x.id);
            const key = createHash("sha256")
              .update(JSON.stringify([k, old]))
              .digest("hex");
            const lesson = create(
              level,
              kind,
              unit + (rows.length > size ? " · " + (1 + i / size) : ""),
              key,
            );
            for (const id of ids) assign.run(lesson, id);
          }
        }
        // Independent reading cards keep kanji progress separate from vocabulary.
        const words = all(
          "SELECT * FROM content WHERE active AND kind='word' AND level=? ORDER BY bank,position,id",
          level,
        );
        const readings = new Map();
        for (const w of words) {
          if (!readings.has(w.jp)) readings.set(w.jp, new Set());
          readings.get(w.jp).add(w.kana);
        }
        const insert =
          db.prepare(`INSERT INTO content(level,unit,kind,jp,kana,en,ta,example,exampleEn,exampleTa,position,bank,lesson)
        SELECT level,?,'kanji',jp,kana,en,ta,'','','',position,2,? FROM content WHERE id=?`);
        let i = 0,
          lesson,
          title;
        for (const w of words) {
          if (
            !/[一-龯]/.test(w.jp) ||
            !/^([ぁ-ゖァ-ヺー]+)$/.test(w.kana) ||
            readings.get(w.jp)?.size !== 1
          )
            continue;
          readings.delete(w.jp);
          if (i++ % 15 === 0) {
            title = "Readings · " + w.jp;
            lesson = create(level, "kanji", title);
          }
          insert.run(title, lesson, w.id);
        }
      }
      run("INSERT INTO flags VALUES ('lessons1')");
    });
  seedMinna({ db, all, one, run, atomic });
  upgrade({ db, all, one, run, atomic });
  function path(u, includeLibrary = false) {
    // Keep one sequence per subject across the whole inclusive JLPT range.
    const groups = all(
      `SELECT s.id lesson,s.supplement,abs(s.ordinal) number,s.kind,s.level,s.title,
      c.bank,coalesce(s.legacyKey,'lesson:'||s.id) key,
      json_group_array(c.id ORDER BY c.position,c.id) ids,
      sum(coalesce(l.studied,0)) learned
      FROM lessons s JOIN content c ON c.lesson=s.id AND c.active
      LEFT JOIN learning l ON l.cid=c.id AND l.uid=?
      WHERE s.level BETWEEN ? AND ? AND (s.supplement=0 OR ?) GROUP BY s.id
      ORDER BY s.kind DESC,s.level DESC,s.supplement,abs(s.ordinal)`,
      u.id,
      u.target,
      u.level,
      Number(includeLibrary),
    );
    const attempts = new Map(
      all(
        "SELECT id,done,claimed,setKey FROM quizzes WHERE uid=? AND setKey IS NOT NULL",
        u.id,
      ).map((q) => [q.setKey, q]),
    );
    const blocked = new Set();
    for (const g of groups) {
      g.ids = JSON.parse(g.ids);
      const q = attempts.get(g.key);
      const track = g.supplement ? "library:" + g.level : g.kind;
      g.locked = blocked.has(track) && !q;
      g.status = q?.claimed
        ? "claimed"
        : q?.done
          ? "claim"
          : q
            ? "resume"
            : g.learned === g.ids.length
              ? "test"
              : "learn";
      if (!q?.done) blocked.add(track);
    }
    return groups;
  }
  function locate(u, id) {
    const set = path(u, true).find((s) => s.ids.includes(id));
    check(set, "Lesson unavailable.");
    check(!set.locked, "Complete the previous lesson test first.", 403);
    return set;
  }
  const text = z.string().trim().min(1).max(300);
  const schema = z
    .array(
      z.object({
        pattern: text,
        prompt: text,
        choices: z.array(text).min(2).max(4),
        answer: z.number().int().min(1).max(4),
      }),
    )
    .max(500);
  function bank(id) {
    return all(
      `SELECT c.jp pattern,q.prompt,q.choices,q.answer FROM grammar_questions q JOIN content c ON c.id=q.cid WHERE q.lesson=? ORDER BY q.id`,
      id,
    ).map((x) => ({ ...x, choices: JSON.parse(x.choices) }));
  }
  function replace(id, rows, draw) {
    check(
      one("SELECT 1 FROM lessons WHERE id=? AND kind='grammar'", id),
      "Select a grammar lesson.",
    );
    const questions = schema.parse(rows);
    if (draw != null)
      run(
        "UPDATE lessons SET draw=? WHERE id=?",
        z.number().int().min(1).max(500).parse(draw),
        id,
      );
    run(
      "DELETE FROM asked WHERE qid IN(SELECT id FROM grammar_questions WHERE lesson=?)",
      id,
    );
    const seen = new Set();
    const cards = all(
      "SELECT id,jp FROM content WHERE lesson=? AND active",
      id,
    );
    const insert = db.prepare(
      "INSERT INTO grammar_questions(lesson,cid,prompt,choices,answer) VALUES(?,?,?,?,?)",
    );
    run("DELETE FROM grammar_questions WHERE lesson=?", id);
    for (const [index, q] of questions.entries()) {
      const card = cards.find((c) => c.jp === q.pattern);
      check(
        card &&
          !seen.has(q.prompt) &&
          q.answer <= q.choices.length &&
          new Set(q.choices).size === q.choices.length,
        "Check pattern, unique prompt, choices and answer on row " +
          (index + 1) +
          ".",
      );
      seen.add(q.prompt);
      insert.run(id, card.id, q.prompt, JSON.stringify(q.choices), q.answer);
    }
    return { count: questions.length };
  }
  function sample(rows, uid, limit) {
    if (rows[0]?.kind !== "grammar") return null;
    const cards = new Map(rows.map((c) => [c.id, c]));
    const pool = all(
      "SELECT q.*,coalesce(a.n,0) seen FROM grammar_questions q LEFT JOIN asked a ON a.qid=q.id AND a.uid=? WHERE q.lesson=?",
      uid,
      rows[0].lesson,
    ).filter((q) => cards.has(q.cid));
    if (!pool.length) return null;
    const picked = shuffle(pool)
      .sort((a, b) => a.seen - b.seen)
      .slice(
        0,
        limit ??
          one("SELECT draw FROM lessons WHERE id=?", rows[0].lesson).draw,
      );
    for (const q of picked)
      run(
        "INSERT INTO asked VALUES(?,?,1) ON CONFLICT(uid,qid) DO UPDATE SET n=n+1",
        uid,
        q.id,
      );
    return picked.map((q) => ({
      item: cards.get(q.cid),
      custom: q.prompt,
      correctId: q.answer,
      options: shuffle(
        JSON.parse(q.choices).map((jp, i) => ({ id: i + 1, jp })),
      ),
    }));
  }
  return { create, path, locate, replace, bank, sample };
}
