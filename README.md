# BenGo • Benkyo Nihango

## Open the local build

- [Student app](http://127.0.0.1:8080/learn/) — create your own account. The example screenshots use temporary data.
- [Studio](http://127.0.0.1:8080/) — open backend/.env privately and sign in with ADMIN_USER and ADMIN_PASSWORD. The initial username defaults to admin. The setup script generates a unique local password.
- [Health check](http://127.0.0.1:8080/health)

Run commands in PowerShell from the project root. The working copy already has its local configuration, dependencies and web build. If the server is stopped, run the following.

    Set-Location backend
    npm.cmd start

On a new machine, install Node 22.14+ (22.x) and use these commands. The deployment archive already includes the Flutter web build.

    Set-Location backend
    npm.cmd ci
    node setup.js
    npm.cmd start

The setup script only creates a missing .env. Never send this file, app secrets or the live SQLite database to students. The admin password is applied on first database creation. Editing the environment later does not reset existing users. Use HTTPS for any remote hosting.

## Connect AI in Studio

1. Open AI settings as an administrator. Enter your OpenAI API key. Save, then test the saved text model. This test makes a billable request. It does not test microphone access.
2. Defaults are gpt-5.4-mini for JSON generation and gpt-transcribe for Japanese transcription. Choose other supported models in Studio if needed. The text model must support the Responses API with JSON object output. The audio model must accept WAV uploads on the transcriptions endpoint. See [model options](https://developers.openai.com/api/docs/models/gpt-5.4-mini) and [transcription guidance](https://developers.openai.com/api/docs/guides/speech-to-text).
3. The key is encrypted in SQLite using APP_SECRET. Keep that secret stable and back it up separately. OPENAI_API_KEY is an optional server environment fallback. Leave the Studio key field blank to preserve the saved value. Removing it restores any environment fallback.
4. API credentials stay on the server. No preset scripts are served. If the key is missing, invalid, over quota or the response is malformed, the host sees an error and can retry. Non-AI lessons, quizzes, chat and matches remain available.

## Try three characters

Use three separate devices or browser profiles. Create three student accounts, then have the host send requests by username in Friends. The other two accept under Requests and the host opens Play and creates a story room, selects both friends and sends the invitations. Each friend taps the invitation. The host chooses Generate story.

Yuki invents a surprise scene after the group joins. The model gets a random seed, each participant's level, pooled practice terms and up to 16 recent story titles per participant. The server rejects repeated titles after normalizing case and punctuation. Similar plots can still occur. A failed generation can be retried from the waiting room.

The backend requests one unique role per participant and three turns per actor. Only the active reader receives the unrevealed Japanese line and kana. Listen first uses device speech synthesis. Tap Read aloud, speak Japanese, then Stop & check. A clip automatically submits after 16 seconds. The backend sends WAV audio to the configured transcription model without the expected text. It compares the result against Japanese, kana and token-level variants. Successful turns release the sentence, readings and per-word Tamil and English explanations to all participants. Other players never receive microphone audio.

The check is a reading match. It cannot certify pronunciation, accent or pitch. An otherwise correct reading may require a retry. Room audio is processed transiently by the server and sent to the AI provider. Benkyo Nihango stores the generated script in the database. Yuki uses the same short-turn approach for private practice, with device speech playback. Install a Japanese voice and grant microphone access on the device. Browser microphone and secure storage need localhost or HTTPS.

## Students and Yuki

Register with email, password and matching confirmation. Pick one of six avatars, a display name, a current level, a goal and a support language. Email addresses are unverified. No OTP is sent. New students share the generated @handle shown in Friends. Existing username-only accounts keep their previous credentials. Studio still accepts its original admin username.

Tap the fox on Today or the middle Yuki button for full-screen practice. Yuki starts a turn automatically when AI is connected. This can incur charges. The model receives the last four exchanges, the selected card if any, and small samples of current-level learned items, mistakes and new vocabulary and grammar. The assistant speaks using the device's Japanese voice. Tap Listen to replay. Without a key, Yuki offers card practice with device audio. Live conversations and generated rooms require AI. Review privacy, voice permissions and spending limits before opening registration.

## Course and practice

The initial import uses backend/data. Existing installations migrate automatically. Back up the database first. Edit published lessons in Studio. The Path tab includes core sets and More vocabulary for the additional bank. Each vocabulary or grammar set opens a separate test after its last new card. Incomplete tests and unclaimed rewards resume from Today. A new card earns 2 XP. Completing a set test unlocks a single claim of 10 XP plus 1 per correct answer. No minimum grade is required. Misses can be retried and are queued for the next local day. Intervals go up to 30 days. Profile defaults to Asia/Kolkata.

| Level | OpenJLPT IDs | Benkyo Nihango vocabulary | With Tamil |
|---|---:|---:|---:|
| N5 | 674 | 675 | 175 |
| N4 | 630 | 630 | 141 |
| N3 | 1658 | 1661 | 410 |
| N2 | 1776 | 1776 | 232 |
| N1 | 3070 | 3075 | 489 |
| Total | 7808 | 7817 | 1447 |

The five downloaded [OpenJLPT vocabulary files](https://github.com/evanclan/OpenJLPT/tree/main/data/json/vocab) were compared to active database references by level. All 7808 IDs were present once. Different senses can share spellings. Of the original 160, 46 changed levels. See vocabulary-audit.csv for the 200 core entries, including nine editorial supplements. These are study estimates. The [JLPT FAQ](https://www.jlpt.jp/sp/e/faq/) explains why a definitive syllabus is unavailable. All core words and 26 starter patterns have Tamil. 6370 extra entries use English fallback. Some imported Tamil glosses need human review. See backend/data/CREDITS.txt for attribution and CC BY-SA 4.0 terms.

Sushi Dash, Lantern Pairs and friend duels support additional practice. Room and chat synchronization uses polling. Studio editors can manage curriculum. Administrators also manage profiles, roles and API settings.

## Study streaks

Finish a full vocabulary or grammar set test by midnight in your profile time zone. The study streak is counted on submission of the last answer regardless of score. Claiming XP, individual cards, daily practice, games and short retries do not count. Today shows a countdown while unprotected and offers a full retest of the last completed set without repeat XP. The new test-day ledger starts on upgrade. Historic general activity cannot reliably identify the completion date of a set, so prior general activity days do not count. XP, progress and unique set rewards are unchanged.

## Word stories and Word Relay

From Friends, tap My story to share a word from your current core vocabulary with all accepted friends, or tap Sparks and Send a word for a private challenge. A confirmation shows the audience. You may share one public-to-friends word and one private word per friend per day. Anyone in the audience can answer regardless of level. Sparks uses midnight India Standard Time so both players share a deadline. The spark icon shows how many consecutive days you have both answered. Tap the avatar for a profile or the name for chat. Answer each other’s story or direct word once per day. Any first answer counts. Missing a day resets the pair’s Sparks.

Opening a challenge records the first server timestamp. Results shows the last seven calendar days of posts with current friends’ names, views, accuracy and elapsed times to the first submitted answer, including time away and network delay. Subsequent views do not restart the clock. Expired challenges cannot be played. Results visibility is limited to the author, and each viewer can see their own outcome. The database retains interactions until removed by the operator.

## Battle Royale

Open Play and choose Create a battle room. Invite one to seven accepted friends. They can join from Requests or Play → Rooms. The host can remove pending invitations while at least two seats remain. If the last guest declines, the room closes. The host selects any nonempty combination of unlocked levels in the lobby and starts once all remaining guests have joined. All guests see the selection. Locked levels show which players are still below each threshold. The server checks the lowest current profile level, including the host, at start. Profile levels are self-selected. In account creation or My profile, choose One level to study a single tier or Level range for a path with a current level and a later goal. A goal does not raise the battle cap until you advance.

Tap an avatar in Friends or a lobby, or any scoreboard tile, to open the player card. Friends and joined room members see the study path, XP, number of learned cards, wins and battle win streak. Invitations show basic identity and current level only. The round timer continues while the sheet is open. The grid uses available width and text scaling. On wide displays the live player board sits beside the question, and on phones it follows the answers. Scroll for longer bilingual answers or large groups. The countdown stays visible.

Each match starts with four hearts per player and a four-second countdown. The server selects up to 12 shuffled curriculum cards, rotating vocabulary, kanji readings and grammar. Kanji questions use unambiguous readings from published vocabulary. The first four rounds give 13 seconds each, then 11, then 9. Grammar allows five extra seconds. The server receives one locked answer per living player. When everyone locks early, the remaining wait drops to at most 600 ms. A 4.2-second reveal shows the correct reading, meaning and result.

A wrong answer or timeout costs one heart, increasing to two for rounds 10–12. Wrong attempts enter the next-day review queue. Every second consecutive correct answer earns a shield that blocks one damage automatically. Every third earns a knife. Select a rival before answering to use it on a correct answer. Each player can hold one of each. Hits resolve together, including newly earned shields. The last surviving player wins. At the limit or after simultaneous elimination the last contenders are compared by hearts, points and correct answers. Exact ties share victory. A player must have answered correctly to win.

Correct answers score 100 points plus up to 50 for speed and 50 for combos. Each earns 2 XP at settlement. A win adds 20 XP plus 2 per preceding consecutive win, capped at 10 extra XP. Battle win streaks are independent of daily study streaks. The timer runs on the server even when all clients disconnect. Open Friends to return. Eliminated players may spectate. Completed battle rooms include a card review with links to Yuki. The game itself uses the local catalogue and needs no AI key.

## Host the backend

The zip includes the API, Studio, Dockerfile, seed data and ready-to-serve web client. Extract it before deploying. Run a single Node service with a persistent writable disk and HTTPS reverse proxy. SQLite uses WAL, so take consistent snapshots with SQLite backup tools. Do not deploy the database on ephemeral serverless storage or across multiple replicas.

- Node hosting with backend as working directory — install with npm ci --omit=dev and start with npm start. Set HOST=0.0.0.0 and PORT to the platform port. Set DATA_DIR to the persistent disk path. If uploading only backend, Studio and the API work without the optional web client. WEB_DIR can point to the extracted compiled web directory.
- Docker hosting — build from the root with docker build -t bengo . and mount a writable volume at /var/lib/bengo. Provide APP_SECRET, ADMIN_USER and ADMIN_PASSWORD as secrets to the service. Set a fresh random secret of at least 32 characters and unique password of at least 14. Do not reuse local credentials. Use exactly one instance.
- Serve Studio at /, the student web app at /learn/ and API at /api. Allow a request body of at least 1.2 MB and upstream response time of at least 80 seconds. Set WEB_ORIGIN to the exact HTTPS web origin only if hosting the frontend separately. Restrict Studio access appropriately. Configure provider spending limits, abuse monitoring, chat moderation, age and privacy policies, backups and account recovery before a public student launch.

## Linux capacity

Use Node directly or Docker behind an HTTPS reverse proxy. Gunicorn is a Python application server. Run node --experimental-sqlite load-check.js from backend for a local, temporary database benchmark. It uses 20 clients and 400 requests across social, me and learn. It excludes login cost, AI, speech and WAN latency. The synchronous SQLite driver and password hashing can block the process. SQLite WAL permits one writer. Benchmark on the actual host. For a larger multi-instance deployment, migrate to pooled PostgreSQL, async password hashing and shared rate limiting. Configure proxy IP handling for your trusted proxy before opening public registration.

## Flutter build

Full source is in app. Flutter 3.44.6 and Dart 3.12.2 were used for the web build. The site uses its own origin by default. On mobile, set the server root at build time with BENGO_URL. Omit /api and /learn from that URL.

    Set-Location app
    flutter pub get
    flutter analyze
    flutter test
    flutter build web --base-href /learn/ --no-web-resources-cdn
    flutter run --dart-define=BENGO_URL=https://your-host.example

Android emulator debug defaults to http://10.0.2.2:8080. On a physical device use your hosted HTTPS URL. Install Android SDK, configure signing and use flutter build apk --dart-define=BENGO_URL=https://your-host.example for Android. The generated project still has the development signing configuration. For iOS use a Mac with Xcode, configure the app ID and signing, then build with the same dart define. Native builds and on-device microphone accuracy require device testing.

Backend tests run with npm test inside backend and use temporary databases plus mocked AI responses. No API credits are required by the tests. See backend/ai.js for the actual tutor and room instructions. The original planning notes describe alternatives and are superseded by this guide.

## Profile pictures and vocabulary hints

Signup has three steps for credentials, identity and the study plan. The profile editor lets a learner switch between twelve avatars and a gallery picture. The app crops the center to a 160 × 160 PNG. The server decodes and rewrites the image and stores it in SQLite. Pictures are available to their owner, accepted friends and unblocked participants in a shared, joined room. Choose an avatar and save to remove an uploaded picture.

Use the lightbulb on vocabulary cards to save a personal memory cue. Sharing starts off. Enabling it makes that word's hint visible to accepted friends. The three overlapping portraits and extra count open the hint list. Tap a portrait inside the list to see that player. Changes appear when the sheet or set reopens.

On upgrade, install the updated backend dependencies with npm ci and restart the server. Startup creates the portraits and hints tables automatically. Keep database backups private because they also contain personal notes and images.


## Desktop Studio

The backend serves the prebuilt React staff portal at / and the Flutter learner app at /learn/. Studio requires a window width of at least 960 CSS pixels. Staff permissions are enforced by the API. After editing backend/studio.jsx, run npm ci and npm run build:studio in backend to rebuild public/studio.js. No extra frontend server is needed. The learner app uses the configured build address and keeps the existing account time zone when preferences change.

