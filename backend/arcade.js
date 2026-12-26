import { check } from "./ai.js";
import { z } from "zod";
import { trips } from "./scenes.js";
const fixed = {
  train: [
    "東京行きは三番線です。|3|1|2|5",
    "次は新宿です。|新宿|東京|京都|大阪",
    "九時半に出発します。|09:30|09:00|10:30|19:30",
    "大阪まで千円です。|¥1,000|¥100|¥500|¥10,000",
    "京都行きは五番線です。|5|4|1|8",
    "次は渋谷です。|渋谷|秋葉原|札幌|東京",
    "七時十五分に着きます。|07:15|07:50|07:05|17:15",
    "右側のドアが開きます。|Right|Left|Both|Neither",
    "次は上野です。|上野|新宿|池袋|京都",
    "二番線に電車が来ます。|2|3|4|1",
  ],
  ramen: [
    "たまごをください。|Egg|Pork|Salt|Onion",
    "ねぎをお願いします。|Spring onion|Seaweed|Garlic|Chicken",
    "みそラーメンを一つ。|Miso|Soy|Salt|Rice",
    "のりを二枚ください。|Seaweed × 2|Egg × 2|Seaweed × 3|Pork × 2",
    "水を二つください。|Water × 2|Tea × 2|Water × 1|Juice × 2",
    "辛くしないでください。|No chili|Extra chili|No salt|Extra salt",
    "ご飯を少しください。|Small rice|Large rice|Soup|Bread",
    "チャーシューをください。|Roast pork|Chicken|Egg|Beef",
    "お茶を一つください。|Tea|Coffee|Milk|Water",
    "にんにくを入れてください。|Garlic|Bean sprouts|Egg|Corn",
  ],
  castle: [
    "木 ＋ 木|林|村|本|休",
    "人（亻） ＋ 木|休|体|林|本",
    "日 ＋ 月|明|時|晴|日",
    "女 ＋ 子|好|妹|姉|母",
    "門 ＋ 日|間|聞|閉|開",
    "門 ＋ 耳|聞|間|開|閉",
    "木 ＋ 林|森|本|村|机",
    "田 ＋ 力|男|町|思|畑",
    "人（亻） ＋ 本|体|休|仲|何",
    "日 ＋ 寺|時|明|晴|暗",
  ],
  builder: [
    "I drink water.|私は/水を/飲みます",
    "I go to school.|私は/学校へ/行きます",
    "I read a book.|私は/本を/読みます",
    "This is my umbrella.|これは/私の/傘です",
    "My sister likes cats.|妹は/猫が/好きです",
    "I ate sushi yesterday.|昨日/すしを/食べました",
    "I go home by train.|私は/電車で/帰ります",
    "Tokyo is a large city.|東京は/大きな/町です",
    "The bank is next to the station.|銀行は/駅の/隣です",
    "I can speak Japanese.|私は/日本語が/話せます",
  ],
};

const levels = ["N5", "N4", "N3", "N2", "N1"];
const kinds = [
  "slash",
  "train",
  "ramen",
  "builder",
  "sound",
  "castle",
  "detective",
  "type",
  "scene",
  "raid",
  "royale",
];
const code = z.enum(kinds),
  level = z.enum(levels),
  short = z.string().trim().min(1).max(240);
const row = z
  .object({
    id: z.number().int().positive().optional(),
    game: code,
    level,
    topic: z.string().trim().max(60).default(""),
    prompt: short,
    answer: short,
    others: z.array(short).max(3).default([]),
    kana: z.string().trim().max(160).default(""),
    cue: z.string().trim().max(180).default(""),
    hint: z.string().trim().max(240).default(""),
    enabled: z.boolean().default(true),
  })
  .superRefine((x, c) => {
    const fail = (message) => c.addIssue({ code: "custom", message });
    const choices = [x.answer, ...x.others];
    if (x.game === "scene" && (!x.topic || !x.cue))
      fail("Give the scene a topic and a task.");
    if (x.game === "builder") {
      const parts = x.answer.split("/");
      if (
        parts.length < 2 ||
        parts.length > 8 ||
        parts.some((p) => !p.trim()) ||
        new Set(parts).size !== parts.length ||
        x.others.length
      )
        fail(
          "Enter 2–8 distinct sentence pieces separated by / and leave alternatives empty.",
        );
    } else if (
      x.game !== "type" &&
      (!x.others.length || new Set(choices).size !== choices.length)
    )
      fail("Add 1–3 distinct incorrect choices.");
    if (x.game === "castle" && (!x.kana || !x.cue))
      fail("Enter the component readings and the answer reading.");
  });
const readings = {
  木: "き",
  "人（亻）": "ひと・にんべん",
  日: "ひ",
  女: "おんな",
  門: "もん",
  田: "た",
  月: "つき",
  子: "こ",
  耳: "みみ",
  林: "はやし",
  力: "ちから",
  本: "ほん",
  寺: "てら",
  村: "むら",
  休: "やすむ",
  体: "からだ",
  明: "あかるい",
  時: "とき",
  晴: "はれ",
  好: "すき",
  妹: "いもうと",
  姉: "あね",
  母: "はは",
  間: "あいだ",
  聞: "きく",
  閉: "しめる",
  開: "あける",
  森: "もり",
  机: "つくえ",
  男: "おとこ",
  町: "まち",
  思: "おもう",
  畑: "はたけ",
  仲: "なか",
  何: "なに",
  暗: "くらい",
  火: "ひ",
  炎: "ほのお",
  水: "みず",
  土: "つち",
  山: "やま",
  石: "いし",
  岩: "いわ",
  川: "かわ",
  口: "くち",
  鳥: "とり",
  鳴: "なく",
  犬: "いぬ",
  大: "おおきい",
  夕: "ゆう",
  名: "な",
  魚: "さかな",
  羊: "ひつじ",
  鮮: "あざやか",
  金: "かね",
  艮: "こん",
  銀: "ぎん",
  銅: "どう",
  鉄: "てつ",
  見: "みる",
  親: "おや",
  立: "たつ",
  目: "め",
  心: "こころ",
  相: "あい",
  想: "そう",
  意: "い",
  音: "おと",
  海: "うみ",
  毎: "まい",
  氵: "さんずい",
  池: "いけ",
  湖: "みずうみ",
  古: "ふるい",
  胡: "こ",
  十: "じゅう",
  千: "せん",
  百: "ひゃく",
  白: "しろ",
  一: "いち",
  二: "に",
  三: "さん",
  品: "しな",
  言: "いう",
  語: "ご",
  吾: "われ",
  話: "はなす",
  読: "よむ",
  売: "うる",
  計: "けい",
  舌: "した",
  早: "はやい",
  草: "くさ",
  艹: "くさかんむり",
  花: "はな",
  化: "か",
  苗: "なえ",
  茶: "ちゃ",
  安: "やすい",
  宀: "うかんむり",
  家: "いえ",
  室: "しつ",
  空: "そら",
};
fixed.castle.push(
  "火 ＋ 火|炎|水|土|山",
  "山 ＋ 石|岩|石|山|川",
  "口 ＋ 鳥|鳴|鳥|犬|口",
  "夕 ＋ 口|名|夕|月|日",
  "十 ＋ 口|古|千|百|田",
  "一 ＋ 白|百|十|千|二",
  "口 ＋ 口 ＋ 口|品|口|古|日",
  "日 ＋ 十|早|古|明|百",
  "宀 ＋ 女|安|家|室|空",
  "言 ＋ 十|計|語|話|読",
);

fixed.builder.push(
  "I eat bread every morning.|毎朝/パンを/食べます",
  "I bought a new bag.|新しい/かばんを/買いました",
  "I meet a friend at the station.|駅で/友達に/会います",
  "It rained yesterday.|昨日は/雨が/降りました",
  "I listen to music.|私は/音楽を/聞きます",
  "The cat is on the chair.|猫は/いすの/上にいます",
  "I will visit Kyoto tomorrow.|明日/京都へ/行きます",
  "I get up at seven.|私は/七時に/起きます",
  "I want to watch a movie.|私は/映画を/見たいです",
  "I study in the library.|図書館で/勉強します",
);
for (const [i, city] of [
  "横浜",
  "東京",
  "品川",
  "上野",
  "池袋",
  "大阪",
  "京都",
  "名古屋",
  "神戸",
  "千葉",
].entries()) {
  const n = i + 1;
  fixed.train.push(
    city +
      "行きは" +
      n +
      "番線から出ます。|" +
      [n, n + 1, n + 2, n + 3].join("|"),
    city +
      "行きの出発は" +
      (n + 5) +
      "時です。|" +
      [n + 5, n + 4, n + 6, n + 7]
        .map((x) => String(x).padStart(2, "0") + ":00")
        .join("|"),
  );
}
for (const [jp, en, other] of [
  ["みそラーメン", "Miso ramen", "Salt ramen"],
  ["しょうゆラーメン", "Soy ramen", "Miso ramen"],
  ["お茶", "Tea", "Water"],
  ["おにぎり", "Rice ball", "Egg"],
  ["サラダ", "Salad", "Rice"],
  ["ゆで卵", "Boiled egg", "Fried egg"],
  ["オレンジジュース", "Orange juice", "Apple juice"],
  ["カレー", "Curry", "Rice"],
  ["プリン", "Pudding", "Ice cream"],
  ["コーヒー", "Coffee", "Tea"],
]) {
  for (const n of [1, 2])
    fixed.ramen.push(
      jp +
        "を" +
        (n === 1 ? "一つ" : "二つ") +
        "お願いします。|" +
        [
          en + " × " + n,
          other + " × " + n,
          en + " × " + (3 - n),
          other + " × " + (3 - n),
        ].join("|"),
    );
}
export function arcadeBank({ db, one, all, run, shuffle, atomic, ai }) {
  db.exec(`CREATE TABLE IF NOT EXISTS arcade_bank(id INTEGER PRIMARY KEY,game TEXT,level TEXT,topic TEXT,prompt TEXT,body TEXT,enabled INTEGER,chapter INTEGER DEFAULT 0,branch INTEGER DEFAULT 0,UNIQUE(game,level,topic,prompt,chapter,branch));
 CREATE TABLE IF NOT EXISTS arcade_rules(game TEXT PRIMARY KEY,rounds INTEGER);
 CREATE TABLE IF NOT EXISTS arcade_seen(uid INTEGER,qid INTEGER,n INTEGER,PRIMARY KEY(uid,qid));
 CREATE TABLE IF NOT EXISTS scene_runs(uid INTEGER,topic TEXT,deck TEXT,PRIMARY KEY(uid,topic));`);
  if (!one("SELECT 1 FROM pragma_table_info('arcade_rules') WHERE name='xp'"))
    db.exec(
      "ALTER TABLE arcade_rules ADD COLUMN xp INTEGER NOT NULL DEFAULT 5",
    );
  const xp = (game) => one("SELECT xp FROM arcade_rules WHERE game=?", game).xp;
  const insert = (x, chapter = 0, branch = 0) =>
    run(
      "INSERT INTO arcade_bank(game,level,topic,prompt,body,enabled,chapter,branch) VALUES(?,?,?,?,?,?,?,?)",
      x.game,
      x.level,
      x.topic,
      x.prompt,
      JSON.stringify(x),
      Number(x.enabled),
      chapter,
      branch,
    );
  if (!one("SELECT 1 FROM flags WHERE name='arcadeBank1'"))
    atomic(() => {
      for (const game of kinds)
        run(
          "INSERT OR IGNORE INTO arcade_rules(game,rounds) VALUES(?,?)",
          game,
          game === "scene" ? 4 : game === "royale" ? 12 : 6,
        );
      for (const [game, lines] of Object.entries(fixed))
        for (const line of lines) {
          const [prompt, answer, ...others] = line.split("|");
          const x = { game, level: "N5", prompt, answer, others };
          if (game === "castle") {
            x.kana = prompt
              .split(" ＋ ")
              .map((p) => readings[p])
              .join(" ＋ ");
            x.cue = readings[answer];
          }
          insert(row.parse(x));
        }
      for (const [topic, deck] of Object.entries(trips))
        deck.forEach((line, i) =>
          (Array.isArray(line) ? line : [line]).forEach((v, branch) => {
            const [cue, prompt, answer, b, c, hint] = v.split("|");
            insert(
              row.parse({
                game: "scene",
                level: "N5",
                topic,
                cue,
                prompt,
                answer,
                others: [b, c],
                hint,
              }),
              topic === "Lost luggage" ? i + 1 : 0,
              branch,
            );
          }),
        );
      run("INSERT INTO flags VALUES('arcadeBank1')");
    });
  const unpack = (r) => ({
    ...JSON.parse(r.body),
    id: r.id,
    chapter: r.chapter,
    branch: r.branch,
  });
  const rounds = (game) =>
    one("SELECT rounds FROM arcade_rules WHERE game=?", game).rounds;
  const range = (u) => levels.slice(0, levels.indexOf(u.level) + 1);
  function pick(uid, game, allowed, count, topic = null) {
    const pool = all(
      `SELECT b.*,coalesce(s.n,0) times FROM arcade_bank b LEFT JOIN arcade_seen s ON b.id=s.qid AND s.uid=? WHERE enabled AND game=? AND level IN(SELECT value FROM json_each(?)) AND (? IS NULL OR topic=?) AND chapter!=2`,
      uid,
      game,
      JSON.stringify(allowed),
      topic,
      topic,
    );
    const seen = new Set(),
      chosen = shuffle(pool)
        .sort((a, b) => a.times - b.times)
        .filter((q) => !seen.has(q.prompt) && seen.add(q.prompt))
        .slice(0, count);
    for (const q of chosen)
      run(
        "INSERT INTO arcade_seen VALUES(?,?,1) ON CONFLICT(uid,qid) DO UPDATE SET n=n+1",
        uid,
        q.id,
      );
    return chosen.map(unpack);
  }
  function topics(u) {
    return all(
      "SELECT topic,count(*) n,max(chapter) chapters FROM arcade_bank WHERE enabled AND game='scene' AND level IN (SELECT value FROM json_each(?)) GROUP BY topic ORDER BY max(chapter) DESC,min(id)",
      JSON.stringify(range(u)),
    ).map((x) => ({
      name: x.topic,
      total: x.chapters || Math.min(x.n, rounds("scene")),
    }));
  }
  function route(u, key) {
    const story = key === "Lost luggage";
    const rows = story
      ? all(
          "SELECT * FROM arcade_bank WHERE chapter>0 ORDER BY chapter,branch",
        ).map(unpack)
      : pick(u.id, "scene", range(u), rounds("scene"), key);
    check(rows.length, "Select a published topic.");
    const deck = [];
    for (const x of rows) {
      const stop = { ...x, choices: shuffle([x.answer, ...x.others]) };
      if (x.branch) deck.at(-1).push(stop);
      else deck.push([stop]);
    }
    return deck;
  }
  function admin(get, post) {
    get("admin/arcade", (u, b, r) => {
      const game = code.parse(r.query.game),
        l = r.query.level ? level.parse(r.query.level) : null;
      return {
        rounds: rounds(game),
        xp: xp(game),
        rows: all(
          "SELECT * FROM arcade_bank WHERE game=? AND (? IS NULL OR level=?) ORDER BY id DESC",
          game,
          l,
          l,
        ).map(unpack),
      };
    });
    post("admin/arcade", (u, b) =>
      atomic(() => {
        const game = code.parse(b.game);
        if (b.rounds != null)
          run(
            "UPDATE arcade_rules SET rounds=? WHERE game=?",
            z
              .number()
              .int()
              .min(game === "royale" ? 12 : 1)
              .max(30)
              .parse(b.rounds),
            game,
          );
        if (b.xp != null) {
          check(game !== "royale", "Battle Royale uses its own scoring rules.");
          run(
            "UPDATE arcade_rules SET xp=? WHERE game=?",
            z.number().int().min(0).max(1000).parse(b.xp),
            game,
          );
        }
        if (b.rows != null)
          for (const raw of z
            .array(z.object({}).passthrough())
            .min(1)
            .max(200)
            .parse(b.rows)) {
            const x = row.parse({ ...raw, game });
            const old = x.id
              ? one(
                  "SELECT * FROM arcade_bank WHERE game=? AND id=?",
                  game,
                  x.id,
                )
              : null;
            check(!x.id || old, "This row no longer exists.");
            if (old?.chapter)
              check(
                x.enabled &&
                  x.topic === old.topic &&
                  x.level === old.level &&
                  x.others.length === 2,
                "Keep the story structure, level and three replies.",
              );
            else
              check(
                game !== "scene" || x.topic !== "Lost luggage",
                "Choose another topic for standalone tasks.",
              );
            check(
              !one(
                "SELECT id FROM arcade_bank WHERE game=? AND topic=? AND level=? AND prompt=? AND chapter=? AND branch=? AND id!=?",
                game,
                x.topic,
                x.level,
                x.prompt,
                old?.chapter ?? 0,
                old?.branch ?? 0,
                x.id ?? 0,
              ),
              "This prompt already exists for this topic and level.",
              409,
            );
            if (!old) insert(x);
            else
              run(
                "UPDATE arcade_bank SET level=?,topic=?,prompt=?,body=?,enabled=? WHERE id=?",
                x.level,
                x.topic,
                x.prompt,
                JSON.stringify(x),
                Number(x.enabled),
                x.id,
              );
          }
        return { ok: true };
      }),
    );
    post("admin/arcade/draft", async (u, b) => {
      check(u.aiAccess, "AI disabled.", 403);
      const topic = z.string().trim().min(1).max(60).parse(b.topic),
        l = level.parse(b.level);
      const avoid = all(
        "SELECT prompt,json_extract(body,'$.cue') cue FROM arcade_bank WHERE topic=? AND game='scene' ORDER BY id DESC LIMIT 12",
        topic,
      );
      const draft = await ai.sceneDraft(topic, l, avoid);
      return {
        rows: z
          .array(z.object({}).passthrough())
          .min(1)
          .max(10)
          .parse(draft.rows)
          .map(({ prompt, answer, others, hint, cue }) =>
            row.parse({
              game: "scene",
              topic,
              level: l,
              prompt,
              answer,
              others,
              hint,
              cue,
            }),
          ),
      };
    });
  }
  return { xp, rounds, range, pick, topics, route, admin, readings };
}
