import { DatabaseSync } from "node:sqlite";
import { readFileSync } from "node:fs";
import { randomBytes, scryptSync, timingSafeEqual } from "node:crypto";
export function password(value, salt = randomBytes(16).toString("hex")) {
  return salt + ":" + scryptSync(value, salt, 64).toString("hex");
}
export function verify(value, hash) {
  return timingSafeEqual(
    Buffer.from(password(value, hash.split(":")[0])),
    Buffer.from(hash),
  );
}
export function open(path) {
  const db = new DatabaseSync(path);
  const all = (q, ...p) => db.prepare(q).all(...p),
    one = (q, ...p) => db.prepare(q).get(...p),
    run = (q, ...p) => db.prepare(q).run(...p);
  db.exec(`
 PRAGMA journal_mode=WAL;
 PRAGMA foreign_keys=ON;
 PRAGMA busy_timeout=5000;
 CREATE TABLE IF NOT EXISTS users(id INTEGER PRIMARY KEY,username TEXT UNIQUE COLLATE NOCASE,hash TEXT,name TEXT,role TEXT DEFAULT 'student',active INTEGER DEFAULT 1,level TEXT DEFAULT 'N5',target TEXT DEFAULT 'N3',lang TEXT DEFAULT 'Both',zone TEXT DEFAULT 'Asia/Kolkata',xp INTEGER DEFAULT 0);
 CREATE TABLE IF NOT EXISTS sessions(token TEXT PRIMARY KEY,uid INTEGER REFERENCES users(id),expires INTEGER);
 CREATE TABLE IF NOT EXISTS settings(id INTEGER PRIMARY KEY,secret TEXT DEFAULT '',model TEXT DEFAULT 'gpt-5.4-mini',speech TEXT DEFAULT 'gpt-transcribe');
 INSERT OR IGNORE INTO settings(id) VALUES (1);
 CREATE TABLE IF NOT EXISTS content(id INTEGER PRIMARY KEY,level TEXT,unit TEXT,kind TEXT,jp TEXT,kana TEXT,en TEXT,ta TEXT,example TEXT,exampleEn TEXT,exampleTa TEXT,active INTEGER DEFAULT 1);
 CREATE TABLE IF NOT EXISTS learning(uid INTEGER,cid INTEGER,stage INTEGER DEFAULT 0,due TEXT,misses INTEGER DEFAULT 0,last TEXT,passed INTEGER DEFAULT 0,PRIMARY KEY(uid,cid));
 CREATE TABLE IF NOT EXISTS days(uid INTEGER,day TEXT,PRIMARY KEY(uid,day));
 CREATE TABLE IF NOT EXISTS friends(sender INTEGER,receiver INTEGER,state TEXT,PRIMARY KEY(sender,receiver));
 CREATE TABLE IF NOT EXISTS rooms(id INTEGER PRIMARY KEY,owner INTEGER,type TEXT,scene TEXT,state TEXT DEFAULT 'waiting',turn INTEGER DEFAULT 0,data TEXT DEFAULT '{}',created INTEGER);
 CREATE TABLE IF NOT EXISTS members(room INTEGER,uid INTEGER,joined INTEGER DEFAULT 0,seat INTEGER,PRIMARY KEY(room,uid));
 CREATE TABLE IF NOT EXISTS answers(room INTEGER,turn INTEGER,uid INTEGER,correct INTEGER,PRIMARY KEY(room,turn,uid));
 CREATE TABLE IF NOT EXISTS quizzes(id INTEGER PRIMARY KEY,uid INTEGER,mode TEXT,day TEXT,items TEXT,answers TEXT DEFAULT '[]',done INTEGER DEFAULT 0);
 CREATE TABLE IF NOT EXISTS messages(id INTEGER PRIMARY KEY,sender INTEGER,receiver INTEGER,body TEXT);
 CREATE INDEX IF NOT EXISTS messages_pair ON messages(sender,receiver,id);
 CREATE TABLE IF NOT EXISTS flags(name TEXT PRIMARY KEY);
 `);

  if (!one("SELECT name FROM flags WHERE name='catalog2'")) {
    const legacy = one("SELECT name FROM flags WHERE name='seed1'");
    db.exec("BEGIN IMMEDIATE");
    try {
      db.exec(`
        ALTER TABLE content ADD COLUMN ref TEXT;
        ALTER TABLE content ADD COLUMN bank INTEGER DEFAULT 0;
        ALTER TABLE content ADD COLUMN position INTEGER DEFAULT 1000000;
        ALTER TABLE learning ADD COLUMN studied INTEGER DEFAULT 0;
        UPDATE learning SET studied=1;
        ALTER TABLE quizzes ADD COLUMN setKey TEXT;
        ALTER TABLE quizzes ADD COLUMN claimed INTEGER DEFAULT 0;
        CREATE UNIQUE INDEX content_ref ON content(ref) WHERE ref IS NOT NULL;
        CREATE INDEX content_course ON content(active,level,bank,kind,position);
        CREATE INDEX quiz_lookups ON quizzes(uid,mode,day);
        CREATE UNIQUE INDEX one_quiz_per_set ON quizzes(uid,setKey) WHERE setKey IS NOT NULL;
        CREATE INDEX recall_queue ON learning(uid,due);
        CREATE INDEX member_rooms ON members(uid,room);
        CREATE INDEX incoming ON friends(receiver,state);
      `);
      const lines = (name) =>
        readFileSync(
          new URL("./data/" + name + ".txt", import.meta.url),
          "utf8",
        )
          .replace(/^\uFEFF/, "")
          .trimEnd()
          .split(/\r?\n/);
      const map = new Map(
        lines("core-map")
          .map((x) => x.split("|"))
          .map(([jp, prev, level, ref, oldUnit]) => [
            jp,
            { prev, ref: ref === "Supplement" ? null : ref, oldUnit },
          ]),
      );
      const insert = db.prepare(
        "INSERT INTO content(level,unit,kind,jp,kana,en,ta,example,exampleEn,exampleTa,position,ref,bank) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?)",
      );
      let order = 0;
      for (const level of ["N5", "N4", "N3", "N2", "N1"]) {
        let unit,
          kind = "word";
        for (const row of lines(level)) {
          if (row === "#Grammar") {
            kind = "grammar";
            unit = "Patterns";
            continue;
          }
          if (!row.includes("|")) {
            unit = row;
            continue;
          }
          const [jp, kana, en, ta, ex = "", exEn = "", exTa = ""] =
            row.split("|");
          order++;
          const info = kind === "word" ? map.get(jp) : null;
          if (legacy && (kind === "grammar" || info?.prev)) {
            // Match original rows only. Preserve identity, activity, edited content
            // and study history. Don't overwrite a staff member's reclassification.
            const old = one(
              "SELECT * FROM content WHERE id<=186 AND kind=? AND jp=? AND kana=?",
              kind,
              jp,
              kana,
            );
            if (
              old &&
              old.level === (info?.prev || level) &&
              old.unit === (info?.oldUnit || unit)
            ) {
              run(
                "UPDATE content SET level=?,unit=?,position=?,ref=? WHERE id=?",
                level,
                unit,
                order,
                info?.ref ?? null,
                old.id,
              );
            }
          } else
            insert.run(
              level,
              unit,
              kind,
              jp,
              kana,
              en,
              ta,
              ex,
              exEn,
              exTa,
              order,
              info?.ref ?? null,
              0,
            );
        }
      }
      for (const row of lines("bank")) {
        const [ref, level, unit, jp, kana, en, ta = ""] = row.split("|");
        insert.run(
          level,
          unit,
          "word",
          jp,
          kana,
          en,
          ta,
          "",
          "",
          "",
          ++order,
          ref,
          1,
        );
      }
      run("INSERT OR IGNORE INTO flags VALUES ('seed1'),('catalog2')");
      db.exec("COMMIT");
    } catch (e) {
      db.exec("ROLLBACK");
      throw e;
    }
  }
  if (!one("SELECT name FROM flags WHERE name='profiles3'")) {
    db.exec(`BEGIN IMMEDIATE;
      ALTER TABLE users ADD COLUMN email TEXT COLLATE NOCASE;
      ALTER TABLE users ADD COLUMN avatar INTEGER NOT NULL DEFAULT 0;
      CREATE UNIQUE INDEX contact_email ON users(email) WHERE email IS NOT NULL;
      INSERT INTO flags VALUES ('profiles3');
      COMMIT;`);
  }
  if (!one("SELECT 1 FROM pragma_table_info('sessions') WHERE name='studio'"))
    db.exec(
      "ALTER TABLE sessions ADD COLUMN studio INTEGER NOT NULL DEFAULT 0",
    );
  return { db, all, one, run };
}
