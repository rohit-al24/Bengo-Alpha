import { readFileSync } from "node:fs";

// Preserve the original IDs, imports, learning history and test keys. The old
// vocabulary becomes an independent library, never a prerequisite for N4/N3.
export function seedMinna({ db, all, one, run, atomic }) {
  if (one("SELECT 1 FROM flags WHERE name='minna1'")) return;
  const course = JSON.parse(
    readFileSync(new URL("./data/minna.json", import.meta.url), "utf8"),
  );
  if (course.length !== 50) throw Error("Expected 50 lessons");
  atomic(() => {
    db.exec(`
 ALTER TABLE lessons ADD COLUMN supplement INTEGER DEFAULT 0;
 ALTER TABLE content ADD COLUMN book INTEGER;
 UPDATE lessons SET supplement=1, ordinal=-ordinal WHERE level IN ('N5','N4');
 UPDATE content SET bank=1 WHERE kind='word' AND level IN ('N5','N4');
 `);
    // Keep staff-created grammar lessons and question banks available after the book.
    run(`UPDATE lessons SET supplement=0,ordinal=(CASE WHEN level='N5' THEN 25 ELSE 50 END)-ordinal WHERE supplement=1 AND kind='grammar'
 AND (EXISTS(SELECT 1 FROM grammar_questions WHERE lesson=lessons.id)
 OR EXISTS(SELECT 1 FROM content WHERE lesson=lessons.id AND position>=1000000))`);
    run(
      `UPDATE content SET active=0 WHERE kind!='word' AND lesson IN (SELECT id FROM lessons WHERE supplement=1)`,
    );
    const tamil = new Map(
      all("SELECT jp,kana,en,ta FROM content WHERE kind='word' AND ta!=''").map(
        (w) => [[w.jp, w.kana, w.en.toLowerCase()].join("|"), w.ta],
      ),
    );
    const add = db.prepare(
      "INSERT INTO content(level,unit,kind,jp,kana,en,ta,example,exampleEn,exampleTa,position,bank,lesson,book) VALUES(?,?,?,?,?,?,?,?,?,'',?,?,?,?)",
    );
    const question = db.prepare(
      "INSERT INTO grammar_questions(lesson,cid,prompt,choices,answer) VALUES(?,?,?,?,?)",
    );
    for (const [i, { title, words, grammar }] of course.entries()) {
      const n = i + 1,
        level = n <= 25 ? "N5" : "N4",
        unit = "Lesson " + n + " · " + title;
      const lesson = (kind) =>
        Number(
          run(
            "INSERT INTO lessons(level,kind,title,ordinal) VALUES(?,?,?,?)",
            level,
            kind,
            title,
            n,
          ).lastInsertRowid,
        );
      const vocab = lesson("word"),
        reading = lesson("kanji"),
        patterns = lesson("grammar");
      const seen = new Set();
      let pos = n * 1000;
      for (const [jp, kana, en] of words) {
        const ta = tamil.get([jp, kana, en.toLowerCase()].join("|")) ?? "";
        add.run(
          level,
          unit,
          "word",
          jp,
          kana,
          en,
          ta,
          "",
          "",
          ++pos,
          0,
          vocab,
          n,
        );
        if (/[一-龯]/.test(jp) && !seen.has(jp)) {
          seen.add(jp);
          add.run(
            level,
            unit,
            "kanji",
            jp,
            kana,
            en,
            ta,
            "",
            "",
            pos,
            2,
            reading,
            n,
          );
        }
      }
      if (!seen.size || !grammar.length) throw Error("Incomplete lesson " + n);
      for (const [
        pattern,
        en,
        example,
        kana,
        translation,
        prompt,
        choices,
      ] of grammar) {
        const card = add.run(
          level,
          unit,
          "grammar",
          pattern,
          kana,
          en,
          "",
          example,
          translation,
          ++pos,
          0,
          patterns,
          n,
        );
        if (
          prompt.replace("（　）", choices[0]) !== example ||
          new Set(choices).size !== choices.length
        )
          throw Error("Check grammar in lesson " + n);
        // Studio uses one-based answers. Vary the correct slot before display shuffling.
        const answer = (pos % choices.length) + 1;
        choices.splice(answer - 1, 0, choices.shift());
        question.run(
          patterns,
          card.lastInsertRowid,
          prompt,
          JSON.stringify(choices),
          answer,
        );
      }
    }
    run("INSERT INTO flags VALUES ('minna1')");
  });
}
