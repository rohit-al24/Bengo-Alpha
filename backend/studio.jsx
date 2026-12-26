import { Payments } from "./payments.jsx";
import React, { useState, useEffect, useRef } from "react";
import { createRoot } from "react-dom/client";

const gameNames = {
  slash: "Samurai Slash",
  train: "Tokyo Train Rush",
  ramen: "Ramen House",
  builder: "Sentence Builder",
  sound: "Sound Hunter",
  castle: "Kanji Castle",
  detective: "Grammar Detective",
  type: "Type It",
  scene: "Scenes",
  raid: "Dragon Raid",
  royale: "Battle Royale",
};
const guide = {
  slash: "Japanese prompt and meanings. Each solo turn lasts 12 seconds.",
  train:
    "Use a Japanese announcement for audio. Choices can be platforms, times or destinations.",
  ramen:
    "Enter a customer's order in Japanese and the matching dish or quantity.",
  builder:
    "Enter the translation. Separate Japanese tiles in the correct order with /, for example 私は/水を/飲みます.",
  sound:
    "Enter a Japanese word or reading to play aloud and meanings as choices.",
  castle:
    "Enter components such as 日 ＋ 月 and the resulting kanji. Include kana above components and answers.",
  detective:
    "Use a sentence with a gap, a matching pattern and plausible alternatives.",
  type: "Enter a meaning and the Japanese answer. Kana also accepts romaji. Alternatives are used for multiplayer choices.",
  scene:
    "Group independent role-play tasks by topic. Give a goal, a Japanese line, natural replies and a tip. Lost luggage keeps its chapter order.",
  raid: "Cooperative mixed deck. Add exclusive boss questions here. The rest comes from Arcade, Scenes and vocabulary.",
  royale:
    "Add exclusive battle questions. Battles also draw from eligible Arcade, Scenes and course pools.",
};
function GameLibrary({ api, admin, game, pick }) {
  const [level, filter] = useState(""),
    [query, search] = useState(""),
    [rows, fill] = useState([]),
    [rounds, count] = useState(6),
    [xp, setXP] = useState(5),
    [form, edit] = useState(null),
    [draft, setDraft] = useState(""),
    [message, note] = useState(""),
    [busy, lock] = useState(false),
    [topic, change] = useState("");
  const scene = game === "scene",
    castle = game === "castle",
    builder = game === "builder",
    type = game === "type",
    base = level || "N5";
  const load = async () => {
    const result = await api("admin/arcade?game=" + game + "&level=" + level);
    fill(result.rows);
    count(result.rounds);
    setXP(result.xp);
  };
  async function work(fn) {
    lock(true);
    note("");
    try {
      await fn();
    } catch (e) {
      note(e.message);
    } finally {
      lock(false);
    }
  }
  useEffect(() => {
    edit(null);
    setDraft("");
    fill([]);
    search("");
    change("");
    work(load);
  }, [game, level]);
  async function save(body) {
    await api("admin/arcade", { game, ...body });
    await load();
    edit(null);
    setDraft("");
    note("Saved. New rounds will use these changes.");
  }
  const visible = rows.filter(
    (r) =>
      (!topic || r.topic === topic) &&
      [r.prompt, r.answer, r.cue, r.topic]
        .join(" ")
        .toLowerCase()
        .includes(query.toLowerCase()),
  );
  const field = (name, title, required = true) => (
    <label>
      {title}
      <input
        required={required}
        value={form[name] || ""}
        onChange={(e) => edit({ ...form, [name]: e.target.value })}
      />
    </label>
  );
  return (
    <div className="box arcadeLibrary">
      <fieldset disabled={busy}>
        <div className="pair">
          <label>
            Game
            <select value={game} onChange={(e) => pick(e.target.value)}>
              {Object.entries(gameNames).map(([k, v]) => (
                <option key={k} value={k}>
                  {v}
                </option>
              ))}
            </select>
          </label>
          <label>
            Level
            <select value={level} onChange={(e) => filter(e.target.value)}>
              <option value="">All levels</option>
              {levels.map((l) => (
                <option key={l}>{l}</option>
              ))}
            </select>
          </label>
        </div>
        <p>
          {guide[game]}{" "}
          {["slash", "type", "sound", "detective"].includes(game) &&
            "Empty slots use the existing vocabulary or grammar bank."}
        </p>
        <form
          className="gameTools"
          onSubmit={(e) => {
            e.preventDefault();
            work(() =>
              save({
                rounds: Number(rounds),
                ...(game === "royale" ? {} : { xp: Number(xp) }),
              }),
            );
          }}
        >
          <label>
            {scene ? "Max tasks per topic" : "Rounds per game"} · all levels
            <input
              type="number"
              min={game === "royale" ? 12 : 1}
              max="30"
              required
              value={rounds}
              onChange={(e) => count(e.target.value)}
            />
          </label>
          {game !== "royale" && (
            <label>
              XP per perfect {scene ? "scene" : "round"}
              <input
                type="number"
                required
                min="0"
                max="1000"
                value={xp}
                onChange={(e) => setXP(e.target.value)}
              />
            </label>
          )}
          <button className="light" disabled={busy || !!form || !!draft}>
            Save settings
          </button>
        </form>
        <div className="gameTools">
          <label>
            Find a prompt
            <input
              type="search"
              placeholder="Search library"
              value={query}
              onChange={(e) => search(e.target.value)}
            />
          </label>
          {scene && (
            <label>
              Topic
              <select value={topic} onChange={(e) => change(e.target.value)}>
                <option value="">All topics</option>
                {[...new Set(rows.map((r) => r.topic))].map((t) => (
                  <option key={t}>{t}</option>
                ))}
              </select>
            </label>
          )}
          <button
            onClick={() => {
              setDraft("");
              edit({
                topic: topic === "Lost luggage" ? "" : topic,
                level: base,
                enabled: true,
                others: [],
              });
            }}
          >
            + Add {scene ? "task" : "question"}
          </button>
          <button
            className="light"
            onClick={() => {
              edit(null);
              setDraft(
                JSON.stringify(
                  [
                    {
                      level: base,
                      topic: scene ? "Festival" : "",
                      prompt: "",
                      answer: "",
                      others: builder || type ? [] : ["", ""],
                      kana: "",
                      cue: "",
                      hint: "",
                    },
                  ],
                  null,
                  2,
                ),
              );
            }}
          >
            Import JSON
          </button>
          {admin && scene && (
            <button
              onClick={() => {
                const name = window.prompt(
                  "Topic for four " + base + " tasks. Review before saving.",
                  topic === "Lost luggage" ? "" : topic,
                );
                if (name?.trim())
                  work(async () => {
                    const res = await api("admin/arcade/draft", {
                      level: base,
                      topic: name.trim(),
                    });
                    edit(null);
                    setDraft(JSON.stringify(res.rows, null, 2));
                    note("Draft only. Review and edit, then publish.");
                  });
              }}
            >
              Draft with AI · {base}
            </button>
          )}
        </div>
        <p role="status">{busy ? "Working…" : message}</p>
        {draft && (
          <section>
            <label>
              Review rows · maximum 200
              <textarea
                rows={14}
                value={draft}
                onChange={(e) => setDraft(e.target.value)}
              />
            </label>
            <button
              onClick={() => work(() => save({ rows: JSON.parse(draft) }))}
            >
              Publish rows
            </button>{" "}
            <button className="light" onClick={() => setDraft("")}>
              Cancel
            </button>
          </section>
        )}
        {form && (
          <form
            className="gameEdit"
            onSubmit={(e) => {
              e.preventDefault();
              work(() =>
                save({
                  rows: [
                    {
                      ...form,
                      others: form.others.map((v) => v.trim()).filter(Boolean),
                    },
                  ],
                }),
              );
            }}
          >
            <h3>
              {form.id ? "Edit" : "New"} · {gameNames[game]}
            </h3>
            <div className="pair">
              <label>
                Level
                <select
                  value={form.level}
                  disabled={!!form.chapter}
                  onChange={(e) => edit({ ...form, level: e.target.value })}
                >
                  {levels.map((l) => (
                    <option key={l}>{l}</option>
                  ))}
                </select>
              </label>
              {scene && !form.chapter ? (
                field("topic", "Topic")
              ) : (
                <label>
                  Availability
                  <select
                    disabled={!!form.chapter}
                    value={form.enabled ? "Live" : "Hidden"}
                    onChange={(e) =>
                      edit({ ...form, enabled: e.target.value === "Live" })
                    }
                  >
                    <option>Live</option>
                    <option>Hidden</option>
                  </select>
                </label>
              )}
            </div>
            {scene && field("cue", "Goal in English")}
            {field(
              "prompt",
              scene ? "Japanese dialogue" : castle ? "Components" : "Prompt",
            )}
            {(castle || type) &&
              field(
                "kana",
                castle
                  ? "Component readings · separate with ＋"
                  : "Accepted kana",
                castle,
              )}
            {field(
              "answer",
              builder
                ? "Ordered tiles separated by /"
                : form.chapter === 2
                  ? "First route"
                  : "Correct answer",
            )}
            {castle && field("cue", "Reading of the correct kanji")}
            {!builder && (
              <label>
                {form.chapter === 2
                  ? "Second route, then one wrong reply"
                  : "Incorrect choices · one per line, up to three"}
                <textarea
                  rows="3"
                  required={!type}
                  value={form.others.join("\n")}
                  onChange={(e) =>
                    edit({ ...form, others: e.target.value.split("\n") })
                  }
                />
              </label>
            )}
            {scene && field("hint", "Explanation", false)}
            <button>Save question</button>{" "}
            <button className="light" type="button" onClick={() => edit(null)}>
              Cancel
            </button>
          </form>
        )}
        <h3>
          {visible.length} library rows ·{" "}
          {visible.filter((r) => r.enabled).length} live
        </h3>
        <table>
          <thead>
            <tr>
              <th>Level</th>
              <th>Prompt</th>
              <th>Answer</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {visible.map((r) => (
              <tr key={r.id}>
                <td>{r.level}</td>
                <td>
                  <small>
                    {r.topic}
                    {r.chapter ? " · " + r.chapter : ""}
                  </small>
                  <div>{r.prompt}</div>
                </td>
                <td>{r.answer}</td>
                <td>
                  <button
                    className="light"
                    onClick={() => {
                      edit(r);
                      setDraft("");
                      window.scrollTo({ top: 160, behavior: "smooth" });
                    }}
                  >
                    Edit
                  </button>
                  {!r.chapter && (
                    <button
                      className="light"
                      onClick={() =>
                        work(() =>
                          save({ rows: [{ ...r, enabled: !r.enabled }] }),
                        )
                      }
                    >
                      {r.enabled ? "Hide" : "Publish"}
                    </button>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </fieldset>
    </div>
  );
}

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
            active: person
              ? e.currentTarget.elements.active.checked
              : data.active === "Active",
            ...(person
              ? { aiAccess: e.currentTarget.elements.aiAccess.checked }
              : {}),
          });
        }}
      >
        <h2>
          {item.id ? "Edit" : "New"} {person ? "profile" : item.kind}
        </h2>
        <div className="pair">
          {input("level", "Level", false, levels)}
          {person ? (
            <div>
              {[
                ["active", "Active account"],
                ["aiAccess", "AI access"],
              ].map(([k, v]) => (
                <label
                  key={k}
                  style={{ display: "flex", gap: 10, alignItems: "center" }}
                >
                  <input
                    type="checkbox"
                    role="switch"
                    name={k}
                    style={{ width: 24, height: 24, accentColor: "#6540dc" }}
                    defaultChecked={!!item[k]}
                  />
                  {v}
                </label>
              ))}
            </div>
          ) : (
            <Field
              name="active"
              label="Status"
              options={["Active", "Hidden"]}
              value={item.active ? "Active" : "Hidden"}
            />
          )}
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
            {input("role", "Studio role", false, [
              "student",
              "editor",
              "admin",
            ])}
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
  const [draw, setDraw] = useState(10);
  const [lesson, choose] = useState(lessons[0]?.id),
    [value, write] = useState(""),
    [note, setNote] = useState(""),
    [loading, setLoading] = useState(true);
  const patterns = data.content
    .filter((c) => c.lesson === lesson && c.active)
    .map((c) => c.jp);
  useEffect(() => {
    if (!lesson) return;
    setDraw(lessons.find((l) => l.id === lesson)?.draw ?? 10);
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
      if (!Number.isInteger(draw) || draw < 1 || draw > 500)
        throw Error("Choose 1–500 questions.");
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
      const result = await api("admin/grammar", { lesson, questions, draw });
      lessons.find((l) => l.id === lesson).draw = draw;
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
      <label>
        Random questions per test
        <input
          type="number"
          min="1"
          max="500"
          value={draw || ""}
          onChange={(e) => setDraw(Number(e.target.value))}
        />
      </label>
      <p>Patterns · {patterns.join("　")}</p>
      <p className="sub">
        Tests draw up to {draw} different questions, limited by the available
        pool. Use an exact pattern and 2–4 choices. Answer 1 means the first
        choice. An empty list clears this pool and uses pattern matching.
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
      {ai.provider === "gemini" &&
        ai.model === "gemini-3.5-flash" &&
        ai.speech === ai.model && (
          <p className="sub">
            Yuki voice tries Gemini 3.5 Flash-Lite first for faster multilingual
            replies. Other features keep the saved model.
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

function SavedDesign({ api, group, refresh }) {
  const [sample, setSample] = useState(""),
    [pdf, setPdf] = useState(""),
    [status, note] = useState(""),
    [busy, lock] = useState(false);
  useEffect(
    () => () => {
      if (sample) URL.revokeObjectURL(sample);
    },
    [sample],
  );
  async function inspect(file) {
    lock(true);
    note("");
    setSample("");
    setPdf("");
    try {
      let next = "";
      if (file) {
        if (file.size > 5242880) throw Error("Use a PDF up to 5 MB.");
        next = await new Promise((ok, no) => {
          const r = new FileReader();
          r.onload = () => ok(r.result.split(",")[1]);
          r.onerror = () => no(Error("Cannot read file."));
          r.readAsDataURL(file);
        });
      }
      const result = await api("admin/certifications", {
        id: group.id,
        preview: true,
        ...(file ? { pdf: next } : {}),
      });
      setSample(
        URL.createObjectURL(
          new Blob(
            [Uint8Array.from(atob(result.pdf), (c) => c.charCodeAt(0))],
            { type: "application/pdf" },
          ),
        ),
      );
      setPdf(next);
    } catch (e) {
      note(e.message);
    } finally {
      lock(false);
    }
  }
  async function replace() {
    lock(true);
    try {
      await api("admin/certifications", {
        id: group.id,
        edition: group.edition,
        pdf,
      });
      setPdf("");
      setSample("");
      await refresh();
      note("Design updated. Learners keep their progress.");
    } catch (e) {
      note(e.message);
    } finally {
      lock(false);
    }
  }
  return (
    <fieldset className="savedDesign" disabled={busy}>
      <div className="designActions">
        <button className="light" onClick={() => inspect()}>
          Preview saved PDF
        </button>
        <label>
          Replace PDF
          <input
            type="file"
            accept="application/pdf"
            onChange={(e) => {
              const f = e.target.files[0];
              e.target.value = "";
              if (f) inspect(f);
            }}
          />
        </label>
      </div>
      <div role="status">{busy ? "Preparing PDF…" : status}</div>
      {sample && (
        <>
          <strong>{pdf ? "New design preview" : "Saved design"}</strong>
          <iframe title={group.title + " preview"} src={sample} />
          {pdf && <button onClick={replace}>Save new design</button>}
          <button
            className="light"
            onClick={() => {
              setSample("");
              setPdf("");
            }}
          >
            {pdf ? "Cancel" : "Close preview"}
          </button>
        </>
      )}
    </fieldset>
  );
}
function Certifications({ api }) {
  const [data, set] = useState({ lessons: [], sets: [] }),
    [level, filter] = useState("N5"),
    [ids, select] = useState([]),
    [field, mode] = useState("name"),
    [title, name] = useState(""),
    [file, attach] = useState(null),
    [message, note] = useState(""),
    [busy, lock] = useState(false),
    [preview, show] = useState("");
  const refresh = async () => set(await api("admin/certifications"));
  async function work(fn) {
    lock(true);
    note("");
    try {
      await fn();
    } catch (e) {
      note(e.message);
    } finally {
      lock(false);
    }
  }
  useEffect(() => {
    work(refresh);
  }, []);
  useEffect(
    () => () => {
      if (preview) URL.revokeObjectURL(preview);
    },
    [preview],
  );
  const groups = {};
  for (const l of data.lessons.filter((l) => l.level === level))
    (groups[l.number] ??= {})[l.kind] = l;
  function toggle(items) {
    const keys = items.filter(Boolean).map((l) => l.id);
    select(
      keys.every((k) => ids.includes(k))
        ? ids.filter((k) => !keys.includes(k))
        : [...new Set([...ids, ...keys])],
    );
  }
  async function submit(test) {
    if (!ids.length || !title.trim() || !file)
      throw Error("Enter a title, select lessons and upload a PDF.");
    if (file.size > 5242880) throw Error("Use a PDF up to 5 MB.");
    const pdf = await new Promise((ok, no) => {
      const r = new FileReader();
      r.onload = () => ok(r.result.split(",")[1]);
      r.onerror = no;
      r.readAsDataURL(file);
    });
    const result = await api("admin/certifications", {
      ids,
      field,
      title,
      pdf,
      preview: test,
    });
    if (test) {
      show(
        URL.createObjectURL(
          new Blob(
            [Uint8Array.from(atob(result.pdf), (c) => c.charCodeAt(0))],
            { type: "application/pdf" },
          ),
        ),
      );
      note("Sample ready. Check the placement before publishing.");
    } else {
      await refresh();
      show("");
      select([]);
      name("");
      note("Published. Existing test completions count.");
    }
  }
  return (
    <div className="box certs">
      <fieldset disabled={busy}>
        <h2>New certificate</h2>
        <div className="pair">
          <label>
            Certificate title
            <input
              value={title}
              onChange={(e) => name(e.target.value)}
              placeholder="Tokyo · First steps"
            />
          </label>
          <label>
            Print on certificate
            <select
              value={field}
              onChange={(e) => {
                mode(e.target.value);
                show("");
              }}
            >
              <option value="name">Display name</option>
              <option value="username">Username</option>
            </select>
          </label>
        </div>
        <p>
          Upload one PDF page up to 5 MB. Put one selectable{" "}
          <code>&lt;NAME&gt;</code> in a separate horizontal text box on a plain
          background. Leave room on both sides for long names.{" "}
          <a href="/BenGo-template.pdf" download>
            Download sample
          </a>
        </p>
        <input
          type="file"
          accept="application/pdf"
          onChange={(e) => {
            attach(e.target.files[0]);
            show("");
          }}
        />
        <h3>Required tests · {ids.length} selected</h3>
        <p>
          Every selected test must be finished. Selections stay checked across
          levels.
        </p>
        <div className="pair">
          <select value={level} onChange={(e) => filter(e.target.value)}>
            {levels.map((l) => (
              <option key={l}>{l}</option>
            ))}
          </select>
          <button className="light" onClick={() => select([])}>
            Clear all levels
          </button>
        </div>
        <div className="lessonChoices">
          <table>
            <thead>
              <tr>
                <th>Lesson</th>
                {["word", "grammar", "kanji"].map((k) => (
                  <th key={k}>
                    <button
                      className="light"
                      onClick={() =>
                        toggle(Object.values(groups).map((g) => g[k]))
                      }
                    >
                      {k === "word" ? "Vocabulary" : k}
                    </button>
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {Object.entries(groups).map(([n, g]) => (
                <tr key={n}>
                  <td>
                    <button
                      className="light"
                      onClick={() => toggle(Object.values(g))}
                    >
                      {level} · {n} · {Object.values(g)[0].title}
                    </button>
                  </td>
                  {["word", "grammar", "kanji"].map((k) => (
                    <td key={k}>
                      {g[k] ? (
                        <input
                          type="checkbox"
                          aria-label={level + " " + n + " " + k}
                          title={g[k].title}
                          checked={ids.includes(g[k].id)}
                          onChange={() => toggle([g[k]])}
                        />
                      ) : (
                        "—"
                      )}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <p role="status">{busy ? "Working…" : message}</p>
        <button className="light" onClick={() => work(() => submit(true))}>
          Check PDF & preview
        </button>{" "}
        <button disabled={!preview} onClick={() => work(() => submit(false))}>
          Publish certificate
        </button>
        {preview && <iframe title="Sample certificate" src={preview} />}
        <h2>Certificate sets</h2>
        {data.sets.map((x) => (
          <section key={x.id}>
            <div className="certRow">
              <div>
                <strong>{x.title}</strong>
                <p>
                  {x.ids.length} tests ·{" "}
                  {x.field === "name" ? "Display name" : "Username"} ·{" "}
                  {x.issued} issued
                </p>
                <details>
                  <summary>Requirements</summary>
                  {data.lessons
                    .filter((l) => x.ids.includes(l.id))
                    .map((l) => (
                      <div key={l.id}>
                        {l.level} · {l.number} · {l.kind} · {l.title}
                      </div>
                    ))}
                </details>
              </div>
              <button
                className="light"
                onClick={() =>
                  work(async () => {
                    await api("admin/certifications", {
                      id: x.id,
                      active: !x.active,
                    });
                    await refresh();
                  })
                }
              >
                {x.active ? "Archive" : "Republish"}
              </button>
            </div>
            <SavedDesign api={api} group={x} refresh={refresh} />
          </section>
        ))}
      </fieldset>
    </div>
  );
}

function Studio() {
  const [game, pick] = useState("train");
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
      const result = await api("studio/login", fields);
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
    "Arcade & scenes",
    ...(data?.ai
      ? ["Certifications", "Payments", "People", "Rooms", "AI settings"]
      : []),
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
            <Field name="username" label="Email or username" />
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
                <React.Fragment key={t}>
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
                  {view === t && t === "Arcade & scenes" && (
                    <section className="gamesNav">
                      {Object.entries(gameNames).map(([k, name]) => (
                        <button
                          key={k}
                          className={game === k ? "chosen" : ""}
                          onClick={() => pick(k)}
                        >
                          {name}
                        </button>
                      ))}
                    </section>
                  )}
                </React.Fragment>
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
            {view !== "Payments" &&
              view !== "Certifications" &&
              view !== "Arcade & scenes" && (
                <div className="stats">
                  {stats.map(([title, count]) => (
                    <div key={title} className="box">
                      <small>{title}</small>
                      <strong>{count}</strong>
                    </div>
                  ))}
                </div>
              )}
            {view === "Payments" ? (
              <Payments api={api} />
            ) : view === "Certifications" ? (
              <Certifications api={api} />
            ) : view === "Arcade & scenes" ? (
              <GameLibrary
                game={game}
                pick={pick}
                key={game}
                api={api}
                admin={!!data.ai}
              />
            ) : view === "Question bank" ? (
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
