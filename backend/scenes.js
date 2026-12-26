import { check } from "./ai.js";
// Each stop accepts a specific conversational intent. Choices stay stable across reconnects.
export const trips = {
  "Lost luggage": [
    "Arrival • Your suitcase is missing. Ask for help.|どうしましたか。|かばんがありません。|バスに乗ります。|水をください。|ありません says something is missing.",
    "Two leads • Pick the first place to investigate.|どこを探しますか。|駅です。|ホテルです。|昨日です。|Both the station and the hotel are good leads.",
    [
      "Platform 3 • Ask for the lost property office.|何をお探しですか。|忘れ物センターはどこですか。|いくらですか。|切符を二枚ください。|忘れ物 means lost property.",
      "Front desk • Ask whether your bag arrived.|お客様、どうしましたか。|かばんは届きましたか。|部屋は何階ですか。|チェックアウトします。|届く means to arrive.",
    ],
    [
      "A station guard found a blue bag. Confirm the colour.|何色ですか。|青です。|二つです。|大きいです。|青 means blue.",
      "A courier left a red bag. Confirm the colour.|何色ですか。|赤です。|二つです。|大きいです。|赤 means red.",
    ],
    "Proof • Tell the clerk there is a book inside.|中に何が入っていますか。|本が入っています。|駅の前です。|明日帰ります。|中に tells us where the item is.",
    "Homeward • The bag is yours. Thank the clerk.|こちらですね。どうぞ。|助かりました。ありがとうございます。|もう一つください。|初めまして。|助かりました expresses relief and gratitude.",
  ],
  Station: [
    "Ask for the last train.|何をお調べしましょうか。|終電は何時ですか。|運賃はいくらですか。|出口はどこですか。|終電 is the last train.",
    "Say you need a return ticket.|片道ですか、往復ですか。|往復でお願いします。|片道です。|明日の朝です。|往復 is a round trip.",
    "Ask for the fare to Osaka.|どちらまでですか。|大阪までいくらですか。|何時ですか。|大阪に住んでいます。|まで marks the destination.",
    "Find your platform.|切符をどうぞ。|何番線ですか。|何人ですか。|何歳ですか。|番線 counts platforms.",
  ],
  Hotel: [
    "Ask to leave your luggage.|チェックアウトですね。|荷物を預けてもいいですか。|荷物はありません。|鍵をなくしました。|預ける means to leave something in someone’s care.",
    "Ask for a quiet room.|どんな部屋がいいですか。|静かな部屋がいいです。|広い部屋がいいです。|一階ですか。|静か means quiet.",
    "Check in as Mori.|いらっしゃいませ。|予約した森です。|森へ行きます。|森が好きです。|予約した describes the person who booked.",
    "Ask when breakfast starts.|こちらが鍵です。|朝食は何時からですか。|朝食はいくらですか。|部屋はどこですか。|から marks the start time.",
  ],
  Market: [
    "Ask whether you can pay by card.|お支払いはどうなさいますか。|カードは使えますか。|現金で払います。|袋をください。|使えますか asks if you can use something.",
    "Ask the price of strawberries.|何をお探しですか。|いちごはいくらですか。|りんごはいくらですか。|いちごはどこですか。|いくら asks the price.",
    "Ask for two apples.|何にしますか。|りんごを二つください。|みかんを二つください。|りんごを一つください。|二つ counts two items.",
    "Decline a bag.|袋は要りますか。|いいえ、要りません。|はい、お願いします。|もう一枚ください。|要りません means you do not need it.",
  ],
  Clinic: [
    "Say you have no appointment.|ご予約はありますか。|予約はしていません。|はい、三時です。|明日来ます。|していません describes what you have not done.",
    "Tell the reception desk this is your first visit.|ここは初めてですか。|はい、初めてです。|先週も来ました。|二回目です。|初めて means for the first time.",
    "Say your head hurts.|どこが痛いですか。|頭が痛いです。|足が痛いです。|お腹が痛いです。|頭 means head.",
    "Say it started yesterday.|いつからですか。|昨日からです。|明日までです。|朝までです。|昨日 means yesterday.",
  ],
  Airport: [
    "Say you have one suitcase.|荷物はいくつですか。|一つです。|二つです。|ありません。|一つ means one item.",
    "Ask about the arrival time.|ご質問はありますか。|何時に着きますか。|何時に出ますか。|いくらですか。|着く means to arrive.",
    "Ask for a window seat.|席のご希望はありますか。|窓側をお願いします。|通路側をお願いします。|荷物はありません。|窓側 means window side.",
    "Ask for the gate.|搭乗券をどうぞ。|搭乗口はどこですか。|何時に着きますか。|何人ですか。|搭乗口 is the boarding gate.",
  ],
  Office: [
    "Suggest a meeting on Monday.|いつ会議をしましょうか。|月曜日はどうですか。|木曜日がいいです。|会議室です。|月曜日 means Monday.",
    "Ask for a slower explanation.|分かりましたか。|もう少しゆっくり話してください。|もっと早く話してください。|よく分かりました。|ゆっくり means slowly.",
    "Ask to borrow a pen.|どうしましたか。|ペンを借りてもいいですか。|ペンを貸しましょうか。|ペンを買いました。|借りる means to borrow.",
    "Promise to return it tomorrow.|いつ返せますか。|明日返します。|昨日返しました。|明日買います。|返す means to return something.",
  ],
  Campus: [
    "Tell your classmate the lecture begins at nine.|授業は何時からですか。|九時からです。|九時までです。|八時からです。|から gives the starting point.",
    "Ask to join a club.|見学ですか。|この部に入ってもいいですか。|部屋はどこですか。|もう帰ります。|部 means a school club here.",
    "Find the library.|どこへ行きたいですか。|図書館です。|駅です。|教室です。|図書館 means library.",
    "Ask for closing time.|ここが図書館です。|何時までですか。|何時からですか。|何階ですか。|まで asks about the end time.",
  ],
  "Noodle bar": [
    "Request another glass of water.|ご注文は以上ですか。|水をもう一杯ください。|お茶をください。|水は要りません。|もう一杯 means one more cup or glass.",
    "Ask for no spring onions.|苦手なものはありますか。|ねぎ抜きでお願いします。|ねぎを多めにしてください。|大盛りでお願いします。|抜き means without.",
    "Ask for less salt.|味はどうしますか。|塩を少なめにしてください。|塩を多めにしてください。|麺を多めにしてください。|少なめ requests a smaller amount.",
    "Ask for the bill.|他に何か。|お会計をお願いします。|水をお願いします。|もう一杯ください。|お会計 is the bill.",
  ],
};
export function scenes({ post, one, run, atomic, log, finish, bank }) {
  post("scene", (u, b) =>
    atomic(() => {
      const key = b.route,
        story = key === "Lost luggage";
      check(typeof key === "string" && key.length <= 60, "Select a topic.");
      const saved = one(
        "SELECT deck FROM scene_runs WHERE uid=? AND topic=?",
        u.id,
        key,
      );
      const prior = saved ? JSON.parse(saved.deck) : null;
      let deck = prior?.deck ?? prior ?? bank.route(u, key);
      let mistakes = prior?.mistakes ?? 0,
        perfectXP = prior?.perfectXP ?? bank.xp("scene"),
        earnedXP = prior?.earnedXP ?? 0;
      let { step, branch, stars } = one(
        "SELECT * FROM journey WHERE uid=? AND route=?",
        u.id,
        key,
      ) ?? { step: 0, branch: 0, stars: 0 };
      const read = () => deck[step][branch] ?? deck[step][0];
      if (!saved && step > deck.length) step = deck.length;
      let result;
      if (b.restart && step === deck.length) {
        step = branch = stars = mistakes = earnedXP = 0;
        perfectXP = bank.xp("scene");
        deck = bank.route(u, key);
      } else if (b.choice !== undefined) {
        check(step === b.step && step < deck.length, "Reopen the scene.", 409);
        const {
          answer: a,
          others: [c],
          choices,
          hint,
        } = read();
        check(choices.includes(b.choice), "Choose a reply.");
        const fork = story && step === 1,
          ok = b.choice === a || (fork && b.choice === c);
        result = { ok, hint };
        log(u, "reading", "scene", ok);
        if (!ok) mistakes++;
        if (ok) {
          if (fork) branch = Number(b.choice === c);
          step++;
          stars++;
          if (step === deck.length)
            earnedXP = finish(
              u,
              "trip:" + key,
              story ? 10 : 3,
              perfectXP,
              mistakes === 0,
            );
        }
      }
      run(
        "INSERT OR REPLACE INTO journey VALUES(?,?,?,?,?)",
        u.id,
        key,
        step,
        branch,
        stars,
      );
      if (!saved || b.restart || result)
        run(
          "INSERT OR REPLACE INTO scene_runs VALUES(?,?,?)",
          u.id,
          key,
          JSON.stringify({ deck, mistakes, perfectXP, earnedXP }),
        );
      const complete = step === deck.length;
      const { cue, prompt: jp, choices } = complete ? { choices: [] } : read();
      return {
        route: key,
        step,
        total: deck.length,
        complete,
        mistakes,
        perfectXP,
        earnedXP,
        result,
        cue,
        jp,
        choices,
      };
    }),
  );
}
