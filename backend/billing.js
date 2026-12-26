import { razorpay } from "./razorpay.js";
import { randomBytes, createHmac } from "node:crypto";
import QRCode from "qrcode";
import { z } from "zod";
import { check } from "./ai.js";

const features = z
  .object({
    yuki: z.boolean(),
    arcade: z.boolean(),
    scenes: z.boolean(),
    story: z.boolean(),
    battle: z.boolean(),
  })
  .strict();
const positive = z.number().int().positive();
const money = z.number().int().min(100).max(1000000);
const months = [1, 3, 6, 12];
const percent = z.number().int().min(0).max(80);
const planSchema = z
  .object({
    id: positive.optional(),
    name: z.string().trim().min(2).max(45),
    price: z.number().int().min(0).max(1000000),
    discounts: z.array(percent).length(4),
    features,
    active: z.boolean(),
  })
  .strict();
const codeSchema = z
  .string()
  .trim()
  .toUpperCase()
  .regex(/^[A-Z0-9_-]{3,24}$/);
const random = () => randomBytes(12).toString("hex").toUpperCase();
export function plusMonths(at, n) {
  const d = new Date(at),
    day = d.getUTCDate();
  d.setUTCDate(1);
  d.setUTCMonth(d.getUTCMonth() + n);
  const end = new Date(d);
  end.setUTCMonth(end.getUTCMonth() + 1, 0);
  d.setUTCDate(Math.min(day, end.getUTCDate()));
  return +d;
}
export function billing({
  db,
  one,
  all,
  run,
  atomic,
  now,
  env,
  credit,
  verify,
  request,
  vault,
}) {
  const merchantSchema = z.object({
    vpa: z
      .string()
      .trim()
      .regex(
        /^[a-zA-Z0-9._-]{2,100}@[a-zA-Z0-9.-]{2,64}$/,
        "Enter the merchant UPI ID, such as shop@bank.",
      ),
    payee: z
      .string()
      .trim()
      .min(1)
      .max(60)
      .regex(
        /^[^\u0000-\u001f\u007f]+$/u,
        "Enter a single-line merchant name.",
      ),
    mc: z
      .string()
      .trim()
      .regex(/^\d{4}$/, "Enter the four-digit merchant category code."),
    enabled: z.boolean(),
  });
  const paused = () => !!one("SELECT 1 FROM flags WHERE name='paymentsPaused'");
  const serverPause = env.PAYMENTS_PAUSED === "true";
  function merchant() {
    const row = one("SELECT * FROM merchant_setup WHERE id=1");
    const values = row
      ? { ...row, enabled: !!row.enabled }
      : {
          vpa: env.UPI_VPA || "",
          payee: env.UPI_MERCHANT || "",
          mc: env.UPI_MCC || "",
          enabled: env.BILLING_ENABLED === "true",
        };
    const parsed = merchantSchema.safeParse(values);
    return {
      ...(parsed.success ? parsed.data : values),
      ready: parsed.success,
      version: row?.version ?? 0,
    };
  }
  const accepting = (m = merchant()) =>
    !fullFree() && m.ready && m.enabled && !serverPause && !paused();
  const digest = (value) =>
    createHmac("sha256", env.APP_SECRET)
      .update("upi:" + value)
      .digest("hex");
  db.exec(`
 CREATE TABLE IF NOT EXISTS free_access(id INTEGER PRIMARY KEY CHECK(id=1), started INTEGER NOT NULL);
 CREATE TABLE IF NOT EXISTS merchant_setup(id INTEGER PRIMARY KEY CHECK(id=1),vpa TEXT NOT NULL,payee TEXT NOT NULL,mc TEXT NOT NULL,enabled INTEGER NOT NULL,version INTEGER NOT NULL);
 CREATE TABLE IF NOT EXISTS packs(id INTEGER PRIMARY KEY,body TEXT NOT NULL);
 CREATE TABLE IF NOT EXISTS promos(code TEXT PRIMARY KEY,percent INTEGER,expires INTEGER,cap INTEGER,active INTEGER);
 CREATE TABLE IF NOT EXISTS invites(uid INTEGER PRIMARY KEY,code TEXT UNIQUE);
 CREATE TABLE IF NOT EXISTS orders(id TEXT PRIMARY KEY,uid INTEGER NOT NULL,created INTEGER NOT NULL,expires INTEGER NOT NULL,status TEXT NOT NULL,quote TEXT NOT NULL,promo TEXT,referrer INTEGER,utr TEXT,last4 TEXT,reviewer INTEGER,reviewed INTEGER,validUntil INTEGER);
 CREATE UNIQUE INDEX IF NOT EXISTS one_payment ON orders(uid) WHERE status IN ('open','review');
 CREATE UNIQUE INDEX IF NOT EXISTS bank_receipt ON orders(utr) WHERE status='paid';
 CREATE INDEX IF NOT EXISTS payment_user ON orders(uid,created DESC);
 CREATE INDEX IF NOT EXISTS payment_promo ON orders(promo,status);
 CREATE TABLE IF NOT EXISTS subscriptions(uid INTEGER PRIMARY KEY,pack INTEGER NOT NULL,expires INTEGER NOT NULL);
 CREATE TABLE IF NOT EXISTS billing_log(id INTEGER PRIMARY KEY,at INTEGER,actor INTEGER,event TEXT,detail TEXT);
 `);
  if (!one("SELECT id FROM packs LIMIT 1"))
    atomic(() => {
      for (const [name, price, yuki, arcade, scenes, story, battle] of [
        ["Starter", 0, false, false, false, false, false],
        ["Explorer", 14900, false, true, true, false, true],
        ["Fluent", 29900, true, true, true, true, true],
      ])
        run(
          "INSERT INTO packs(body) VALUES(?)",
          JSON.stringify({
            name,
            price,
            discounts: price ? [0, 10, 15, 25] : [0, 0, 0, 0],
            features: { yuki, arcade, scenes, story, battle },
            active: true,
          }),
        );
    });
  function audit(u, event, detail) {
    run(
      "INSERT INTO billing_log(at,actor,event,detail) VALUES(?,?,?,?)",
      now(),
      u.id,
      event,
      JSON.stringify(detail),
    );
  }
  const unpack = (r) => r && { ...JSON.parse(r.body), id: r.id };
  const pack = (id) => unpack(one("SELECT * FROM packs WHERE id=?", id));
  const packs = () => all("SELECT * FROM packs ORDER BY id").map(unpack);
  // Upgrade untouched Starter defaults once. Preserve Studio-customized packs.
  atomic(() => {
    if (
      run("INSERT OR IGNORE INTO flags(name) VALUES('starterCoreOnly')").changes
    ) {
      const starter = pack(1);
      if (
        starter.name === "Starter" &&
        starter.features.arcade &&
        !Object.entries(starter.features).some(
          ([key, value]) => key !== "arcade" && value,
        ) &&
        !one(
          "SELECT 1 FROM billing_log WHERE event='pack' AND json_extract(detail,'$.id')=1",
        )
      )
        run(
          "UPDATE packs SET body=json_set(body,'$.features.arcade',json('false')) WHERE id=1",
        );
    }
  });
  // Keep membership time independent of checkout, promo and session deadlines.
  const freeSince = () =>
    one("SELECT started FROM free_access WHERE id=1")?.started;
  const fullFree = () => freeSince() != null;
  const membershipNow = () => freeSince() ?? now();
  const requireBilling = () =>
    check(
      !fullFree(),
      "BenGo is free for everyone. No payment is needed.",
      409,
    );
  const rz = razorpay({
    fullFree,
    membershipNow,
    db,
    one,
    run,
    atomic,
    now,
    request,
    vault,
    verify,
    audit,
    plusMonths,
  });
  function current(u) {
    if (fullFree())
      return {
        enabled: false,
        fullFree: true,
        accepting: false,
        sandbox: false,
        id: 0,
        name: "Full access",
        expires: null,
        features: Object.fromEntries(
          Object.keys(features.shape).map((key) => [key, true]),
        ),
      };
    const sub =
      rz.active(u.id) ||
      one("SELECT * FROM subscriptions WHERE uid=? AND expires>?", u.id, now());
    const p = pack(sub?.pack ?? 1);
    return {
      enabled: true,
      sandbox: rz.forUser(u.id),
      accepting: rz.forUser(u.id) || accepting(),
      id: p.id,
      name: p.name,
      expires: sub?.expires ?? null,
      features: p.features,
    };
  }
  function requireFeature(u, key) {
    check(
      current(u).features[key],
      "This feature needs a different pack. Open Membership in your profile.",
      403,
    );
  }
  const roomKey = (type) =>
    type === "royale" ? "battle" : type === "story" ? "story" : "arcade";
  const gateRoom = (u, type) => {
    const key = roomKey(type);
    if (key) requireFeature(u, key);
  };
  const expire = () =>
    run(
      "UPDATE orders SET status='expired' WHERE status='open' AND expires<=?",
      now(),
    );
  const activeOrder = (uid) =>
    one(
      "SELECT * FROM orders WHERE uid=? AND status IN ('open','review')",
      uid,
    );
  function quote(u, b) {
    const p = pack(positive.parse(b.pack)),
      n = positive.parse(b.months);
    check(
      p?.active && p.price && months.includes(n),
      "Select an available paid pack and term.",
    );
    const sub = current(u);
    check(
      sub.id === 1 || sub.id === p.id,
      "Renew your current pack or wait until it expires to switch.",
      409,
    );
    const base = p.price * n,
      termDiscount = Math.round((base * p.discounts[months.indexOf(n)]) / 100);
    const code = b.code ? codeSchema.parse(b.code) : null;
    let promo = null,
      referrer = null,
      rate = 0;
    if (code?.startsWith("REF-")) {
      referrer = one(
        "SELECT i.uid FROM invites i JOIN users u ON u.id=i.uid WHERE i.code=? AND u.active",
        code,
      )?.uid;
      check(
        referrer &&
          referrer !== u.id &&
          !one("SELECT 1 FROM orders WHERE uid=? AND status='paid'", u.id),
        "Use another learner’s referral on your first payment only.",
      );
      rate = 10;
    } else if (code) {
      const offer = one(
        "SELECT * FROM promos WHERE code=? AND active AND expires>?",
        code,
        now(),
      );
      check(offer, "Invalid or expired promo code.");
      const used = one(
        "SELECT count(*) n,sum(uid=?) mine FROM orders WHERE promo=? AND status IN ('paid','open','review')",
        u.id,
        code,
      );
      check(
        !used.mine && used.n < offer.cap,
        "Code already used or fully reserved.",
        409,
      );
      promo = code;
      rate = offer.percent;
    }
    const savings = Math.round(((base - termDiscount) * rate) / 100);
    const amount = base - termDiscount - savings;
    check(amount >= 100, "Minimum payable amount is ₹1.");
    return {
      promo,
      referrer,
      details: {
        pack: p.id,
        name: p.name,
        months: n,
        code,
        base,
        termDiscount,
        savings,
        amount,
        features: p.features,
      },
    };
  }
  function publicOrder(o) {
    if (!o) return null;
    const { id, created, expires, status, last4, validUntil } = o;
    return {
      id,
      created,
      expires,
      status,
      last4,
      validUntil,
      ...JSON.parse(o.quote),
    };
  }
  async function checkout(row) {
    const result = publicOrder(row);
    if (result?.status !== "open" || !accepting()) return result;
    const uri =
      "upi://pay?" +
      Object.entries({
        pa: result.vpa,
        pn: result.payee,
        mc: result.mc,
        tr: row.id,
        tn: "BenGo " + row.id,
        am: (result.amount / 100).toFixed(2),
        cu: "INR",
      })
        .map(([k, v]) => k + "=" + encodeURIComponent(v))
        .join("&");
    const qr = await QRCode.toDataURL(uri, {
      width: 420,
      margin: 4,
      errorCorrectionLevel: "M",
    });
    requireBilling();
    return {
      ...result,
      uri,
      qr: qr.split(",")[1],
    };
  }
  function learner(get, post) {
    rz.learner(post);
    get("membership", async (u) => {
      if (fullFree())
        return {
          current: current(u),
          plans: [],
          orders: [],
          pending: null,
          referrals: 0,
        };
      expire();
      run(
        "INSERT OR IGNORE INTO invites(uid,code) VALUES(?,?)",
        u.id,
        "REF-" + random().slice(0, 10),
      );
      return {
        current: current(u),
        plans: packs().filter((p) => p.active || p.id === current(u).id),
        referral: one("SELECT code FROM invites WHERE uid=?", u.id)?.code,
        referrals: one(
          "SELECT count(*) n FROM orders WHERE referrer=? AND status='paid'",
          u.id,
        ).n,
        orders: all(
          "SELECT * FROM orders WHERE uid=? ORDER BY created DESC,rowid DESC LIMIT 20",
          u.id,
        ).map(publicOrder),
        pending: rz.pending(u.id) ?? (await checkout(activeOrder(u.id))),
      };
    });
    post("membership/quote", (u, b) => {
      requireBilling();
      expire();
      const details = quote(u, b).details;
      const begins = current(u).expires ?? now();
      return {
        ...details,
        begins,
        ends: plusMonths(begins, details.months),
        sandbox: rz.forUser(u.id),
        accepting: rz.forUser(u.id) || accepting(),
        configured: merchant().ready,
      };
    });
    post("membership/order", async (u, b) => {
      requireBilling();
      expire();
      check(
        !!b.sandbox === rz.forUser(u.id),
        "Checkout mode changed. Refresh and review again.",
        409,
      );
      if (rz.forUser(u.id)) {
        const { details } = quote(u, b);
        check(details.amount === b.amount, "Review the updated price.", 409);
        return rz.create(u, details);
      }
      const row = atomic(() => {
        const setup = merchant();
        check(accepting(setup), "New payments are paused.", 409);
        const { vpa, payee, mc } = setup;
        check(!activeOrder(u.id), "Resume the current order first.", 409);
        const { promo, referrer, details } = quote(u, b);
        check(
          details.amount === b.amount,
          "Price changed. Review the updated amount.",
          409,
        );
        const id = "BG" + random(),
          created = now();
        run(
          "INSERT INTO orders(id,uid,created,expires,status,quote,promo,referrer) VALUES(?,?,?,?,'open',?,?,?)",
          id,
          u.id,
          created,
          created + 1800000,
          JSON.stringify({ ...details, vpa, payee, mc }),
          promo,
          referrer,
        );
        audit(u, "order", { id, amount: details.amount });
        return activeOrder(u.id);
      });
      return checkout(row);
    });
    post("membership/receipt", (u, b) => {
      requireBilling();
      expire();
      return atomic(() => {
        const row = activeOrder(u.id);
        check(
          row && row.id === b.id && row.status === "open",
          "No open order. Refresh your membership.",
          409,
        );
        if (b.cancel === true) {
          run("UPDATE orders SET status='cancelled' WHERE id=?", row.id);
          audit(u, "cancel", { id: row.id });
          return { ok: true };
        }
        const utr = z
          .string()
          .trim()
          .regex(/^\d{12}$/)
          .parse(b.utr);
        run(
          "UPDATE orders SET status='review',utr=?,last4=? WHERE id=?",
          digest(utr),
          utr.slice(-4),
          row.id,
        );
        audit(u, "submitted", { id: row.id });
        return { ok: true };
      });
    });
  }
  function admin(get, post) {
    rz.admin(post);
    post("admin/payments/setup", (u, b) => {
      const m = merchantSchema.parse(b);
      check(
        verify(
          z.string().min(1).max(120).parse(b.password),
          one("SELECT hash FROM users WHERE id=?", u.id).hash,
        ),
        "Check your Studio password.",
        403,
      );
      check(
        !m.enabled || b.confirmed === true,
        "Confirm the merchant details before enabling collection.",
      );
      return atomic(() => {
        const prev = merchant();
        check(
          prev.version === b.version,
          "Setup changed. Refresh before saving.",
          409,
        );
        expire();
        if (prev.vpa !== m.vpa || prev.payee !== m.payee || prev.mc !== m.mc)
          check(
            !one("SELECT 1 FROM orders WHERE status='open'"),
            "Pause new payments and wait for open orders to finish or expire before changing the merchant.",
            409,
          );
        run(
          "INSERT OR REPLACE INTO merchant_setup VALUES(1,?,?,?,?,?)",
          m.vpa,
          m.payee,
          m.mc,
          Number(m.enabled),
          prev.version + 1,
        );
        audit(u, "merchant setup", {
          enabled: m.enabled,
          version: prev.version + 1,
        });
        return { ok: true };
      });
    });
    post("admin/payments/free-access", (u, b) =>
      atomic(() => {
        const enabled = z.boolean().parse(b.enabled);
        const started = freeSince();
        if (enabled === (started != null)) return { ok: true };
        const at = now();
        if (enabled) {
          run("INSERT INTO free_access VALUES(1,?)", at);
          run("UPDATE rzp_tests SET status='expired' WHERE status='open'");
        } else {
          const duration = Math.max(0, at - started);
          run(
            "UPDATE subscriptions SET expires=expires+? WHERE expires>?",
            duration,
            started,
          );
          run(
            "UPDATE rzp_tests SET validUntil=validUntil+? WHERE status='simulated' AND validUntil>?",
            duration,
            started,
          );
          run("DELETE FROM free_access WHERE id=1");
        }
        audit(u, enabled ? "free access started" : "free access ended", {
          started: started ?? at,
          at,
        });
        return { ok: true };
      }),
    );
    post("admin/payments/pause", (u, b) =>
      atomic(() => {
        const pause = z.boolean().parse(b.paused);
        run(
          pause
            ? "INSERT OR IGNORE INTO flags(name) VALUES('paymentsPaused')"
            : "DELETE FROM flags WHERE name='paymentsPaused'",
        );
        audit(u, pause ? "pause" : "resume", {});
        return { ok: true };
      }),
    );
    get("admin/payments", (_, b, req) => {
      expire();
      const page = z.coerce
        .number()
        .int()
        .min(0)
        .max(100000)
        .parse(req.query.page ?? 0);
      const rows = all(
        "SELECT o.*,u.username FROM orders o JOIN users u ON u.id=o.uid ORDER BY (o.status='review') DESC,o.created DESC,o.rowid DESC LIMIT 26 OFFSET ?",
        page * 25,
      );
      const setup = merchant();
      return {
        razorpay: rz.settings() ?? null,
        setup,
        serverPause,
        paused: paused(),
        freeSince: freeSince() ?? null,
        enabled: !fullFree(),
        accepting: accepting(),
        ready: setup.ready,
        vpa: setup.vpa,
        payee: setup.payee,
        plans: packs(),
        promos: all(
          "SELECT p.*,(SELECT count(*) FROM orders WHERE promo=p.code AND status='paid') used FROM promos p ORDER BY expires DESC",
        ),
        totals: one(
          "SELECT coalesce(sum(CASE WHEN status='paid' THEN json_extract(quote,'$.amount') ELSE 0 END),0) gross,count(*) FILTER(WHERE status='review') waiting,(SELECT count(*) FROM subscriptions WHERE expires>?) members FROM orders",
          membershipNow(),
        ),
        more: rows.length > 25,
        orders: rows.slice(0, 25).map((r) => ({
          ...publicOrder(r),
          username: r.username,
          reviewer: r.reviewer,
        })),
        events: all("SELECT * FROM billing_log ORDER BY id DESC LIMIT 30"),
      };
    });
    post("admin/payments/plan", (u, b) =>
      atomic(() => {
        const { id, ...p } = planSchema.parse(b);
        if (id) check(pack(id), "Unknown pack.");
        if (id === 1)
          check(p.price === 0 && p.active, "Keep Starter free and active.");
        else money.parse(p.price);
        check(
          !packs().some(
            (x) => x.id !== id && x.name.toLowerCase() === p.name.toLowerCase(),
          ),
          "Pack name already exists.",
        );
        const key =
          id ??
          Number(
            run("INSERT INTO packs(body) VALUES(?)", JSON.stringify(p))
              .lastInsertRowid,
          );
        if (id)
          run("UPDATE packs SET body=? WHERE id=?", JSON.stringify(p), id);
        audit(u, "pack", { id: key, ...p });
        return { id: key };
      }),
    );
    post("admin/payments/promo", (u, b) =>
      atomic(() => {
        const code = codeSchema.parse(b.code);
        check(!code.startsWith("REF-"), "REF- is reserved for referrals.");
        const rate = percent.min(1).parse(b.percent),
          end = positive.parse(b.expires),
          cap = positive.max(100000).parse(b.cap),
          active = z.boolean().parse(b.active);
        check(!active || end > now(), "Choose a future expiry.");
        run(
          "INSERT OR REPLACE INTO promos VALUES(?,?,?,?,?)",
          code,
          rate,
          end,
          cap,
          Number(active),
        );
        audit(u, "promo", { code, rate, end, cap, active });
        return { ok: true };
      }),
    );
    post("admin/payments/review", (u, b) =>
      atomic(() => {
        const row = one(
          "SELECT * FROM orders WHERE id=?",
          z.string().max(30).parse(b.id),
        );
        check(
          row?.status === "review",
          "Already processed or not submitted.",
          409,
        );
        check(
          row.uid !== u.id && row.referrer !== u.id,
          "An independent administrator must review this payment.",
          403,
        );
        const approve = z.boolean().parse(b.approve),
          q = JSON.parse(row.quote);
        let end = null;
        if (approve) {
          check(
            b.confirmed === true &&
              b.amount === q.amount &&
              digest(
                z
                  .string()
                  .regex(/^\d{12}$/)
                  .parse(b.utr),
              ) === row.utr,
            "Bank reference or amount did not match.",
          );
          check(
            !one("SELECT 1 FROM orders WHERE utr=? AND status='paid'", row.utr),
            "Bank reference already used.",
            409,
          );
          // A receipt submitted before the switch can still be verified.
          const anchor = membershipNow();
          const sub = one(
            "SELECT expires FROM subscriptions WHERE uid=? AND expires>?",
            row.uid,
            anchor,
          );
          end = plusMonths(sub?.expires ?? anchor, q.months);
          run(
            "INSERT OR REPLACE INTO subscriptions VALUES(?,?,?)",
            row.uid,
            q.pack,
            end,
          );
          if (row.referrer) credit({ id: row.referrer }, 100);
        }
        run(
          "UPDATE orders SET status=?,reviewed=?,reviewer=?,validUntil=? WHERE id=?",
          approve ? "paid" : "rejected",
          now(),
          u.id,
          end,
          row.id,
        );
        audit(u, approve ? "verified" : "rejected", {
          id: row.id,
          amount: q.amount,
          end,
        });
        return { ok: true, validUntil: end };
      }),
    );
  }
  return { learner, admin, current, requireFeature, gateRoom, mount: rz.mount };
}
