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

1. In Studio → AI settings choose OpenAI, Groq, Google Gemini or Anthropic Claude before entering the API key. Studio automatically queries that provider's model list when a key is entered or already saved. Refresh models repeats the lookup. Saving activates the selected provider for all learners.
2. Select text and multilingual transcription models. Studio filters provider IDs by name. Access to a model does not guarantee support for JSON or audio uploads. OpenAI uses Responses with JSON object output and Groq uses Chat Completions with JSON object output. Both use audio transcriptions for WAV. Gemini uses generateContent for text and short WAV transcription. For Claude, first save a Gemini, OpenAI or Groq connection, then select it as the transcription provider in Claude settings. That service receives audio and Claude receives the transcript. Test the saved text model and then try a voice turn. These calls may incur charges.
3. Each provider's saved key is encrypted separately using APP_SECRET. Keep that secret stable and back it up separately. OPENAI_API_KEY, GEMINI_API_KEY, ANTHROPIC_API_KEY and GROQ_API_KEY are optional server fallbacks. Leaving the key blank preserves the saved value. Removing the stored key restores that provider's environment fallback.
4. API credentials stay on the server. No preset scripts are served. If the key is missing, invalid, over quota or the response is malformed, the host sees an error and can retry. Non-AI lessons, quizzes, chat and matches remain available.

## Try three characters

Use three separate devices or browser profiles. Create three student accounts, then have the host send requests by username in Friends. The other two accept under Requests and the host opens Play and creates a story room, selects both friends and sends the invitations. Each friend taps the invitation. The host chooses Generate story.

Yuki invents a surprise scene after the group joins. The model gets a random seed, each participant's level, pooled practice terms and up to 16 recent story titles per participant. The server rejects repeated titles after normalizing case and punctuation. Similar plots can still occur. A failed generation can be retried from the waiting room.

The backend requests one unique role per participant and three turns per actor. Only the active reader receives the unrevealed Japanese line and kana. Listen first uses device speech synthesis. Tap Read aloud, speak Japanese, then Stop & check. A clip automatically submits after 16 seconds. The backend sends WAV audio to the configured transcription model without the expected text. It compares the result against Japanese, kana and token-level variants. Successful turns release the sentence, readings and per-word Tamil and English explanations to all participants. Other players never receive microphone audio.

The check is a reading match. It cannot certify pronunciation, accent or pitch. An otherwise correct reading may require a retry. Room audio is processed transiently by the server and sent to the AI provider. Benkyo Nihango stores the generated script in the database. Yuki uses the same short-turn approach for private practice, with device speech playback. Install a Japanese voice and grant microphone access on the device. Browser microphone and secure storage need localhost or HTTPS.

## Students and Yuki

Register with email, password and matching confirmation. Choose a photo or one of twelve avatars, a username, a display name, a current level, a goal and a support language. Email addresses are unverified. No OTP is sent. New students share the chosen @handle shown in Friends. Existing username-only accounts keep their previous credentials. Studio still accepts its original admin username.

Open Yuki in the center of the dock and allow the microphone. Speak in any language supported by the speech model, including mixed languages. Yuki uses your topic to teach a short Japanese phrase with English or Tamil support. Yuki greets you and asks what you want to study. The device speaks the answer in your detected language and then reads the Japanese example. Missing system voices fall back to text. Mini kana appear above kanji. Pause briefly to send your turn, or interrupt Yuki by speaking again. Tap the smoke or center icon to pause and discard the current recording. Each submitted clip lasts up to 20 seconds. The microphone stops on leaving Yuki or hiding the app.

AI calls can incur charges. The model receives a short audio clip or transcript, up to four previous exchanges, the selected card, unlocked next lessons and samples of learning progress. BenGo keeps those four text exchanges in per-account device storage for seven days after the last conversation. Open Yuki’s mode settings to clear them. Matching Gemini text and voice models handle live audio in one request. With both set to gemini-3.5-flash, live Yuki tries gemini-3.5-flash-lite first and can fall back to the selected model on a provider error. Story rooms retain Japanese-only transcription. The backend limits Yuki provider requests to 12 seconds per turn. Without AI the mic preview runs locally.

## Course and practice

The first startup migrates existing SQLite installations. Back up the database first. Path has independent bottom-up Vocabulary, Grammar and Kanji tracks per JLPT level. The migration assigns lesson IDs and builds kanji reading lessons from unambiguous Japanese spellings in the existing vocabulary. Selecting endpoints in either order gives one continuous route from the easier to the harder level, for example N5 → N4. The last test of each level opens the first lesson of the next in that subject. Tap Path or a subject again to scroll to the highlighted Learn or Test node. The first lesson in each subject opens immediately. Choose Learn or go straight to Test. Complete all questions to open the next pair of nodes. There is no pass threshold. The first submission pays 10 XP plus 1 per correct answer in one transaction. Card study, individual answers, recall, retries and retakes award no XP. Previously earned XP stays intact. Existing unclaimed rewards can still be claimed. Misses return for review the next local day. Intervals go up to 30 days. The default time zone is Asia/Kolkata.

### Minna no Nihongo study route

The first launch applies the minna1 migration once. Back up the SQLite database before updating. A new set of tests starts at lesson 1 for N5 or lesson 26 for N4. Previously recorded learning, rewards and quiz history keep their IDs. The original N5 and N4 vocabulary remains in the extra word bank with independent unlocking. Older generated reading and starter grammar tracks are archived. Existing staff question banks remain separate. N3 through N1 keep their previous sequence.

| Course | Lessons | Vocabulary | Reading cards | Grammar patterns and exercises |
|---|---|---:|---:|---:|
| N5 | 1–25 | 1080 | 702 | 81 |
| N4 | 26–50 | 1186 | 877 | 83 |

These are lesson entries and include repeated terms, counters, names and expressions. Kanji practice uses whole words with their lesson readings. The app uses English in Tamil mode if an exact Tamil match is unavailable. The Japanese cloze exercises adapt the sentence patterns and examples in the supplied English translations. Staff can edit them in Studio. The first scan skips printed pages 46–47. Lesson 7 vocabulary is supplemental and needs checking against the missing pages. The scan has no lesson 4 reference sheet. The other 49 reference sheets open from the study card and are separate from the tested list.

The data and study references are derived from the three privately supplied Minna no Nihongo scans. Keep these materials private unless you have permission to distribute them. The OpenJLPT licensing information below applies to the original library only.

### Grammar question bank

In Studio → Question bank, admins and editors can choose a grammar lesson, load a UTF-8 JSON array from a file or edit it directly. Use an exact published pattern displayed above the editor, a unique prompt, two to four distinct choices and a one-based answer index.

```json
[{"pattern":"は…です","prompt":"私（　）学生です。","choices":["は","を","に"],"answer":1}]
```

Saving replaces the selected lesson’s pool after validation. Use up to 500 questions per lesson within the request limit. An empty array removes the pool and switches to automatic pattern matching. Export a copy before replacing a pool. A new test or retake samples up to 10 without replacement. Unfinished tests resume the same questions. Vocabulary and kanji tests cover every card in their lesson.

### Startup and contact

The learner checks /health during the splash. A failed probe opens the retry and contact page. Set --dart-define=BENGO_SUPPORT=help@example.org or a public HTTPS contact URL when building Flutter. The default opens the owner's GitHub profile. A web client needs its initial application files served even when the API is unavailable.

### Original vocabulary library

| Level | OpenJLPT IDs | Benkyo Nihango vocabulary | With Tamil |
|---|---:|---:|---:|
| N5 | 674 | 675 | 175 |
| N4 | 630 | 630 | 141 |
| N3 | 1658 | 1661 | 410 |
| N2 | 1776 | 1776 | 232 |
| N1 | 3070 | 3075 | 489 |
| Total | 7808 | 7817 | 1447 |

The five downloaded [OpenJLPT vocabulary files](https://github.com/evanclan/OpenJLPT/tree/main/data/json/vocab) were compared to active database references by level. All 7808 IDs were present once. Different senses can share spellings. Of the original 160, 46 changed levels. See vocabulary-audit.csv for the 200 core entries, including nine editorial supplements. These are study estimates. The [JLPT FAQ](https://www.jlpt.jp/sp/e/faq/) explains why a definitive syllabus is unavailable. All core words and 26 starter patterns have Tamil. 6370 extra entries use English fallback. Some imported Tamil glosses need human review. See backend/data/CREDITS.txt for attribution and CC BY-SA 4.0 terms.

Each completion automatically earns XP once. Lantern Pairs gives 5 for matching all five pairs, Sushi Dash gives 10 and friend duels and Story Theatre give each participant 15. Games do not extend the daily study streak. Room and chat synchronization uses polling. Studio editors can manage curriculum. Administrators also manage profiles, roles and API settings.

## Game content

Studio → Arcade & scenes groups the question libraries. Choose a game and filter by level. Set the number of rounds for that game, add or edit individual rows, or use Import JSON for up to 200 rows. Hide removes a question from future draws. Active decks keep their original snapshot. The count is an upper limit when fewer distinct questions exist. Course-backed games fill remaining slots from vocabulary and grammar. The six-round default resets each play. Database draws prioritize less-seen prompts. The easiest participant sets the shared Arcade level ceiling. Dragon Raid draws per player. Battle Royale respects the host’s selected levels.

For Scenes, select the level and choose Draft with AI as an administrator. Enter a topic, review the JSON and publish to add tasks. Existing topics can receive more tasks. Lost luggage keeps its branching structure. AI calls use Studio’s configured text model. Published tasks work without an API connection. For Sentence Builder use distinct slash-separated pieces. For Kanji Castle supply component kana and the answer reading.

## Study streaks

Finish the Daily Mix by midnight in your profile time zone to keep your streak. Up to twelve questions come from unlocked vocabulary, grammar and kanji. First completion earns 15 XP and 5 Koban. Existing streak days stay recorded. Lesson tests unlock progress independently. Retry missed questions immediately or choose Memory Rescue for up to five weak items. Rate a study card Again, Hard or Easy to schedule it today, tomorrow or in three days.

## Passport and play

Today opens Daily missions and My passport. Collect any three mission rewards each day. The passport tracks stamps, skills and memory cards. Koban buys cosmetic frames. The weekly league starts Monday and scores correct attempts with a 100-point daily cap, grouped by level and account cohorts of up to 20.

Play → Arcade offers eight games solo or with a friend. Studio → Arcade & scenes sets XP beside the question count for each game and for Scenes (0–1000, default 5). Saved changes apply to new rounds. Each game pays 1 Koban on first completion each day and XP on the first perfect run that day. Scene XP is awarded once per topic for a perfect run. A missed answer counts even after a correction, so replay for a clean run. In Dragon Raid, XP requires both a team win and a perfect personal round. Dragon Raid needs 2–8 players and a shared target of 100 points per required hit, rounded up from two thirds of each deck. Friends → Study circles saves personal invitation lists. Battle Royale supports Classic, Teams, Ranked, Sudden death and a single-room elimination tournament. Scenes include eight short simulations and a six-stop branching story. These work without an AI provider. Yuki uses the configured provider and sends the selected coaching mode, interests and previous term with learning context.

Studio → Question bank lets staff set the lesson draw count (default 10). Existing tests keep their questions. The migration seeds 50 variations per built-in grammar lesson and preserves custom pools. Review generated variations and automatic kana readings before a formal assessment. Studio → People controls account status and AI access. New mobile clients require this updated server.

## Word stories and Word Relay

From Friends, tap My story to share a word from your current core vocabulary with all accepted friends, or tap Kizuna and Send a word for a private challenge. A confirmation shows the audience. You may share one public-to-friends word and one private word per friend per day. Anyone in the audience can answer regardless of level. Kizuna uses midnight India Standard Time so both players share a deadline. The spark icon shows how many consecutive days you have both answered. Tap the avatar for a profile or the name for chat. Answer each other’s story or direct word once per day. Any first answer counts. Missing a day resets the pair’s Kizuna.

Opening a challenge records the first server timestamp. Results shows the last seven calendar days of posts with current friends’ names, views, accuracy and elapsed times to the first submitted answer, including time away and network delay. Subsequent views do not restart the clock. Expired challenges cannot be played. Results visibility is limited to the author, and each viewer can see their own outcome. The database retains interactions until removed by the operator.

## Battle Royale

Open Play and choose Create a battle room. Invite one to seven accepted friends. They can join from Requests or Play → Rooms. The host can remove pending invitations while at least two seats remain. If the last guest declines, the room closes. The host selects any nonempty combination of unlocked levels in the lobby and starts once all remaining guests have joined. All guests see the selection. Locked levels show which players are still below each threshold. The server checks the lowest current profile level, including the host, at start. Profile levels are self-selected. In account creation or My profile, choose One level to study a single tier or Level range for a path with a current level and a later goal. A goal does not raise the battle cap until you advance.

Tap an avatar in Friends or a lobby, or any scoreboard tile, to open the player card. Friends and joined room members see the study path, XP, number of learned cards, wins and battle win streak. Invitations show basic identity and current level only. The round timer continues while the sheet is open. The grid uses available width and text scaling. On wide displays the live player board sits beside the question, and on phones it follows the answers. Scroll for longer bilingual answers or large groups. The countdown stays visible.

Each match starts with four hearts per player and a four-second countdown. The server draws 12–30 rounds from selected levels, starting with vocabulary, kanji and grammar, then mixing in Arcade and scene questions where available. Kanji questions use unambiguous readings from published vocabulary. The first four rounds give 13 seconds each, then 11, then 9. Grammar allows five extra seconds. The server receives one locked answer per living player. When everyone locks early, the remaining wait drops to at most 600 ms. A 4.2-second reveal shows the correct reading, meaning and result.

A wrong answer or timeout costs one heart, increasing to two for rounds 10–12. Wrong attempts enter the next-day review queue. Every second consecutive correct answer earns a shield that blocks one damage automatically. Every third earns a knife. Select a rival before answering to use it on a correct answer. Each player can hold one of each. Hits resolve together, including newly earned shields. The last surviving player wins. At the limit or after simultaneous elimination the last contenders are compared by hearts, points and correct answers. Exact ties share victory. A player must have answered correctly to win.

Correct answers score 100 points plus up to 50 for speed and 50 for combos. At settlement each participant who submitted at least one answer can claim 5 XP plus 1 per attempted question, 2 per correct answer, 1 per correct answer submitted in the first half of its timer and 1 per three hits in the best combo. Timeouts earn nothing. Unclaimed rewards are also available in Play. A win adds 20 XP plus 2 per preceding consecutive win, capped at 10 extra XP. Battle win streaks are independent of daily study streaks. The timer runs on the server even when all clients disconnect. Open Play → Rooms to return. Eliminated players may spectate. Completed battle rooms include a card review with links to Yuki. The game itself uses the local catalogue and needs no AI key.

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


## Notifications

Open the bell for requests, invitations and recent activity. BenGo enables all four categories for learners. The API disallows preference changes and retains up to 30 days of alerts.

The server checks signed-in students once a minute in their saved time zone. A short practice idea arrives during the 6 PM hour and a reminder during the 9 PM hour if yesterday’s streak is at risk. The daily mix stops streak reminders. Sunday evening can bring a weekly summary instead of the practice prompt.

For background Web Push, use HTTPS or localhost, choose Allow browser notifications and allow the site in the browser. On iPhone, use the Home Screen web app. Enabling push is per browser session. Sign-out or session expiry disconnects delivery. Desktop and mobile browser support depends on the browser and OS. Native Flutter builds get the in-app inbox and banners while open.

Run npm ci in backend before restarting. Web Push keys are generated on first startup and the private key is encrypted with APP_SECRET in SQLite. Keep both the database and APP_SECRET. Set PUSH_CONTACT to the operator’s HTTPS page or mailto address. The server needs outbound HTTPS to the push service. Serve alerts.js and alerts-worker.js alongside the Flutter web app. No Firebase account is required for Web Push.

## Lesson stamps and certifications

A lesson stamp unlocks when the same level and lesson number have completed vocabulary, grammar and kanji checkpoint tests. Retakes are optional. Existing completions count. Profile → Lesson stamps groups them by city. Friends and joined room participants can see earned stamps. Certificates remain private to their learner.

Studio administrators can open Certifications, choose tests across levels, enter a title, select username or display name, upload a one-page PDF and preview before publishing. Use one horizontal, selectable `<NAME>` text box on a solid background. Leave space around the tag. Use the downloadable sample in Studio for a starting point. Certificates support PDFs up to 5 MB. Templates are flattened, so form fields, embedded actions, links and signatures do not carry over. The generated name uses BenGo fonts. Learners can open Profile → Certificates to claim, save or share. Issued names are frozen at claim. Archive a set to close new claims while preserving earlier issues. A certificate link grants access for ten minutes to anyone with the link. Share the downloaded file for a permanent copy.

Use npm ci with optional platform dependencies in backend. Keep app/fonts alongside app/build/web on the host. Restart the backend after updating and back up the SQLite database first. The database contains the certificate templates.

## Memberships and UPI checkout

**Full free access for everyone** in Studio / Payments is off by default. Enable it to hide checkout and unlock all pack features. Existing paid time freezes until you switch it off. An active member with five days left will still have five days left after the free period. Expired memberships stay expired. Studio keeps the original order dates and the audit trail. Account restrictions and AI configuration still apply. Review outstanding transfers before switching because a previously saved UPI QR can still be used outside the app. The separate payment pause setting is preserved.

Open Studio → Payments as an administrator. Edit Starter (free), Explorer (₹149/month) and Fluent (₹299/month), or add packs. Prices in Studio are rupees. The server uses integer paise. Changing feature switches affects current members too. Disabling sale keeps existing paid terms. Core study stays available. The initial 1, 3, 6 and 12 month discounts are 0%, 10%, 15% and 25%. A single promo or first-payment referral applies after the term discount. Referrals give the buyer 10% off and the inviter 100 XP after verification. These two referral constants are in backend/billing.js. Renewals extend the current term. Switch packs after expiry. There is no automatic debit.

### Activation and review

1. Starter includes core study and daily quizzes. Arcade (including Sushi Dash, Lantern Pairs and duels), Yuki, Scenes, Story Theatre and Battle Royale are restricted by default, even when collection is off. Buyers can review prices and payment methods before activation. In Studio → Payments → Setup, enter the merchant name, UPI ID and four-digit MCC approved by your acquiring bank. Confirm support for generic UPI intents, QR and order reference reconciliation. Enable collection only after checking the receiving account, confirm your Studio password and save. Turn off the Studio pause when ready. Studio settings persist in SQLite and take precedence over UPI_VPA, UPI_MERCHANT, UPI_MCC and BILLING_ENABLED after the first save. PAYMENTS_PAUSED=true always blocks new collection. Expired memberships immediately fall back to Starter on the server. Studio's pause switch or PAYMENTS_PAUSED=true stops new checkouts. Neither can revoke QR codes already shared.
2. Test the complete flow with your bank before launch. Direct payments are for the web and independently distributed Android builds. For Play builds pass --dart-define=BENGO_DIRECT_APK=false. iOS native checkout is disabled. Review store billing requirements before distribution.
3. After signup or under Profile → Membership, buyers can continue free or choose a pack, review the total, pay in a UPI app or scan the code, then submit the 12-digit bank reference within 30 minutes. Never collect PINs or OTPs. A pending review reserves the promo until a decision.
4. A separate admin must verify a settled credit in the merchant bank or PSP records. Match the intended payee, order reference, exact amount, timestamp and full bank reference. Enter the amount and bank reference independently. Never rely on screenshots, a client success response or the reference alone. If attribution is unclear, withhold approval and reconcile with the bank. Handle expired, duplicate, disputed or late transfers and refunds directly with the bank. Do not ask a buyer to pay twice. This checkout has no automatic settlement verification, refunds or dispute processing.

### Operational safeguards

- Confidentiality requires HTTPS, restricted admin and backup access, disk encryption and redacted request logs. Keep APP_SECRET private, stable and backed up separately. Bank references use a keyed digest and last four digits. Replacing the key without a migration breaks matching and replay detection.
- Integrity depends on independent review. The server checks amount, eligibility and duplicate references and records approvals with membership activation in one transaction. Review Studio activity regularly and export logs to restricted storage. Database administrators can modify local records.
- For availability, monitor disk space, service health and pending reviews. Use SQLite online backup on the persistent database, encrypt off-host copies and test restoration. Pause payments and reconcile against the bank ledger before reopening after recovery. Have the payment flow and infrastructure independently reviewed before collecting real payments.

## Razorpay sandbox

Use Studio → Payments → Razorpay Test on localhost or a trusted HTTPS installation. Create a dedicated free learner on the same backend. Enter their username, a rotated test key pair and a separate random webhook secret (at least 16 characters), then confirm your Studio password. The server checks Orders API access before encrypting the credentials using APP_SECRET. Keep credentials out of the repository and Flutter. Production keys are rejected. The manual UPI pause is independent of the test account.

In the learner app, open Profile → Membership, review a paid pack and choose Create test order. Open Razorpay test and use the provider's test payment flow. Return to Membership and select Check test payment. The app also checks on resume and every 15 seconds while the membership screen is active. Only a captured INR payment matching the server's order and amount grants simulated access. An unpaid order expires after 30 minutes. Disconnect in Studio to remove credentials and reset the tester's simulated access. Use a dedicated account because progress and feature usage are real even during tests.

For background confirmation deploy this version on the test host first. Route /checkout/, /rzp-checkout.js and /api/ to the backend. In Razorpay Test Mode configure the public HTTPS endpoint /api/webhooks/razorpay with the same separate webhook secret and payment.captured, order.paid and payment.failed. Preserve the raw JSON body and Razorpay headers. See https://razorpay.com/docs/webhooks/validate-test/ and https://razorpay.com/docs/payments/payment-gateway/web-integration/standard/integration-steps/ . Local API verification works without inbound webhooks. Refund processing and live Razorpay payments are outside this sandbox.
