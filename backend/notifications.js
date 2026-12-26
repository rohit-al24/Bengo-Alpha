import * as webpush from "web-push";
import { z } from "zod";
import { check } from "./ai.js";

const messages = [
  "一歩ずつ · One step at a time. Try a short lesson today.",
  "今日の挑戦 · Today’s challenge is to recall three words without hints.",
  "できるよ · You can do it! Try one grammar pattern in a sentence.",
  "復習しよう · Review a few words you missed last time.",
  "少しずつ · A few minutes of Japanese can make a difference.",
];
const subscription = z.object({
  endpoint: z
    .string()
    .max(2048)
    .url()
    .refine((value) => {
      if (!URL.canParse(value)) return false;
      const url = new URL(value);
      return (
        url.protocol === "https:" &&
        !url.username &&
        !url.password &&
        !url.port &&
        /^(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|([a-z0-9-]+\.)?notify\.windows\.com|([a-z0-9-]+\.)?push\.apple\.com)$/.test(
          url.hostname,
        )
      );
    }),
  keys: z.object({
    p256dh: z.string().regex(/^[\w-]{87}$/),
    auth: z.string().regex(/^[\w-]{22}$/),
  }),
});

export function notifications({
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
  send = webpush.sendNotification.bind(webpush),
}) {
  db.exec(`
 CREATE TABLE IF NOT EXISTS alert_keys(id INTEGER PRIMARY KEY,public TEXT,secret TEXT);
 CREATE TABLE IF NOT EXISTS alerts(id INTEGER PRIMARY KEY AUTOINCREMENT,uid INTEGER REFERENCES users(id) ON DELETE CASCADE,kind TEXT,title TEXT,body TEXT,actor INTEGER,room INTEGER,created INTEGER,seen INTEGER DEFAULT 0,dedupe TEXT,UNIQUE(uid,dedupe));
 CREATE INDEX IF NOT EXISTS alert_feed ON alerts(uid,id DESC);
 CREATE TABLE IF NOT EXISTS push_devices(endpoint TEXT PRIMARY KEY,session TEXT UNIQUE REFERENCES sessions(token) ON DELETE CASCADE,subscription TEXT NOT NULL);
 `);
  if (!one("SELECT 1 FROM alert_keys WHERE id=1")) {
    const pair = webpush.generateVAPIDKeys();
    run(
      "INSERT OR IGNORE INTO alert_keys VALUES(1,?,?)",
      pair.publicKey,
      vault.seal(pair.privateKey),
    );
  }
  const keys = one("SELECT * FROM alert_keys WHERE id=1");
  const unread = (uid) =>
    one("SELECT count(*) n FROM alerts WHERE uid=? AND seen=0", uid).n;
  const latest = (uid) =>
    one(
      "SELECT id,kind,title,body FROM alerts WHERE uid=? ORDER BY id DESC LIMIT 1",
      uid,
    ) ?? null;
  async function deliver(device, event, ttl) {
    try {
      await send(JSON.parse(device.subscription), JSON.stringify(event), {
        TTL: ttl,
        timeout: 10000,
        vapidDetails: {
          subject:
            env.PUSH_CONTACT || "https://github.com/rohit-al24/Bengo-Alpha",
          publicKey: keys.public,
          privateKey: vault.open(keys.secret),
        },
      });
    } catch (e) {
      if ([404, 410].includes(e.statusCode))
        run(
          "DELETE FROM push_devices WHERE endpoint=? AND session=?",
          device.endpoint,
          device.session,
        );
      else
        console.warn(
          "Push delivery failed",
          e.statusCode || e.code || "unavailable",
        );
    }
  }
  function notify(
    uid,
    kind,
    title,
    body,
    { actor = null, room = null, dedupe = null, ttl = 3600 } = {},
  ) {
    const result = run(
      "INSERT OR IGNORE INTO alerts(uid,kind,title,body,actor,room,created,dedupe) VALUES(?,?,?,?,?,?,?,?)",
      uid,
      kind,
      title,
      body,
      actor,
      room,
      now(),
      dedupe,
    );
    if (!result.changes) return;
    const event = { id: Number(result.lastInsertRowid), kind, title, body };
    for (const device of all(
      "SELECT d.* FROM push_devices d JOIN sessions s ON s.token=d.session JOIN users u ON u.id=s.uid WHERE u.active AND s.uid=? AND s.expires>?",
      uid,
      now(),
    ))
      void deliver(device, event, ttl);
  }
  function feed(u, req) {
    return {
      publicKey: keys.public,
      enabled: !!one("SELECT 1 FROM push_devices WHERE session=?", req.token),
      unread: unread(u.id),
      items: all(
        "SELECT id,kind,title,body,created,seen,room FROM alerts WHERE uid=? ORDER BY id DESC LIMIT 40",
        u.id,
      ),
    };
  }
  get("notifications", (u, b, req) => feed(u, req));
  post("notifications/read", (u, b) => {
    const through = z.number().int().nonnegative().parse(b.through);
    run("UPDATE alerts SET seen=1 WHERE uid=? AND id<=?", u.id, through);
    return { unread: unread(u.id) };
  });
  post("notifications/settings", () =>
    check(false, "Notifications are managed by BenGo.", 403),
  );
  post("notifications/device", (u, b, req) => {
    check(b.enabled !== false, "Notifications are managed by BenGo.", 403);
    {
      const sub = subscription.parse(b);
      check(
        Buffer.from(sub.keys.p256dh, "base64url")[0] === 4,
        "Invalid push subscription.",
      );
      run(
        "INSERT OR REPLACE INTO push_devices VALUES(?,?,?)",
        sub.endpoint,
        req.token,
        JSON.stringify(sub),
      );
    }
    return feed(u, req);
  });
  const times = new Map();
  function remind() {
    const hours = new Map();
    for (const u of all(
      "SELECT DISTINCT u.id,u.zone FROM users u JOIN sessions s ON s.uid=u.id WHERE s.expires>? AND u.active AND s.studio=0",
      now(),
    )) {
      if (!hours.has(u.zone)) {
        if (!times.has(u.zone))
          times.set(
            u.zone,
            new Intl.DateTimeFormat("en-GB", {
              hour: "2-digit",
              hourCycle: "h23",
              timeZone: u.zone,
            }),
          );
        hours.set(u.zone, Number(times.get(u.zone).format(now())));
      }
      const hour = hours.get(u.zone);
      if (hour !== 18 && hour !== 21) continue;
      const d = day(u);
      const key = (hour === 18 ? "practice:" : "streak:") + d;
      if (one("SELECT 1 FROM alerts WHERE uid=? AND dedupe=?", u.id, key))
        continue;
      const done = (date) =>
        one("SELECT 1 FROM test_days WHERE uid=? AND day=?", u.id, date);
      if (hour === 18 && new Date(d).getUTCDay() === 0) {
        const week = one(
          "SELECT sum(tries) n,sum(hits) h FROM journal WHERE uid=? AND day BETWEEN ? AND ? AND skill!='task'",
          u.id,
          addDays(d, -6),
          d,
        );
        if (week.n) {
          notify(
            u.id,
            "motivation",
            "Your week in Japanese",
            week.h +
              " correct from " +
              week.n +
              " attempts. Check your skill radar.",
            { dedupe: key, ttl: 1800 },
          );
          continue;
        }
      }
      if (done(d)) continue;
      if (hour === 18)
        notify(
          u.id,
          "motivation",
          "Your Japanese break",
          one("SELECT 1 FROM learning WHERE uid=? AND weak", u.id)
            ? "Try Memory Rescue to revisit your recent mistakes."
            : messages[
                (Math.floor(Date.parse(d) / 86400000) + u.id) % messages.length
              ],
          { dedupe: key, ttl: 1800 },
        );
      else if (done(addDays(d, -1)))
        notify(
          u.id,
          "streak",
          "Keep your streak alive",
          "Finish your daily mix before midnight.",
          { dedupe: key, ttl: 1800 },
        );
    }
    run("DELETE FROM alerts WHERE created<?", now() - 30 * 86400000);
  }
  return { notify, unread, latest, remind };
}
