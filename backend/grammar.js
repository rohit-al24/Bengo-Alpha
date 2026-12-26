import { readFileSync } from "node:fs";
const read = (name) =>
  readFileSync(new URL("./data/" + name, import.meta.url), "utf8");
const higher = {
  ようになった:
    "が読める|ようになりました/ためにしました/ことでしました|漢字 新聞 小説 雑誌 手紙 日本語 英語 楽譜 地図 ひらがな カタカナ この本 説明書",
  ことにする:
    "に応募する|ことにしました/ことをなりました/ことがしました|大会 試験 求人 コンテスト 募集 会社 企画 奨学金 プログラム 写真展 作文大会 面接 ボランティア活動",
  ばかりだ:
    "に着いた|ばかりです/ながらです/ようにです|駅 空港 学校 家 会社 東京 京都 大阪 ホテル 港 公園 会場 病院",
  によると:
    "、明日は雨です。|によると/にとって/にわたって|予報 ニュース 新聞 ラジオ テレビ 最新の予報 今朝の天気予報 先生の話 気象庁の発表 昨夜の放送 天気アプリ 母の話 地元の新聞",
  うちに:
    "明るい|うちに/ながら/たり|帰ろう 出発しよう 散歩しよう 歩こう 探そう 終わらせよう 買い物に行こう 写真を撮ろう 掃除しよう 山を下りよう 海を見よう 公園に行こう 駅まで行こう",
  わけではない:
    "が嫌いな|わけではない/ことにする/ばかりに|魚 野菜 料理 仕事 日本語 数学 勉強 運動 読書 旅行 音楽 映画 英語",
  に伴って:
    "、需要も増えた。|に伴って/に伴うを/を伴いに|人口の増加 観光客の増加 所得の増加 経済の発展 技術の進歩 都市化 産業の発展 普及 景気の回復 市場の拡大 交通の発達 利用者の増加 環境の変化",
  に限らず:
    "、海外でも人気だ。|に限らず/に限るを/を限らないに|日本 国内 東京 大阪 京都 北海道 中国 韓国 インド フランス イタリア イギリス アメリカ",
  ざるを得ない:
    "を変え|ざるを得ない/ざるに得ない/ざるが得ない|計画 日程 方針 予定 方法 考え 目標 場所 内容 時間 制度 規則 戦略",
  に対して:
    "答えた。|に対して/を対して/に対するを|質問 問い 意見 要望 相談 批判 提案 依頼 疑問 抗議 指摘 問い合わせ 反論",
  を踏まえて:
    "判断する。|を踏まえて/に踏まえて/が踏まえて|結果 状況 調査 意見 経験 事実 記録 報告 助言 事情 予算 条件 前例",
  にほかならない:
    "これは|にほかならない/をほかならない/でほかならない|努力の結果 成功の証 愛情の表れ 事実 誤解 勝利 挑戦 偶然 成果 進歩 証拠 信頼の証 失敗",
  を余儀なくされる:
    "。|を余儀なくされた/に余儀なくされた/が余儀なくされた|変更 中止 退職 引っ越し 延期 撤退 休業 閉店 帰国 入院 避難 辞任 転職",
  とはいえ:
    "、まだ寒い。|とはいえ/とは言うを/とはいえばに|春 四月 五月 暖かい地方 昼間 南の島 三月 初夏 晴天 暖冬 室内 午後 正午",
};
function variations(card) {
  if (!card.book) {
    const spec = higher[card.jp];
    if (!spec) return [];
    const [stub, options, words] = spec.split("|");
    return words
      .split(" ")
      .map((w) => [
        card.jp === "うちに"
          ? stub + "（　）" + w + "。"
          : card.jp === "にほかならない"
            ? stub + w + "（　）。"
            : stub.endsWith("。")
              ? w + "（　）" + stub
              : w + stub + "（　）。",
        options.split("/"),
      ]);
  }
  const rows = book[card.book - 1].grammar,
    index = rows.findIndex((g) => g[0] === card.jp);
  if (index < 0) return [];
  const row = rows[index],
    slot = slots[card.book - 1][index];
  if (!slot) return [[row[5], row[6]]];
  const words = slot.split(" ");
  if (!row[5].includes(words[0]))
    throw Error("Grammar slot " + card.book + card.jp);
  return words.map((w) => [row[5].replace(words[0], w), row[6]]);
}
const book = JSON.parse(read("minna.json")),
  slots = read("variants.txt")
    .trim()
    .split(/\r?\n/)
    .map((x) => x.split(","));
export function upgrade({ db, all, one, run, atomic }) {
  if (one("SELECT 1 FROM flags WHERE name='voyage1'")) return;
  atomic(() => {
    db.exec(`ALTER TABLE lessons ADD COLUMN draw INTEGER DEFAULT 10;
 ALTER TABLE users ADD COLUMN aiAccess INTEGER NOT NULL DEFAULT 1;
 ALTER TABLE users ADD COLUMN dob TEXT;
 ALTER TABLE users ADD COLUMN coach TEXT DEFAULT 'Free talk';
 ALTER TABLE users ADD COLUMN interests TEXT DEFAULT '';
 ALTER TABLE users ADD COLUMN frame TEXT DEFAULT 'Iris';
 ALTER TABLE learning ADD COLUMN weak INTEGER DEFAULT 0;
 UPDATE learning SET weak=1 WHERE stage=0 AND misses>0;
 CREATE TABLE journal(uid INTEGER,day TEXT,skill TEXT,tag TEXT,hits INTEGER DEFAULT 0,tries INTEGER DEFAULT 0,PRIMARY KEY(uid,day,skill,tag));
 CREATE TABLE wallet(uid INTEGER,tag TEXT,amount INTEGER,PRIMARY KEY(uid,tag));
 CREATE TABLE journey(uid INTEGER,route TEXT,step INTEGER,branch INTEGER,stars INTEGER,PRIMARY KEY(uid,route));
 CREATE TABLE practice(uid INTEGER PRIMARY KEY,term TEXT);
 CREATE TABLE asked(uid INTEGER,qid INTEGER,n INTEGER,PRIMARY KEY(uid,qid));
 CREATE INDEX grammar_lesson ON grammar_questions(lesson,cid);`);
    const add = db.prepare(
      "INSERT OR IGNORE INTO grammar_questions(lesson,cid,prompt,choices,answer) VALUES(?,?,?,?,?)",
    );
    for (const { id } of all(
      "SELECT id FROM lessons WHERE kind='grammar' AND supplement=0",
    )) {
      const cards = all("SELECT * FROM content WHERE lesson=? AND active", id);
      if (!cards.length) continue;
      let n = one(
        "SELECT count(*) n FROM grammar_questions WHERE lesson=?",
        id,
      ).n;
      // A custom staff pool is authoritative.
      if (
        n &&
        (!cards[0].book ||
          n !== cards.length ||
          all("SELECT prompt FROM grammar_questions WHERE lesson=?", id).some(
            (q) =>
              !book[cards[0].book - 1].grammar.some((g) => g[5] === q.prompt),
          ))
      )
        continue;
      const rows = cards.map((c) => variations(c));
      for (const type of ["gap", "repair", "rule"])
        for (let i = 0; i < 13; i++)
          for (const [j, c] of cards.entries()) {
            const v = rows[j][i];
            if (!v || n >= 50) continue;
            let [p, options] = v;
            options = [...options];
            if (type === "repair") {
              p =
                "Replace the brackets · " +
                p.replace("（　）", "【" + options[1] + "】");
            } else if (type === "rule") {
              p = "Which rule? · " + p.replace("（　）", options[0]);
              options = [
                c.en,
                ...cards
                  .filter((a) => a.id !== c.id)
                  .map((a) => a.en)
                  .slice(0, 2),
              ];
            }
            const answer = n % options.length;
            options.splice(answer, 0, options.shift());
            n += Number(
              add.run(id, c.id, p, JSON.stringify(options), answer + 1).changes,
            );
          }
    }
    run("INSERT INTO flags VALUES('voyage1')");
  });
}
