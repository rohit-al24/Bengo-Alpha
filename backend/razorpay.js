import { createHmac, timingSafeEqual, randomBytes } from "node:crypto";
import { z } from "zod";
import { check } from "./ai.js";
import express from "express";
import { rateLimit } from "express-rate-limit";

// Sandbox records never enter real orders, subscription, referral or revenue tables.
export function razorpay({
  db,
  one,
  run,
  atomic,
  now,
  fullFree,
  membershipNow,
  request = fetch,
  vault,
  verify,
  audit,
  plusMonths,
}) {
  db.exec(`
 CREATE TABLE IF NOT EXISTS rzp_test_config(id INTEGER PRIMARY KEY CHECK(id=1),uid INTEGER, sealed TEXT);
 CREATE TABLE IF NOT EXISTS rzp_tests(id TEXT PRIMARY KEY,uid INTEGER,remote TEXT UNIQUE,payment TEXT UNIQUE,created INTEGER,expires INTEGER,quote TEXT,status TEXT,validUntil INTEGER);
 CREATE UNIQUE INDEX IF NOT EXISTS rzp_one_open ON rzp_tests(uid) WHERE status='open';
 CREATE TABLE IF NOT EXISTS rzp_events(id TEXT PRIMARY KEY);
 `);
  const config = () => one("SELECT * FROM rzp_test_config WHERE id=1");
  const forUser = (uid) => config()?.uid === uid;
  const keys = () => {
    const row = config();
    check(row, "Razorpay test mode is off.", 409);
    return JSON.parse(vault.open(row.sealed));
  };
  const settings = () =>
    one(
      "SELECT username FROM users JOIN rzp_test_config ON users.id=rzp_test_config.uid",
    );
  const active = (uid) =>
    forUser(uid) &&
    one(
      "SELECT json_extract(quote,'$.pack') pack,validUntil expires FROM rzp_tests WHERE uid=? AND status='simulated' AND validUntil>? ORDER BY validUntil DESC LIMIT 1",
      uid,
      now(),
    );
  const byId = (id) => one("SELECT * FROM rzp_tests WHERE id=?", id);
  const pending = (uid) => {
    const row = one(
      "SELECT * FROM rzp_tests WHERE uid=? AND status='open' AND expires>?",
      uid,
      now(),
    );
    return row
      ? {
          ...JSON.parse(row.quote),
          id: row.id,
          expires: row.expires,
          status: "open",
          sandbox: true,
        }
      : null;
  };
  async function api(path, body, k = keys()) {
    let res, data;
    try {
      res = await request("https://api.razorpay.com/v1/" + path, {
        method: body ? "POST" : "GET",
        headers: {
          Authorization:
            "Basic " + Buffer.from(k.key + ":" + k.secret).toString("base64"),
          "Content-Type": "application/json",
        },
        body: body ? JSON.stringify(body) : undefined,
        redirect: "error",
        signal: AbortSignal.timeout(10000),
      });
      data = await res.json();
    } catch {
      check(
        false,
        "Razorpay did not respond. Check connectivity and retry.",
        502,
      );
    }
    check(
      res.ok && data,
      res.status === 401
        ? "Check your test key pair and server IP whitelist."
        : "Razorpay could not process the request. Check test access and retry.",
      502,
    );
    return data;
  }
  function admin(post) {
    post("admin/payments/razorpay", async (u, b) => {
      check(
        verify(
          z.string().min(1).max(120).parse(b.password),
          one("SELECT hash FROM users WHERE id=?", u.id).hash,
        ),
        "Check your Studio password.",
        403,
      );
      const old = config();
      let tester, k;
      if (b.action === "connect") {
        tester = one(
          "SELECT id FROM users WHERE username=? AND active=1 AND role='student'",
          z.string().trim().min(3).max(24).parse(b.username),
        );
        check(tester, "Choose an active student username.");
        k = z
          .object({
            key: z
              .string()
              .trim()
              .regex(/^rzp_test_[a-zA-Z0-9]+$/),
            secret: z.string().trim().min(12).max(255),
            webhook: z.string().trim().min(16).max(255),
          })
          .parse(b);
        check(k.secret !== k.webhook, "Use a separate webhook secret.");
        const probe = await api("orders?count=1", null, k);
        check(
          Array.isArray(probe.items),
          "Unable to verify Orders API access.",
          502,
        );
      } else check(b.action === "disconnect", "Unknown action.");
      return atomic(() => {
        check(
          config()?.sealed === old?.sealed,
          "Setup changed. Refresh and retry.",
          409,
        );
        if (tester)
          check(
            !one(
              "SELECT 1 FROM orders WHERE uid=? AND status IN ('open','review') AND (status='review' OR expires>?)",
              tester.id,
              now(),
            ) &&
              !one(
                "SELECT 1 FROM subscriptions WHERE uid=? AND expires>?",
                tester.id,
                membershipNow(),
              ),
            "Use a free account with no pending payments.",
          );
        run(
          "UPDATE rzp_tests SET status='reset' WHERE status IN ('open','simulated')",
        );
        run("DELETE FROM rzp_test_config");
        if (tester)
          run(
            "INSERT INTO rzp_test_config VALUES(1,?,?)",
            tester.id,
            vault.seal(JSON.stringify(k)),
          );
        audit(u, "Razorpay test " + b.action, { tester: tester?.id });
        return { ok: true };
      });
    });
  }
  async function create(u, details) {
    const id = "BT" + randomBytes(16).toString("hex"),
      created = now(),
      before = config();
    const order = await api("orders", {
      amount: details.amount,
      currency: "INR",
      receipt: id,
    });
    check(
      /^order_[A-Za-z0-9]+$/.test(order.id) &&
        order.amount === details.amount &&
        order.currency === "INR" &&
        order.receipt === id,
      "Unexpected Razorpay order.",
      502,
    );
    return atomic(() => {
      check(
        !fullFree() && before?.sealed === config()?.sealed && forUser(u.id),
        "Test settings changed.",
        409,
      );
      run(
        "UPDATE rzp_tests SET status='expired' WHERE uid=? AND status='open' AND expires<=?",
        u.id,
        now(),
      );
      check(!pending(u.id), "Resume the current test first.", 409);
      run(
        "INSERT INTO rzp_tests(id,uid,remote,created,expires,quote,status) VALUES(?,?,?,?,?,?,'open')",
        id,
        u.id,
        order.id,
        created,
        created + 1800000,
        JSON.stringify(details),
      );
      audit(u, "Test order", { id, remote: order.id });
      return pending(u.id);
    });
  }
  async function reconcile(row) {
    if (row.status !== "open") return row.status;
    const data = await api("orders/" + row.remote + "/payments");
    const p = data.items?.find((x) => x.status === "captured");
    if (!p) return "pending";
    const q = JSON.parse(row.quote);
    check(
      p.order_id === row.remote &&
        p.currency === "INR" &&
        p.amount === q.amount &&
        p.captured === true &&
        /^pay_[a-zA-Z0-9]+$/.test(p.id) &&
        !p.amount_refunded,
      "Payment does not match this test order.",
      409,
    );
    return atomic(() => {
      const latest = byId(row.id);
      if (latest.status !== "open") return latest.status;
      if (row.expires <= now() || !forUser(row.uid)) return "expired";
      const end = plusMonths(active(row.uid)?.expires ?? now(), q.months);
      run(
        "UPDATE rzp_tests SET status='simulated',payment=?,validUntil=? WHERE id=?",
        p.id,
        end,
        row.id,
      );
      audit({ id: row.uid }, "Test payment verified", {
        id: row.id,
        payment: p.id,
      });
      return "simulated";
    });
  }
  function learner(post) {
    post("membership/razorpay/status", async (u, b) => {
      const row = byId(z.string().parse(b.id));
      check(row?.uid === u.id, "Unknown test order.", 404);
      return { status: await reconcile(row) };
    });
  }
  function mount(app) {
    app.get("/checkout/:id", (req, res) => {
      const r = byId(req.params.id);
      check(
        !fullFree() &&
          r?.status === "open" &&
          r.expires > now() &&
          forUser(r.uid),
        "Test checkout expired.",
        404,
      );
      const k = keys();
      res.set({
        "Cache-Control": "no-store",
        "Cross-Origin-Opener-Policy": "same-origin-allow-popups",
        "Content-Security-Policy":
          "default-src 'none'; script-src 'self' https://checkout.razorpay.com; style-src 'unsafe-inline'; connect-src https://*.razorpay.com; frame-src https://*.razorpay.com; img-src data: https://*.razorpay.com; frame-ancestors 'none'; base-uri 'none'",
      });
      res.type("html")
        .send(`<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><title>BenGo test checkout</title>
    <style>body{background:#f4f1ff;color:#201646;font:16px system-ui;display:grid;place-items:center;min-height:90vh}main{background:white;padding:32px;border-radius:24px;max-width:360px}button{background:#5835cc;color:white;font:inherit;border:0;border-radius:16px;padding:14px;cursor:pointer}</style>
    <main><strong>BenGo · TEST MODE</strong><h1>₹${(JSON.parse(r.quote).amount / 100).toFixed(2)}</h1>
    <p>No real money will be charged.</p><button id="pay" data-key="${k.key}" data-order="${r.remote}" data-amount="${JSON.parse(r.quote).amount}">Open Razorpay</button><p id="status">Return to BenGo after the test to verify your payment.</p></main>
    <script src="https://checkout.razorpay.com/v1/checkout.js"></script><script src="/rzp-checkout.js"></script>`);
    });
    app.post(
      "/api/webhooks/razorpay",
      rateLimit({ windowMs: 60000, limit: 120 }),
      express.raw({ type: "application/json", limit: "256kb" }),
      async (req, res) => {
        const signature = req.get("x-razorpay-signature") || "";
        check(
          config() &&
            Buffer.isBuffer(req.body) &&
            /^[0-9a-f]{64}$/i.test(signature) &&
            timingSafeEqual(
              Buffer.from(signature, "hex"),
              createHmac("sha256", keys().webhook).update(req.body).digest(),
            ),
          "Invalid webhook signature.",
          401,
        );
        let event;
        try {
          event = JSON.parse(req.body.toString());
        } catch {
          check(false, "Invalid event.");
        }
        const id = req.get("x-razorpay-event-id") || signature;
        if (one("SELECT 1 FROM rzp_events WHERE id=?", id))
          return res.sendStatus(200);
        const remote =
          event?.payload?.payment?.entity?.order_id ??
          event?.payload?.order?.entity?.id;
        if (typeof remote !== "string") return res.sendStatus(200);
        const row = one("SELECT * FROM rzp_tests WHERE remote=?", remote);
        if (!row) return res.sendStatus(200);
        if (["payment.captured", "order.paid"].includes(event.event)) {
          const result = await reconcile(row);
          check(result !== "pending", "Awaiting capture.", 503);
        } else if (event.event !== "payment.failed") return res.sendStatus(200);
        atomic(() => {
          if (run("INSERT OR IGNORE INTO rzp_events VALUES(?)", id).changes)
            audit({ id: row.uid }, "Test webhook " + event.event, { remote });
        });
        res.sendStatus(200);
      },
    );
  }
  return { settings, active, pending, forUser, admin, learner, create, mount };
}
