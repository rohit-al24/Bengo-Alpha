import { randomBytes, createHash } from "node:crypto";
import { fileURLToPath } from "node:url";
import { z } from "zod";
import { check } from "./ai.js";
import { PDFDocument, StandardFonts, rgb } from "pdf-lib";
import {
  createCanvas,
  loadImage,
  GlobalFonts,
  DOMMatrix,
  ImageData,
  Path2D,
} from "@napi-rs/canvas";
import { existsSync } from "node:fs";
for (const [key, v] of Object.entries({ DOMMatrix, ImageData, Path2D }))
  globalThis[key] ??= v;
for (const [f, family] of [
  ["Roboto.ttf", "BenLatin"],
  ["notosansjp.ttf", "BenJapan"],
  ["notosanstamil.ttf", "BenTamil"],
]) {
  const p = fileURLToPath(new URL("../app/fonts/" + f, import.meta.url));
  if (existsSync(p)) GlobalFonts.registerFromPath(p, family);
}
// Flatten the template once. Uploaded PDF actions, attachments and old marker text never enter student PDFs.
export async function prepareTemplate(bytes) {
  check(
    bytes.length <= 5 * 1024 * 1024 &&
      bytes.subarray(0, 5).toString() === "%PDF-",
    "Choose a PDF up to 5 MB.",
  );
  const pdf = await import("pdfjs-dist/legacy/build/pdf.mjs");
  const task = pdf.getDocument({
    data: new Uint8Array(bytes),
    isEvalSupported: false,
    disableFontFace: true,
    standardFontDataUrl: fileURLToPath(
      new URL("./node_modules/pdfjs-dist/standard_fonts/", import.meta.url),
    ),
    maxImageSize: 18000000,
    stopAtErrors: true,
  });
  try {
    const doc = await task.promise;
    check(doc.numPages === 1, "Use a single-page certificate.");
    const page = await doc.getPage(1);
    const base = page.getViewport({ scale: 1 });
    check(
      !page.rotate &&
        base.width >= 100 &&
        base.height >= 100 &&
        Math.max(base.width, base.height) < 3000,
      "Export a standard unrotated page.",
    );
    const scale = Math.min(3, 2600 / Math.max(base.width, base.height)),
      view = page.getViewport({ scale });
    const items = (
      await page.getTextContent({ disableNormalization: true })
    ).items.filter((i) => i.str?.trim());
    const matches = [];
    for (let i = 0; i < items.length; i++) {
      let value = "";
      for (let j = i; j < items.length && value.length < 6; j++) {
        value += items[j].str.trim();
        if (value === "<NAME>") matches.push([items[i], items[j]]);
        if (!"<NAME>".startsWith(value)) break;
      }
    }
    check(
      matches.length === 1,
      "Place one selectable <NAME> tag in its own text box. Scanned or outlined letters cannot be detected.",
    );
    const [[first, last]] = matches;
    const [left, baseline] = view.convertToViewportPoint(
      first.transform[4],
      first.transform[5],
    );
    const right =
      view.convertToViewportPoint(last.transform[4], last.transform[5])[0] +
      last.width * scale;
    const size = first.height * scale;
    check(
      size > 3 &&
        right > left &&
        Math.abs(first.transform[1]) < 0.01 &&
        Math.abs(first.transform[5] - last.transform[5]) < 1,
      "Use a horizontal <NAME> tag.",
    );
    const c = createCanvas(Math.ceil(view.width), Math.ceil(view.height)),
      ctx = c.getContext("2d");
    await page.render({
      canvasContext: ctx,
      viewport: view,
      annotationMode: pdf.AnnotationMode.DISABLE,
    }).promise;
    const [r, g, b] = ctx.getImageData(
      Math.max(0, Math.floor(left - 2)),
      Math.floor(baseline),
      1,
      1,
    ).data;
    ctx.fillStyle = "rgb(" + [r, g, b].join(",") + ")";
    ctx.fillRect(
      Math.floor(left - 1),
      Math.floor(baseline - size),
      Math.ceil(right - left + 3),
      Math.ceil(size * 1.3 + 2),
    );
    return {
      background: c.toBuffer("image/png"),
      layout: {
        width: base.width,
        height: base.height,
        center: (left + right) / 2 / scale,
        y: base.height - baseline / scale,
        size: size / scale,
      },
    };
  } catch (e) {
    if (e.status) throw e;
    check(
      false,
      "Could not read this PDF. Export an unlocked, single-page template.",
    );
  } finally {
    await task.destroy();
  }
}
export async function personalize(background, layout, name) {
  const { width, height, center, y, size } = layout;
  const pdf = await PDFDocument.create(),
    page = pdf.addPage([width, height]);
  page.drawImage(await pdf.embedPng(background), { x: 0, y: 0, width, height });
  const max = Math.min(center, width - center) * 1.82;
  const font = await pdf.embedFont(StandardFonts.HelveticaBold);
  if (/^[ -~]+$/.test(name)) {
    const pt = Math.min(size, max / font.widthOfTextAtSize(name, 1));
    page.drawText(name, {
      font,
      size: pt,
      x: center - font.widthOfTextAtSize(name, pt) / 2,
      y,
      color: rgb(0.13, 0.1, 0.31),
    });
  } else {
    const c = createCanvas(Math.ceil(max * 3), Math.ceil(size * 5)),
      ctx = c.getContext("2d");
    ctx.font = "bold " + size * 3 + "px BenLatin, BenJapan, BenTamil";
    ctx.fillStyle = "#211a50";
    ctx.textAlign = "center";
    ctx.fillText(name, c.width / 2, size * 3.5, c.width);
    page.drawImage(await pdf.embedPng(c.toBuffer("image/png")), {
      x: center - max / 2,
      y: y - size * 0.5,
      width: max,
      height: (size * 5) / 3,
    });
  }
  return Buffer.from(await pdf.save());
}
const digest = (t) => createHash("sha256").update(t).digest("hex");
export function awards({ db, one, all, run, now, app }) {
  db.exec(`CREATE TABLE IF NOT EXISTS certifications(id INTEGER PRIMARY KEY,title TEXT,requirements TEXT,field TEXT,layout TEXT,background BLOB,active INTEGER DEFAULT 1);
 CREATE TABLE IF NOT EXISTS issued(uid INTEGER,cert INTEGER,name TEXT,created INTEGER,PRIMARY KEY(uid,cert));
 CREATE TABLE IF NOT EXISTS cert_links(hash TEXT PRIMARY KEY,uid INTEGER,cert INTEGER,expires INTEGER);`);
  for (const table of ["certifications", "issued"]) {
    if (!one("SELECT 1 FROM pragma_table_info(?) WHERE name='edition'", table))
      db.exec(
        "ALTER TABLE " +
          table +
          " ADD COLUMN edition INTEGER NOT NULL DEFAULT 1",
      );
  }
  const previews = new Map();
  async function thumbnail(c) {
    const key = c.id + "-" + c.edition;
    if (previews.has(key)) return previews.get(key);
    const row = one(
      "SELECT background FROM certifications WHERE id=? AND edition=?",
      c.id,
      c.edition,
    );
    if (!row) return null;
    const img = await loadImage(Buffer.from(row.background));
    const scale = 300 / Math.max(img.width, img.height);
    const canvas = createCanvas(
      Math.round(img.width * scale),
      Math.round(img.height * scale),
    );
    const ctx = canvas.getContext("2d");
    ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
    ctx.save();
    ctx.translate(canvas.width / 2, canvas.height / 2);
    ctx.rotate(-0.38);
    ctx.textAlign = "center";
    ctx.fillStyle = "rgba(60,39,132,0.38)";
    ctx.font = "bold 24px BenLatin";
    ctx.fillText("PREVIEW", 0, 8);
    ctx.restore();
    const jpeg = canvas.toBuffer("image/jpeg", 76).toString("base64");
    if (previews.size >= 100) previews.delete(previews.keys().next().value);
    previews.set(key, jpeg);
    return jpeg;
  }
  const catalogue = () =>
    all(
      "SELECT id,kind,level,ordinal number,title FROM lessons s WHERE supplement=0 AND EXISTS(SELECT 1 FROM content WHERE active AND lesson=s.id) ORDER BY level DESC,ordinal,kind",
    );
  const completed = (uid) =>
    new Set(
      all(
        "SELECT s.id FROM lessons s JOIN quizzes q ON q.setKey=coalesce(s.legacyKey,'lesson:'||s.id) WHERE q.uid=? AND q.mode='checkpoint' AND q.done=1",
        uid,
      ).map((x) => x.id),
    );
  function stamps(uid, done = completed(uid), rows = catalogue()) {
    const groups = new Map();
    for (const x of rows) {
      const k = x.level + "-" + x.number;
      if (!groups.has(k))
        groups.set(k, {
          key: k,
          level: x.level,
          number: x.number,
          parts: [],
          passed: [],
        });
      const g = groups.get(k);
      if (!g.title || x.kind === "word") g.title = x.title;
      g.parts.push(x.kind);
      if (done.has(x.id)) g.passed.push(x.kind);
    }
    return [...groups.values()]
      .filter((g) => g.parts.length === 3)
      .map(({ parts, ...g }) => ({ ...g, earned: g.passed.length === 3 }));
  }
  function summary(uid) {
    const done = completed(uid),
      lookup = new Map(catalogue().map((x) => [x.id, x]));
    const certs = all(
      "SELECT c.id,c.title,c.requirements,c.field,c.edition,c.active,i.edition claimed,i.created,i.name printed FROM certifications c LEFT JOIN issued i ON i.uid=? AND i.cert=c.id WHERE c.active OR i.created IS NOT NULL ORDER BY c.id DESC",
      uid,
    ).map((x) => {
      const ids = JSON.parse(x.requirements),
        progress = ids.filter((id) => done.has(id)).length;
      return {
        id: x.id,
        title: x.title,
        field: x.field,
        printed: x.printed,
        edition: x.edition,
        active: !!x.active,
        updated: !!x.created && x.claimed < x.edition,
        requirements: ids.map((id) => ({
          ...lookup.get(id),
          done: done.has(id),
        })),
        count: ids.length,
        progress,
        available: !!x.created || progress === ids.length,
        issued: !!x.created,
        ids,
      };
    });
    return { stamps: stamps(uid, done, lookup.values()), certificates: certs };
  }
  function admin(get, post) {
    get("admin/certifications", () => ({
      lessons: catalogue(),
      sets: all(
        "SELECT id,title,field,requirements,active,edition,(SELECT count(*) FROM issued WHERE cert=c.id) issued FROM certifications c ORDER BY id DESC",
      ).map((x) => ({ ...x, ids: JSON.parse(x.requirements) })),
    }));
    post("admin/certifications", async (u, b) => {
      if (b.id != null) {
        const id = z.number().int().positive().parse(b.id);
        if (b.preview || b.pdf != null) {
          const saved = one(
            "SELECT field,layout,background,edition FROM certifications WHERE id=?",
            id,
          );
          check(saved, "Unknown certificate.");
          const { background, layout } =
            b.pdf != null
              ? await prepareTemplate(
                  Buffer.from(z.string().max(7100000).parse(b.pdf), "base64"),
                )
              : {
                  background: saved.background,
                  layout: JSON.parse(saved.layout),
                };
          if (b.preview)
            return {
              pdf: (
                await personalize(
                  background,
                  layout,
                  saved.field === "name" ? "Rin Tanaka" : "rin_tanaka",
                )
              ).toString("base64"),
            };
          check(
            run(
              "UPDATE certifications SET background=?,layout=?,edition=edition+1 WHERE id=? AND edition=?",
              background,
              JSON.stringify(layout),
              id,
              z.number().int().positive().parse(b.edition),
            ).changes,
            "Design changed. Refresh before replacing.",
            409,
          );
          return { ok: true };
        }
        const active = z.boolean().parse(b.active);
        check(
          run(
            "UPDATE certifications SET edition=edition+CASE WHEN active=0 AND ?=1 THEN 1 ELSE 0 END,active=? WHERE id=?",
            Number(active),
            Number(active),
            id,
          ).changes,
          "Unknown certificate.",
        );
        return { ok: true };
      }
      const title = z.string().trim().min(1).max(90).parse(b.title);
      const field = z.enum(["name", "username"]).parse(b.field);
      const ids = [
        ...new Set(
          z.array(z.number().int().positive()).min(1).max(2000).parse(b.ids),
        ),
      ];
      const valid = new Set(catalogue().map((x) => x.id));
      check(
        ids.every((id) => valid.has(id)),
        "Check lesson selections.",
      );
      const { background, layout } = await prepareTemplate(
        Buffer.from(z.string().max(7100000).parse(b.pdf), "base64"),
      );
      if (b.preview)
        return {
          pdf: (
            await personalize(
              background,
              layout,
              field === "name" ? "Rin Tanaka" : "rin_tanaka",
            )
          ).toString("base64"),
        };
      const result = run(
        "INSERT INTO certifications(title,field,requirements,layout,background) VALUES(?,?,?,?,?)",
        title,
        field,
        JSON.stringify(ids),
        JSON.stringify(layout),
        background,
      );
      return { id: Number(result.lastInsertRowid) };
    });
  }
  function learner(post) {
    post("path-awards", async (u) => {
      const result = summary(u.id);
      for (const c of result.certificates) c.preview = await thumbnail(c);
      return result;
    });
    post("certificate", (u, b) => {
      const id = z.number().int().positive().parse(b.id);
      const cert = summary(u.id).certificates.find((c) => c.id === id);
      check(cert?.available, "Complete all selected lesson tests first.", 403);
      run(
        "INSERT INTO issued(uid,cert,name,created,edition) VALUES(?,?,?,?,?) ON CONFLICT(uid,cert) DO UPDATE SET edition=excluded.edition",
        u.id,
        id,
        u[cert.field],
        now(),
        cert.edition,
      );
      run("DELETE FROM cert_links WHERE expires<=?", now());
      const token = randomBytes(32).toString("hex");
      run(
        "INSERT INTO cert_links VALUES(?,?,?,?)",
        digest(token),
        u.id,
        id,
        now() + 600000,
      );
      return {
        url: "/certificate/" + token,
        name: one("SELECT name FROM issued WHERE uid=? AND cert=?", u.id, id)
          .name,
      };
    });
  }
  app.get("/certificate/:token", async (req, res) => {
    res.set({
      "Cache-Control": "private, no-store",
      "Referrer-Policy": "no-referrer",
      "X-Robots-Tag": "noindex",
    });
    const row = one(
      "SELECT c.id,c.layout,c.background,i.name FROM cert_links l JOIN users u ON u.id=l.uid JOIN certifications c ON c.id=l.cert JOIN issued i ON i.uid=l.uid AND i.cert=l.cert WHERE l.hash=? AND l.expires>? AND u.active",
      digest(req.params.token),
      now(),
    );
    if (!row)
      return res
        .status(410)
        .send("Link expired. Open your certificate again from BenGo.");
    if (!req.query.pdf)
      return res.sendFile(
        fileURLToPath(new URL("./public/certificate.html", import.meta.url)),
      );
    res
      .type("application/pdf")
      .set(
        "Content-Disposition",
        (req.query.pdf === "save" ? "attachment" : "inline") +
          '; filename="BenGo-' +
          row.id +
          '.pdf"',
      )
      .send(
        await personalize(row.background, JSON.parse(row.layout), row.name),
      );
  });
  return { summary, stamps, learner, admin };
}
