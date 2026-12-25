import React, { useState, useEffect, useRef } from "react";
import { createRoot } from "react-dom/client";

const names = {
  openai: "OpenAI",
  groq: "Groq",
  gemini: "Google Gemini",
  anthropic: "Anthropic Claude",
};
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
            {input("ta", "Tamil", !!item.bank || !!item.book)}
            {input("example", "Example in Japanese", item.kind !== "grammar")}
            {input("exampleEn", "English example", item.kind !== "grammar")}
            {input(
              "exampleTa",
              "Tamil example",
              !!item.book || item.kind !== "grammar",
            )}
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
function QuestionBank({ api, data }) {
  const lessons = data.lessons.filter((l) =>
    data.content.some((c) => c.lesson === l.id && c.active),
  );
  const [lesson, choose] = useState(lessons[0]?.id),
    [value, write] = useState(""),
    [note, setNote] = useState(""),
    [loading, setLoading] = useState(true);
  const patterns = data.content
    .filter((c) => c.lesson === lesson && c.active)
    .map((c) => c.jp);
  useEffect(() => {
    if (!lesson) return;
    let alive = true;
    setLoading(true);
    setNote("");
    write("");
    api("admin/grammar?lesson=" + lesson)
      .then((rows) => {
        if (alive) {
          write(JSON.stringify(rows, null, 2));
          setLoading(false);
          setNote(rows.length + " saved questions");
        }
      })
      .catch((e) => {
        if (alive) setNote(e.message);
      });
    return () => {
      alive = false;
    };
  }, [lesson]);
  async function save() {
    try {
      const questions = JSON.parse(value);
      if (!Array.isArray(questions)) throw new Error("Use a JSON array.");
      if (
        !confirm(
          "Replace this lesson’s question pool with " +
            questions.length +
            " questions?",
        )
      )
        return;
      setLoading(true);
      const result = await api("admin/grammar", { lesson, questions });
      setNote(result.count + " questions saved");
    } catch (e) {
      setNote(e.message);
    } finally {
      setLoading(false);
    }
  }
  if (!lesson) return <p>Add a grammar pattern first.</p>;
  return (
    <section className="box questionPool">
      <h2>Grammar question bank</h2>
      <label>
        Lesson
        <select value={lesson} onChange={(e) => choose(Number(e.target.value))}>
          {lessons.map((l) => (
            <option key={l.id} value={l.id}>
              {l.level} · Lesson {l.ordinal} · {l.title}
            </option>
          ))}
        </select>
      </label>
      <p>Patterns · {patterns.join("　")}</p>
      <p className="sub">
        Each test draws up to 10 random questions. Use an exact pattern and 2–4
        choices. Answer 1 means the first choice. An empty list clears this pool
        and uses pattern matching.
      </p>
      <details>
        <summary>JSON example</summary>
        <pre>
          {JSON.stringify(
            [
              {
                pattern: "は…です",
                prompt: "私（　）学生です。",
                choices: ["は", "を", "に"],
                answer: 1,
              },
            ],
            null,
            2,
          )}
        </pre>
      </details>
      <label>
        Import JSON
        <input
          type="file"
          accept=".json,application/json"
          disabled={loading}
          onChange={async (e) => {
            const file = e.target.files[0];
            if (!file) return;
            setLoading(true);
            try {
              write(JSON.stringify(JSON.parse(await file.text()), null, 2));
              setNote("Preview loaded. Save to publish.");
            } catch {
              setNote("Check the file format. Use UTF-8 JSON.");
            } finally {
              setLoading(false);
              e.target.value = "";
            }
          }}
        />
      </label>
      <label>
        Edit questions
        <textarea
          value={value}
          disabled={loading}
          spellCheck={false}
          onChange={(e) => {
            write(e.target.value);
            setNote("Unsaved changes");
          }}
        />
      </label>
      <button disabled={loading} onClick={save}>
        Save question bank
      </button>{" "}
      <output aria-live="polite">{note}</output>
    </section>
  );
}
function Connection({ ai, save, test, busy, api }) {
  const [provider, choose] = useState(ai.provider),
    [key, enter] = useState(""),
    [models, list] = useState(null),
    [error, fail] = useState(""),
    [revision, reload] = useState(0);
  const [voice, setVoice] = useState(
    ai.provider === "anthropic" ? ai.voiceProvider : "",
  );
  const stored = ai.available[provider],
    active = provider === ai.provider;
  const ready = !!key.trim() || stored;
  const loading = ready && !error && !models;
  useEffect(() => {
    let cancelled = false;
    list(null);
    fail("");
    if (!ready) return;
    const timer = setTimeout(
      async () => {
        try {
          const result = await api("admin/models", {
            provider,
            key: key.trim(),
          });
          if (provider === "anthropic" && voice && !cancelled)
            result.speech = (
              await api("admin/models", { provider: voice })
            ).speech;
          if (!cancelled) list(result);
        } catch (e) {
          if (!cancelled) fail(e.message);
        }
      },
      key ? 650 : 0,
    );
    return () => {
      cancelled = true;
      clearTimeout(timer);
    };
  }, [key, provider, revision, stored, voice]);
  function picker(field, label, items, preferred) {
    const value =
      active && items?.includes(ai[field])
        ? ai[field]
        : items?.find((id) => preferred.includes(id)) || items?.[0] || "";
    return (
      <label>
        {label}
        <select
          name={field}
          required
          disabled={busy || !items?.length}
          defaultValue={value}
          key={provider + field + value + revision}
        >
          {items?.length ? (
            items.map((id) => (
              <option key={id} value={id}>
                {id}
              </option>
            ))
          ) : (
            <option value="">
              {loading
                ? "Loading models…"
                : models
                  ? "No compatible models listed"
                  : "Waiting for models"}
            </option>
          )}
        </select>
      </label>
    );
  }
  return (
    <form
      className="box"
      id="ai"
      onSubmit={(e) => {
        e.preventDefault();
        if (models?.text.length && models?.speech.length)
          save("settings", values(e.currentTarget));
      }}
    >
      <h2>AI connection</h2>
      <p className="sub">
        The text provider receives lessons, transcripts and room prompts. Short
        voice clips go to the transcription provider.
      </p>
      <label>
        API provider
        <select
          name="provider"
          value={provider}
          disabled={busy}
          onChange={(e) => {
            enter("");
            list(null);
            fail("");
            setVoice("");
            choose(e.target.value);
          }}
        >
          {Object.entries(names).map(([k, v]) => (
            <option key={k} value={k}>
              {v}
            </option>
          ))}
        </select>
      </label>
      <label>
        {stored ? "API key · leave blank to keep" : "API key"}
        <input
          type="password"
          name="key"
          autoComplete="new-password"
          disabled={busy}
          value={key}
          onChange={(e) => {
            enter(e.target.value);
            list(null);
            fail("");
          }}
          placeholder={stored ? "Saved key" : "Paste your provider key"}
        />
      </label>
      <div className="model-status">
        <span aria-live="polite" className={error ? "problem" : "sub"}>
          {error ||
            (!ready
              ? "Enter a key to load models automatically."
              : loading
                ? "Fetching model list…"
                : models.text.length +
                  " text · " +
                  models.speech.length +
                  " transcription")}
        </span>
        <button
          type="button"
          className="light"
          disabled={!ready || busy || loading}
          onClick={() => reload(revision + 1)}
        >
          Refresh models
        </button>
      </div>
      {picker("model", "Text model", models?.text, [
        "gpt-5.4-mini",
        "llama-3.3-70b-versatile",
      ])}
      {provider === "anthropic" && (
        <label>
          Transcription provider
          <select
            required
            name="voiceProvider"
            value={voice}
            disabled={busy}
            onChange={(e) => {
              list(null);
              setVoice(e.target.value);
            }}
          >
            <option value="">Choose a saved provider</option>
            {["openai", "groq", "gemini"]
              .filter((p) => ai.available[p])
              .map((p) => (
                <option key={p} value={p}>
                  {names[p]}
                </option>
              ))}
          </select>
          <small>
            Save an OpenAI, Groq or Gemini connection first for voice input.
          </small>
        </label>
      )}
      {picker("speech", "Transcription model", models?.speech, [
        "gpt-transcribe",
        "whisper-large-v3-turbo",
      ])}
      {models && (!models.text.length || !models.speech.length) && (
        <p role="alert">
          Both model types are needed. Check the key’s permissions or choose
          another provider.
        </p>
      )}
      {ai.configured && (
        <p className="sub">
          Saved · {names[ai.provider]} · {ai.model} ·{" "}
          {ai.provider === "anthropic" ? names[ai.voiceProvider] + " · " : ""}
          {ai.speech}
        </p>
      )}
      <footer>
        <button
          disabled={busy || !models?.text.length || !models?.speech.length}
        >
          Save connection
        </button>
        <button
          type="button"
          className="light"
          disabled={busy || !active || !ai.configured || !!key}
          onClick={test}
        >
          Test saved text model
        </button>
      </footer>
      {stored && (
        <button
          type="button"
          className="light"
          disabled={busy}
          onClick={() => {
            if (
              confirm(
                "Remove this provider’s stored key? An environment key stays active.",
              )
            )
              save("settings", {
                provider,
                clear: true,
                model: ai.model,
                speech: ai.speech,
              });
          }}
        >
          Remove stored key
        </button>
      )}
    </form>
  );
}

function Studio() {
  const [saved, bump] = useState(0);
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
      bump((v) => v + 1);
      notify("Changes saved");
    });
  }
  const tabs = [
    "Vocabulary",
    "Grammar",
    "Question bank",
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
          [
            names[data.ai?.provider] || "AI",
            data.ai?.configured ? "Connected" : "Set up",
          ],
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
            {view === "Question bank" ? (
              <QuestionBank data={data} api={api} />
            ) : view === "AI settings" ? (
              <Connection
                key={saved}
                ai={data.ai}
                api={api}
                save={save}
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
