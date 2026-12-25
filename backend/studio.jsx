import React, { useState, useEffect, useRef } from "react";
import { createRoot } from "react-dom/client";

const levels = ["N5", "N4", "N3", "N2", "N1"];
const brand = (
  <div className="brand">
    <img src="/brand.png" width="42" alt="" /> BenGo Studio
  </div>
);
const values = (form) => Object.fromEntries(new FormData(form));
function Field({
  name,
  label,
  options,
  value,
  type = "text",
  optional = false,
}) {
  return (
    <label>
      {label}
      {options ? (
        <select name={name} defaultValue={value}>
          {options.map((v) => (
            <option key={v}>{v}</option>
          ))}
        </select>
      ) : (
        <input
          name={name}
          type={type}
          defaultValue={value ?? ""}
          required={!optional}
        />
      )}
    </label>
  );
}
function Editor({ item, close, save, busy, error }) {
  const dialog = useRef(null);
  useEffect(() => {
    dialog.current.showModal();
  }, []);
  const person = !!item.username;
  const input = (name, label, optional = false, options) => (
    <Field {...{ name, label, optional, options }} value={item[name]} />
  );
  return (
    <dialog ref={dialog} onCancel={close}>
      <form
        id="edit"
        onSubmit={(e) => {
          e.preventDefault();
          const data = values(e.currentTarget);
          save(person ? "user" : "content", {
            ...data,
            id: item.id,
            kind: item.kind,
            active: data.active === "Active",
          });
        }}
      >
        <h2>
          {item.id ? "Edit" : "New"} {person ? "profile" : item.kind}
        </h2>
        <div className="pair">
          {input("level", "Level", false, levels)}
          <Field
            name="active"
            label="Status"
            options={["Active", "Hidden"]}
            value={item.active ? "Active" : "Hidden"}
          />
        </div>
        {person ? (
          <>
            {input("name", "Display name")}
            {input("target", "Target", false, levels)}
            {input("lang", "Support language", false, [
              "Both",
              "English",
              "Tamil",
            ])}
            {input("zone", "Time zone")}
            {input("role", "Role", false, ["student", "editor", "admin"])}
          </>
        ) : (
          <>
            {input("unit", "Chapter")}
            {input("jp", "Japanese")}
            {input("kana", "Hiragana reading")}
            {input("en", "English")}
            {input("ta", "Tamil", !!item.bank)}
            {input("example", "Example in Japanese", item.kind !== "grammar")}
            {input("exampleEn", "English example", item.kind !== "grammar")}
            {input("exampleTa", "Tamil example", item.kind !== "grammar")}
          </>
        )}
        <output id="error">{error}</output>
        <footer>
          <button type="button" className="light" onClick={close}>
            Cancel
          </button>
          <button disabled={busy}>Save changes</button>
        </footer>
      </form>
    </dialog>
  );
}
function Library({ view, list, edit, reload }) {
  const [search, query] = useState(""),
    [level, select] = useState(""),
    [page, move] = useState(0);
  const people = view === "People",
    rooms = view === "Rooms",
    library = !people && !rooms,
    kind = view === "Grammar" ? "grammar" : "word";
  const q = search.trim().toLowerCase();
  const rows = list.filter(
    (x) =>
      (!level || level === x.level) &&
      (!q || Object.values(x).join(" ").toLowerCase().includes(q)),
  );
  const pages = Math.max(1, Math.ceil(rows.length / 50)),
    index = Math.min(page, pages - 1);
  const headings = library
    ? ["Path", "Japanese", "English", "தமிழ்", "Status", ""]
    : people
      ? ["Name", "Path", "Role", "XP", "Status", ""]
      : ["ID", "Scene", "Type", "State", "Turns"];
  const paging = (n) => {
    move(n);
    window.scrollTo(0, 0);
  };
  return (
    <>
      <div className="tools">
        <input
          id="search"
          placeholder={"Search " + view.toLowerCase() + "…"}
          value={search}
          onChange={(e) => {
            query(e.target.value);
            move(0);
          }}
        />
        {library && (
          <>
            <select
              aria-label="Level"
              id="level"
              value={level}
              onChange={(e) => {
                select(e.target.value);
                move(0);
              }}
            >
              <option value="">All paths</option>
              {levels.map((l) => (
                <option key={l}>{l}</option>
              ))}
            </select>
            <button
              id="add"
              onClick={() => edit({ level: level || "N5", kind, active: 1 })}
            >
              + Add {kind}
            </button>
          </>
        )}
        <button className="light" onClick={reload}>
          Refresh
        </button>
      </div>
      <div className="box table">
        <table>
          <thead>
            <tr>
              {headings.map((h) => (
                <th key={h}>{h}</th>
              ))}
            </tr>
          </thead>
          <tbody>
            {rows.slice(index * 50, index * 50 + 50).map((x) => (
              <tr key={x.id}>
                {(library
                  ? [x.level, x.jp + " · " + x.kana, x.en, x.ta]
                  : people
                    ? [
                        x.name + " @" + x.username,
                        x.level + " → " + x.target,
                        x.role,
                        x.xp,
                      ]
                    : [x.id, x.scene, x.type, x.state, x.turn]
                ).map((v, i) => (
                  <td key={i}>{v}</td>
                ))}
                {!rooms && (
                  <>
                    <td>
                      <span className="tag">
                        {x.active ? "Active" : "Hidden"}
                      </span>
                    </td>
                    <td>
                      <button className="light" onClick={() => edit(x)}>
                        Edit
                      </button>
                    </td>
                  </>
                )}
              </tr>
            ))}
            {!rows.length && (
              <tr>
                <td colSpan={headings.length}>Nothing found.</td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
      <footer>
        <button
          className="light"
          disabled={!index}
          onClick={() => paging(index - 1)}
        >
          Previous
        </button>
        <span>
          Page {index + 1} of {pages} · {rows.length} results
        </span>
        <button
          className="light"
          disabled={index + 1 >= pages}
          onClick={() => paging(index + 1)}
        >
          Next
        </button>
      </footer>
    </>
  );
}
function Connection({ ai, save, test, busy }) {
  return (
    <form
      className="box"
      id="ai"
      onSubmit={(e) => {
        e.preventDefault();
        save("settings", values(e.currentTarget));
      }}
    >
      <h2>OpenAI connection</h2>
      <p className="sub">
        Generate room scripts and Yuki lessons. Short microphone attempts are
        sent for transcription.
      </p>
      <Field
        name="key"
        type="password"
        label={
          ai.configured
            ? "Replacement API key · leave blank to keep"
            : "API key"
        }
        optional
      />
      <Field name="model" label="Text model" value={ai.model} />
      <Field name="speech" label="Transcription model" value={ai.speech} />
      <footer>
        <button disabled={busy}>Save connection</button>
        <button className="light" type="button" disabled={busy} onClick={test}>
          Test saved text model
        </button>
      </footer>
      <button
        className="light"
        type="button"
        disabled={busy}
        onClick={() => {
          if (
            confirm(
              "Remove the stored key? An environment key will stay active.",
            )
          )
            save("settings", {
              clear: true,
              model: ai.model,
              speech: ai.speech,
            });
        }}
      >
        Remove stored key
      </button>
    </form>
  );
}
function Studio() {
  const [data, set] = useState(null),
    [view, tab] = useState("Vocabulary"),
    [item, edit] = useState(null),
    [message, notify] = useState(""),
    [busy, lock] = useState(false);
  function clear() {
    sessionStorage.removeItem("bengo");
    edit(null);
    set(null);
    tab("Vocabulary");
  }
  async function api(path, body) {
    const res = await fetch("/api/" + path, {
      method: body ? "POST" : "GET",
      headers: {
        "Content-Type": "application/json",
        Authorization: "Bearer " + (sessionStorage.bengo || ""),
      },
      body: JSON.stringify(body),
    });
    if (res.status === 401) clear();
    const result = await res.json();
    if (!res.ok) throw new Error(result.error || "Request failed");
    return result;
  }
  async function run(work) {
    if (busy) return;
    lock(true);
    notify("");
    try {
      await work();
    } catch (err) {
      notify(err.message);
    } finally {
      lock(false);
    }
  }
  async function load() {
    set(await api("admin/overview"));
  }
  useEffect(() => {
    if (sessionStorage.bengo) run(load);
  }, []);
  useEffect(() => {
    if (message && !item) {
      const timer = setTimeout(() => notify(""), 6000);
      return () => clearTimeout(timer);
    }
  }, [message, item]);
  function login(e) {
    e.preventDefault();
    const fields = values(e.currentTarget);
    run(async () => {
      const result = await api("login", fields);
      if (result.user.role === "student")
        throw Error("A staff account is required.");
      sessionStorage.bengo = result.token;
      await load();
    });
  }
  function save(path, body) {
    run(async () => {
      await api("admin/" + path, body);
      edit(null);
      await load();
      notify("Changes saved");
    });
  }
  const tabs = [
    "Vocabulary",
    "Grammar",
    ...(data?.ai ? ["People", "Rooms", "AI settings"] : []),
  ];
  const library = tabs.slice(0, 2).includes(view);
  const list = !data
    ? []
    : library
      ? data.content.filter(
          (x) => x.kind === (view === "Grammar" ? "grammar" : "word"),
        )
      : view === "People"
        ? data.users
        : data.rooms;
  const stats = !data
    ? []
    : library
      ? levels.map((l) => [
          l,
          list.filter((x) => x.active && x.level === l).length,
        ])
      : [
          ["Students", data.users.filter((x) => x.role === "student").length],
          [
            "Active rooms",
            data.rooms.filter((x) => x.state === "playing").length,
          ],
          ["OpenAI", data.ai?.configured ? "Connected" : "Set up"],
        ];
  return (
    <>
      {!data ? (
        <div className="login">
          <form className="box" onSubmit={login}>
            {brand}
            <h1>Staff sign in</h1>
            <p className="sub">Manage your Japanese learning space.</p>
            <Field name="username" label="Username" />
            <Field name="password" label="Password" type="password" />
            <button disabled={busy}>Sign in to Studio →</button>
          </form>
        </div>
      ) : (
        <div id="shell">
          <aside>
            {brand}
            <nav>
              {tabs.map((t) => (
                <button
                  disabled={busy}
                  key={t}
                  className={view === t ? "chosen" : ""}
                  onClick={() => {
                    tab(t);
                    run(load);
                  }}
                >
                  {t}
                </button>
              ))}
            </nav>
            <footer>
              <small>
                {data.user.name} · {data.user.role}
              </small>
            </footer>
          </aside>
          <main>
            <header>
              <div>
                <small>STUDIO / {data.user.role.toUpperCase()}</small>
                <h1>{view}</h1>
              </div>
              <button
                className="light"
                disabled={busy}
                onClick={() =>
                  run(async () => {
                    try {
                      await api("logout", {});
                    } finally {
                      clear();
                    }
                  })
                }
              >
                Sign out
              </button>
            </header>
            <div className="stats">
              {stats.map(([title, count]) => (
                <div key={title} className="box">
                  <small>{title}</small>
                  <strong>{count}</strong>
                </div>
              ))}
            </div>
            {view === "AI settings" ? (
              <Connection
                key={
                  data.ai.model + data.ai.speech + String(data.ai.configured)
                }
                ai={data.ai}
                save={(path, body) => {
                  document.querySelector("#ai input").value = "";
                  save(path, body);
                }}
                busy={busy}
                test={() =>
                  run(async () => {
                    const { reply } = await api("admin/test", {});
                    notify(reply.jp + " · " + reply.en);
                  })
                }
              />
            ) : (
              <Library
                key={view}
                view={view}
                list={list}
                edit={(row) => {
                  notify("");
                  edit(row);
                }}
                reload={() => run(load)}
              />
            )}
          </main>
        </div>
      )}
      {item ? (
        <Editor
          item={item}
          close={() => {
            edit(null);
            notify("");
          }}
          error={message}
          busy={busy}
          save={save}
        />
      ) : (
        <div id="toast" role="status">
          {message}
        </div>
      )}
    </>
  );
}
const desktop = matchMedia("(min-width: 960px)");
function Portal() {
  const [wide, resize] = useState(desktop.matches);
  useEffect(() => {
    const change = () => resize(desktop.matches);
    desktop.addEventListener("change", change);
    return () => desktop.removeEventListener("change", change);
  }, []);
  return wide ? (
    <Studio />
  ) : (
    <div className="login">
      <section className="box">
        {brand}
        <h2>Open Studio on a computer</h2>
        <p>Use a desktop window at least 960 pixels wide.</p>
        <a href="/learn/">Open BenGo for learners</a>
      </section>
    </div>
  );
}
createRoot(document.getElementById("root")).render(<Portal />);
