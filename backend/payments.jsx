import React, { useState, useEffect } from "react";
const names = {
  yuki: "Yuki AI",
  arcade: "Arcade",
  scenes: "Scenes",
  story: "Story theatre",
  battle: "Battle Royale",
};
const inr = (n) =>
  new Intl.NumberFormat("en-IN", { style: "currency", currency: "INR" }).format(
    n / 100,
  );
const date = (t) => new Date(t).toLocaleString("en-IN");
function Switch({ label, value, change }) {
  return (
    <label className="paymentSwitch">
      {label}
      <input
        type="checkbox"
        role="switch"
        checked={!!value}
        onChange={(e) => change(e.target.checked)}
      />
    </label>
  );
}
function Plan({ p, save }) {
  const [draft, set] = useState(p);
  return (
    <form
      className="box"
      onSubmit={(e) => {
        e.preventDefault();
        save("plan", {
          ...draft,
          price: Math.round(
            Number(e.currentTarget.elements.rupees.value) * 100,
          ),
        });
      }}
    >
      <h2>{p.name || "New membership"}</h2>
      <div className="paymentFields">
        <label>
          Pack name
          <input
            required
            minLength={2}
            maxLength={45}
            value={draft.name}
            onChange={(e) => set({ ...draft, name: e.target.value })}
          />
        </label>
        <label>
          ₹ per month
          <input
            name="rupees"
            required
            type="number"
            min={p.id === 1 ? 0 : 1}
            max="10000"
            step=".01"
            readOnly={p.id === 1}
            defaultValue={p.price / 100}
          />
        </label>
      </div>
      {p.id !== 1 && (
        <>
          <p>Term discount (%)</p>
          <div className="paymentFields">
            {[1, 3, 6, 12].map((m, i) => (
              <label key={m}>
                {m} mo
                <input
                  type="number"
                  required
                  min="0"
                  max="80"
                  value={draft.discounts[i]}
                  onChange={(e) =>
                    set({
                      ...draft,
                      discounts: draft.discounts.map((x, j) =>
                        i === j
                          ? e.target.value === ""
                            ? ""
                            : Number(e.target.value)
                          : x,
                      ),
                    })
                  }
                />
              </label>
            ))}
          </div>
          <Switch
            label="Open for purchase"
            value={draft.active}
            change={(active) => set({ ...draft, active })}
          />
        </>
      )}
      {Object.entries(names).map(([id, label]) => (
        <Switch
          key={id}
          label={label}
          value={draft.features[id]}
          change={(v) =>
            set({ ...draft, features: { ...draft.features, [id]: v } })
          }
        />
      ))}
      <button>{p.id ? "Save pack" : "Create pack"}</button>
    </form>
  );
}
function Payment({ row, save }) {
  return (
    <article className="box">
      <div className="paymentFields">
        <strong>
          @{row.username} · {row.name} · {row.months} mo
        </strong>
        <strong>
          {inr(row.amount)} · {row.status}
        </strong>
      </div>
      <p>
        {row.id} · {date(row.created)} {row.code && " · " + row.code}
      </p>
      {row.validUntil && (
        <small>Original order end date {date(row.validUntil)}</small>
      )}
      {row.status === "review" && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            const data = new FormData(e.currentTarget);
            save("review", {
              id: row.id,
              approve: true,
              utr: data.get("utr"),
              amount: Math.round(Number(data.get("amount")) * 100),
              confirmed: true,
            });
          }}
        >
          <p>
            Match the bank credit to this exact order, payee {row.vpa} and UTR
            ending {row.last4}. Never approve from a screenshot.
          </p>
          <div className="paymentFields">
            <label>
              Bank UTR
              <input
                name="utr"
                required
                pattern="[0-9]{12}"
                maxLength={12}
                autoComplete="off"
              />
            </label>
            <label>
              Credited ₹
              <input name="amount" type="number" step=".01" required min="1" />
            </label>
          </div>
          <label className="paymentSwitch">
            I verified this settled credit and order ID in the merchant bank
            statement
            <input type="checkbox" required />
          </label>
          <button>Verify and activate</button>{" "}
          <button
            className="light"
            type="button"
            onClick={() => {
              if (
                window.confirm(
                  "Reject this claim? This does not reverse a bank transfer.",
                )
              )
                save("review", { id: row.id, approve: false });
            }}
          >
            Reject claim
          </button>
        </form>
      )}
    </article>
  );
}
function RazorpayTest({ tester, save }) {
  const url = location.origin + "/api/webhooks/razorpay";
  return (
    <form
      className="box"
      style={{ maxWidth: 740 }}
      autoComplete="off"
      onSubmit={(e) => {
        e.preventDefault();
        const form = e.currentTarget,
          body = Object.fromEntries(new FormData(form));
        form.reset();
        save("razorpay", {
          ...body,
          action: tester ? "disconnect" : "connect",
        });
      }}
    >
      <h2>Razorpay · Test mode</h2>
      <p>
        Only the selected student sees simulated checkout. No real charges,
        sales or referral rewards. The pause switch above controls manual UPI
        only.
      </p>
      {tester ? (
        <p>
          <strong>Connected for @{tester.username}</strong> · Disconnect to
          clear test access and orders.
        </p>
      ) : (
        <>
          <label>
            Student username
            <input
              name="username"
              placeholder="Use a dedicated free student"
              required
            />
          </label>
          <label>
            Test Key ID
            <input
              name="key"
              required
              pattern="rzp_test_[a-zA-Z0-9]+"
              placeholder="rzp_test_…"
            />
          </label>
          <label>
            Test Key Secret
            <input
              name="secret"
              required
              minLength={12}
              type="password"
              autoComplete="new-password"
            />
          </label>
          <label>
            Separate webhook secret
            <input
              name="webhook"
              type="password"
              autoComplete="new-password"
              required
              minLength={16}
              placeholder="Use the same random secret in Razorpay Test Mode"
            />
          </label>
        </>
      )}
      <p>
        For webhooks, use the public HTTPS backend with{" "}
        <code>/api/webhooks/razorpay</code>. Select payment.captured, order.paid
        and payment.failed. Local checkout checks the Orders API even without a
        webhook.
      </p>
      {location.protocol === "https:" && (
        <p>
          <code>{url}</code>
        </p>
      )}
      <label>
        Confirm Studio password
        <input
          name="password"
          type="password"
          autoComplete="current-password"
          required
        />
      </label>
      <button type="submit">
        {tester ? "Disconnect and reset test" : "Verify keys and connect"}
      </button>
    </form>
  );
}
function MerchantSetup({ setup, save }) {
  const [form, set] = useState(setup);
  const [confirmed, confirm] = useState(false);
  function edit(key, value) {
    set({ ...form, [key]: value });
    confirm(false);
  }
  return (
    <form
      className="box"
      style={{ maxWidth: 740 }}
      onSubmit={(e) => {
        e.preventDefault();
        const field = e.currentTarget.elements.password;
        const password = field.value;
        field.value = "";
        save("setup", { ...form, password, confirmed });
      }}
    >
      <h2>UPI merchant setup</h2>
      <p>
        Use the details registered with your acquiring bank. They appear in the
        UPI app and QR code.
      </p>
      <label>
        Merchant name
        <input
          required
          maxLength={60}
          value={form.payee}
          placeholder="Registered business name"
          onChange={(e) => edit("payee", e.target.value)}
        />
      </label>
      <div className="paymentFields">
        <label>
          Merchant UPI ID
          <input
            required
            maxLength={165}
            value={form.vpa}
            placeholder="shop@bank"
            onChange={(e) => edit("vpa", e.target.value)}
          />
        </label>
        <label>
          Merchant category code (MCC)
          <input
            required
            pattern="[0-9]{4}"
            maxLength={4}
            inputMode="numeric"
            placeholder="4 digits from your bank"
            value={form.mc}
            onChange={(e) => edit("mc", e.target.value)}
          />
        </label>
      </div>
      <Switch
        label="Enable UPI collection"
        value={form.enabled}
        change={(v) => edit("enabled", v)}
      />
      {form.enabled && (
        <label className="paymentSwitch">
          I checked the receiving account and merchant details with my bank.
          <input
            required
            type="checkbox"
            checked={confirmed}
            onChange={(e) => confirm(e.target.checked)}
          />
        </label>
      )}
      <label>
        Confirm Studio password
        <input
          required
          name="password"
          type="password"
          autoComplete="current-password"
          placeholder="Your Studio login password"
        />
      </label>
      <p>
        Never enter a UPI PIN or OTP. Verify each bank credit manually before
        approving access.
      </p>
      <button type="submit">Save setup</button>
    </form>
  );
}
export function Payments({ api }) {
  const [tab, choose] = useState("Payments"),
    [page, move] = useState(0),
    [data, set] = useState(null),
    [busy, lock] = useState(false),
    [message, note] = useState("");
  const refresh = async () => set(await api("admin/payments?page=" + page));
  async function save(path, body) {
    if (busy) return;
    lock(true);
    note("");
    try {
      if (path) await api("admin/payments/" + path, body);
      await refresh();
      if (path) note("Saved successfully.");
    } catch (e) {
      note(e.message);
    } finally {
      lock(false);
    }
  }
  useEffect(() => {
    save();
  }, [page]);
  return (
    <section className="commerce">
      {data && (
        <>
          <div className="stats">
            {[
              ["Verified payments", inr(data.totals.gross)],
              ["Awaiting review", data.totals.waiting],
              ["Active memberships", data.totals.members],
            ].map(([k, v]) => (
              <div className="box" key={k}>
                <small>{k}</small>
                <strong>{v}</strong>
              </div>
            ))}
          </div>
          <div className="box paymentFields">
            <Switch
              label="Full free access for everyone"
              value={data.freeSince != null}
              change={(enabled) => save("free-access", { enabled })}
            />
            <div>
              {data.freeSince != null
                ? "Free since " +
                  date(data.freeSince) +
                  ". Checkout is hidden. Paid time resumes when you turn this off."
                : "Turn on to unlock all pack features, hide payments and freeze active memberships."}
            </div>
          </div>
          {data.freeSince == null && (
            <>
              <div className="box paymentFields">
                <div>
                  <strong>
                    {!data.ready
                      ? "Manual UPI setup required"
                      : !data.setup.enabled
                        ? "UPI collection disabled"
                        : data.serverPause
                          ? "Payments paused by server"
                          : data.paused
                            ? "Payments paused in Studio"
                            : "UPI collection active"}
                  </strong>
                  <div>
                    {data.ready
                      ? data.payee + " · " + data.vpa
                      : "Add your merchant details to accept payments."}
                  </div>
                  {data.serverPause && (
                    <div>
                      Server override active (PAYMENTS_PAUSED). Contact the
                      server operator to resume.
                    </div>
                  )}
                  {data.paused && (
                    <div>
                      Turn off “Pause new payments” to resume after setup.
                    </div>
                  )}
                </div>
                {tab !== "Setup" && (
                  <button onClick={() => choose("Setup")}>
                    {data.ready ? "Edit setup" : "Set up UPI"}
                  </button>
                )}
              </div>
              <Switch
                label="Pause new manual UPI payments"
                value={data.paused}
                change={(paused) => save("pause", { paused })}
              />
            </>
          )}
        </>
      )}
      <div className="paymentTabs">
        {[
          "Payments",
          "Razorpay Test",
          "Setup",
          "Memberships",
          "Promo codes",
          "Activity",
        ].map((k) => (
          <button
            key={k}
            className={tab === k ? "" : "light"}
            onClick={() => choose(k)}
          >
            {k}
          </button>
        ))}
        <button disabled={busy} className="light" onClick={() => save()}>
          Refresh
        </button>
      </div>
      <p role="status">{busy ? "Loading…" : message}</p>
      {data && (
        <fieldset disabled={busy}>
          {tab === "Razorpay Test" && (
            <RazorpayTest tester={data.razorpay} save={save} />
          )}
          {tab === "Setup" && (
            <MerchantSetup
              key={data.setup.version}
              setup={data.setup}
              save={save}
            />
          )}
          {tab === "Payments" && (
            <>
              {!data.orders.length && (
                <div className="box">No payment orders yet.</div>
              )}
              {data.orders.map((row) => (
                <Payment row={row} key={row.id} save={save} />
              ))}
              <button
                disabled={!page}
                className="light"
                onClick={() => move(page - 1)}
              >
                Previous
              </button>{" "}
              Page {page + 1}{" "}
              <button
                className="light"
                disabled={!data.more}
                onClick={() => move(page + 1)}
              >
                Next
              </button>
            </>
          )}
          {tab === "Memberships" && (
            <>
              <p>
                Core lessons stay free. Feature changes apply to current
                members. Hiding a pack stops new sales and preserves existing
                access.
              </p>
              <div className="packGrid">
                {[
                  ...data.plans,
                  {
                    name: "",
                    price: 19900,
                    discounts: [0, 10, 15, 25],
                    features: { ...data.plans[0].features },
                    active: true,
                  },
                ].map((p) => (
                  <Plan
                    key={JSON.stringify(p) + data.plans.length}
                    p={p}
                    save={save}
                  />
                ))}
              </div>
            </>
          )}
          {tab === "Promo codes" && (
            <>
              <p>
                Referral codes give 10% off a first payment and 100 XP to the
                referrer after verification. Only one code can be used per
                order.
              </p>
              <form
                className="box"
                onSubmit={(e) => {
                  e.preventDefault();
                  const f = new FormData(e.currentTarget);
                  save("promo", {
                    code: f.get("code"),
                    percent: Number(f.get("percent")),
                    cap: Number(f.get("cap")),
                    expires: +new Date(f.get("expires")),
                    active: true,
                  });
                }}
              >
                <div className="paymentFields">
                  <label>
                    Code
                    <input name="code" required minLength={3} maxLength={24} />
                  </label>
                  <label>
                    Discount %
                    <input
                      name="percent"
                      type="number"
                      min="1"
                      max="80"
                      required
                    />
                  </label>
                  <label>
                    Uses
                    <input
                      name="cap"
                      type="number"
                      min="1"
                      max="100000"
                      required
                    />
                  </label>
                  <label>
                    Local expiry
                    <input type="datetime-local" name="expires" required />
                  </label>
                </div>
                <button>Create or update code</button>
              </form>
              {data.promos.map((p) => (
                <div className="box" key={p.code}>
                  <Switch
                    label={
                      p.code +
                      " · " +
                      p.percent +
                      "% · " +
                      p.used +
                      "/" +
                      p.cap +
                      " paid · " +
                      date(p.expires)
                    }
                    value={p.active}
                    change={(active) => save("promo", { ...p, active })}
                  />
                </div>
              ))}
            </>
          )}
          {tab === "Activity" &&
            data.events.map((e) => (
              <div className="box" key={e.id}>
                <strong>
                  {e.event} · Account {e.actor}
                </strong>{" "}
                · {date(e.at)}
                <p>{e.detail}</p>
              </div>
            ))}
        </fieldset>
      )}
    </section>
  );
}
