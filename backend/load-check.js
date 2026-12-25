// Uses a new disposable local database. No externally configurable target.
import { fork } from "node:child_process";
import { fileURLToPath } from "node:url";
import { randomUUID } from "node:crypto";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { once } from "node:events";
import { unlinkSync } from "node:fs";
import { createApp } from "./server.js";

if (process.argv[2] === "serve" && process.send) {
  const path = join(tmpdir(), "bengo-load-" + randomUUID() + ".sqlite");
  const app = createApp({
    path,
    env: { APP_SECRET: randomUUID(), ADMIN_PASSWORD: randomUUID() },
  });
  const server = app.listen(0, "127.0.0.1", () =>
    process.send(server.address().port),
  );
  process.once("message", () =>
    server.close(() => {
      app.locals.db.close();
      unlinkSync(path);
      process.exit(0);
    }),
  );
} else {
  const server = fork(fileURLToPath(import.meta.url), ["serve"]);
  try {
    const [port] = await once(server, "message");
    async function req(route, token, b) {
      const r = await fetch("http://127.0.0.1:" + port + "/api/" + route, {
        method: b ? "POST" : "GET",
        headers: {
          authorization: "Bearer " + token,
          "content-type": "application/json",
        },
        body: JSON.stringify(b),
      });
      const x = await r.json();
      if (!r.ok) throw Error(route + " " + r.status);
      return x;
    }
    const tokens = [];
    for (let i = 0; i < 20; i++) {
      const password = randomUUID();
      const user = await req("register", "", {
        email: "user" + i + "@test.example",
        confirmPassword: password,
        username: "person" + i,
        name: "Test",
        password,
        lang: "Both",
        level: "N5",
        target: "N3",
      });
      tokens.push(user.token);
      await req("me", user.token);
    }
    const results = [];
    let failures = 0;
    const start = performance.now();
    await Promise.all(
      tokens.map(async (token, i) => {
        for (let j = 0; j < 20; j++) {
          const t = performance.now(),
            mode = (i + j) % 4;
          try {
            if (mode === 0)
              await req("learn", token, { id: 1 + Math.floor(j / 4) });
            else await req(mode === 1 ? "me" : "social", token);
          } catch {
            failures++;
          }
          results.push(performance.now() - t);
        }
      }),
    );
    const elapsed = performance.now() - start;
    results.sort((a, b) => a - b);
    console.log({
      requests: results.length,
      clients: tokens.length,
      failures,
      rps: Math.round((results.length * 1000) / elapsed),
      p50ms: Math.round(results[199]),
      p95ms: Math.round(results[379]),
      maximumMs: Math.round(results.at(-1)),
    });
  } finally {
    server.send("stop");
  }
}
