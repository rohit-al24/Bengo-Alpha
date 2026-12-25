import { check } from "./ai.js";
// Shared calendar for a pair even if their profile time zones differ.
const offset = 330 * 60000;
export function stories({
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
}) {
  db.exec(`
 CREATE TABLE IF NOT EXISTS test_days(uid INTEGER,day TEXT,PRIMARY KEY(uid,day));
 CREATE TABLE IF NOT EXISTS word_stories(id INTEGER PRIMARY KEY,author INTEGER,recipient INTEGER,day TEXT,card TEXT,created INTEGER,UNIQUE(author,recipient,day));
 CREATE INDEX IF NOT EXISTS story_feed ON word_stories(day,recipient,author);
 CREATE TABLE IF NOT EXISTS story_views(story INTEGER,viewer INTEGER,opened INTEGER,answered INTEGER,correct INTEGER,choice INTEGER,PRIMARY KEY(story,viewer));
 CREATE TABLE IF NOT EXISTS relays(sender INTEGER,recipient INTEGER,day TEXT,PRIMARY KEY(sender,recipient,day));
 `);
  const today = () => new Date(now() + offset).toISOString().slice(0, 10);
  const reset = () => Date.parse(addDays(today(), 1)) - offset;
  function feed(u, people) {
    const d = today();
    const sent = all(
      "SELECT id,recipient,card FROM word_stories WHERE author=? AND day=?",
      u.id,
      d,
    );
    const inbox = all(
      `SELECT s.id,s.author,s.recipient,v.opened,v.answered,v.correct FROM word_stories s LEFT JOIN story_views v ON s.id=v.story AND v.viewer=? WHERE s.day=? AND s.recipient IN(0,?) AND s.author IN (SELECT CASE WHEN sender=? THEN receiver ELSE sender END FROM friends WHERE state='accepted' AND (sender=? OR receiver=?))`,
      u.id,
      d,
      u.id,
      u.id,
      u.id,
      u.id,
    );
    const accepted = people.filter((p) => p.state === "accepted");
    for (const p of accepted) {
      const dates = all(
        "SELECT a.day FROM relays a JOIN relays b ON a.day=b.day AND a.sender=b.recipient AND a.recipient=b.sender WHERE a.sender=? AND a.recipient=? ORDER BY a.day DESC",
        u.id,
        p.id,
      );
      let start = dates[0]?.day === d ? d : addDays(d, -1),
        count = 0;
      for (const row of dates) {
        if (row.day !== addDays(start, -count)) break;
        count++;
      }
      const did = (a, b) =>
        !!one(
          "SELECT 1 FROM relays WHERE sender=? AND recipient=? AND day=?",
          a,
          b,
          d,
        );
      p.relay = {
        days: count,
        you: did(u.id, p.id),
        them: did(p.id, u.id),
        sent: sent.find((s) => s.recipient === p.id)?.id,
        stories: inbox.filter((x) => x.author === p.id),
      };
    }
    const mine = sent.find((x) => !x.recipient);
    return {
      day: d,
      reset: reset(),
      mine: mine ? { id: mine.id, jp: JSON.parse(mine.card).item.jp } : null,
    };
  }
  function postWord(u, b) {
    const recipient = b.uid == null ? 0 : id.parse(b.uid);
    if (recipient)
      check(connected(u.id, recipient), "Send to an accepted friend.", 403);
    const x = one(
      "SELECT id,jp,kana,en,ta,level,kind FROM content WHERE active AND kind='word' AND id=?",
      id.parse(b.item),
    );
    check(x && x.level === u.level, "Pick a word from your current level.");
    const pool = all(
      "SELECT id,jp,kana,en,ta,level,kind FROM content WHERE active AND kind='word' AND level=? AND bank=0",
      x.level,
    );
    const [card] = questions([x], pool);
    const result = run(
      "INSERT OR IGNORE INTO word_stories(author,recipient,day,card,created) VALUES(?,?,?,?,?)",
      u.id,
      recipient,
      today(),
      JSON.stringify(card),
      now(),
    );
    check(result.changes, "Already shared today.", 409);
    return { id: result.lastInsertRowid };
  }
  function open(u, b, answer = false) {
    return atomic(() => {
      const s = one(
        "SELECT * FROM word_stories WHERE id=? AND day=?",
        id.parse(b.id),
        today(),
      );
      check(
        s &&
          (!s.recipient || s.recipient === u.id) &&
          connected(u.id, s.author) &&
          one("SELECT active FROM users WHERE id=?", s.author)?.active,
        "Challenge expired or unavailable.",
        403,
      );
      const { item, options } = JSON.parse(s.card);
      const t = now();
      if (!answer)
        run(
          "INSERT OR IGNORE INTO story_views(story,viewer,opened) VALUES(?,?,?)",
          s.id,
          u.id,
          t,
        );
      if (answer) {
        check(
          options.some((o) => o.id === b.choice),
          "Invalid choice.",
        );
        const ok = b.choice === item.id;
        check(
          run(
            "UPDATE story_views SET answered=?,correct=?,choice=? WHERE story=? AND viewer=? AND answered IS NULL",
            t,
            Number(ok),
            b.choice,
            s.id,
            u.id,
          ).changes,
          "Open the story first. Only the first answer counts.",
          409,
        );
        run(
          "INSERT OR IGNORE INTO relays VALUES(?,?,?)",
          u.id,
          s.author,
          s.day,
        );
      }
      const v = one(
        "SELECT * FROM story_views WHERE viewer=? AND story=?",
        u.id,
        s.id,
      );
      return {
        id: s.id,
        author: s.author,
        jp: item.jp,
        kana: item.kana,
        level: item.level,
        opened: v.opened,
        ...(v.answered != null
          ? { item, correct: !!v.correct, elapsed: v.answered - v.opened }
          : { options: options.map(({ id, en, ta }) => ({ id, en, ta })) }),
      };
    });
  }
  function reports(u) {
    const list = all(
      "SELECT * FROM word_stories WHERE author=? AND day>=? ORDER BY id DESC",
      u.id,
      addDays(today(), -6),
    );
    return {
      posts: list.map((s) => {
        const viewers = all(
          "SELECT u.id,u.username,u.avatar,(SELECT ref FROM portraits WHERE uid=u.id) portrait,u.name,u.level,v.correct,v.answered-v.opened elapsed FROM story_views v JOIN users u ON u.id=v.viewer WHERE v.story=? AND u.active ORDER BY v.opened",
          s.id,
        ).filter((v) => connected(u.id, v.id));
        return {
          id: s.id,
          day: s.day,
          recipient: s.recipient,
          item: JSON.parse(s.card).item,
          viewers,
        };
      }),
    };
  }
  return { feed, postWord, open, reports };
}
