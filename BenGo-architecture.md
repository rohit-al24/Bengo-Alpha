> Historical design proposal. The implemented version uses asynchronous, microphone-checked turns. See [current architecture and launch guide](README.md) and [runtime instructions](backend/ai.js).

# BenGo | Flutter, learning and live practice

**Decision proposal · planning only**  
Build one Android and iOS app with a shared backend. The first release should let a learner recover yesterday's words, speak to an AI tutor, practise with a friend and play a fair quiz. Every activity should help choose tomorrow's practice.

## 1 · What the learner sees

**Onboarding** → English, தமிழ் or both → current level and target → optional placement → available minutes and reminder time → first mission. Distinguish “starting N5” from “completed N5.” A student starting N5 with an N3 goal gets N5 → N4 → N3. A student who finished N5 gets an optional gap check and starts N4. Include a kana foundation path. Keep future content visibly marked until published.

| Tab | Primary action | Other experiences |
|---|---|---|
| Today | Start today's revision | Daily test, streak, reminders, resume interrupted activity |
| Roadmap | Continue a chapter | Vocabulary, kana, kanji, grammar, listening, reading and mock tests |
| Friends | Invite a friend | Chat, voice calls, co-op missions and quiz matches |
| Yuki | Start a speaking mission | Typed help, hints, paced repetition and solo games |
| Progress | See what you remember | Mistake notebook, achievements, language, privacy and downloads |

**A 15-minute session** begins with four minutes of recall, three minutes of new material, five minutes of conversation or play and a three-minute daily test. A five-minute day can consist of three recall prompts and one sentence. Let students extend a session voluntarily. Preserve progress after missed days.

## 2 · Daily revision and memory

Students should retrieve an answer before seeing it, receive immediate feedback and reuse it after a delay. These choices draw on [second-language vocabulary research](https://journals.sagepub.com/doi/full/10.1177/13621688211053525). The exact intervals and thresholds below are pilot settings.

### Worked example

The learner meets **水 · みず · water · தண்ணீர்** alongside a glass of water, a reviewed audio clip and the phrase **水をください**. Let them save a personal image association. Hide secondary-language clues during independent recall. Show explanations in English, Tamil or both after the attempt.

| When | Prompt | Evidence |
|---|---|---|
| First encounter | Hear みず and choose the picture | Listening recognition |
| Later in the lesson | See தண்ணீர் or water and produce みず | Recall without Japanese choices |
| Next day | Order water from Yuki | Spoken use with or without a hint |
| Three days after a successful review | Read 水をください and choose the order | Reading in context |
| A later friend mission | Ask for tea, then water, without a script | Transfer to another situation |
| One week later | Produce the word from a new cue, unaided | Delayed recall check |

Track recognition, listening and production independently for each concept. Use a form-specific record when testing kanji readings or grammar. A correct multiple-choice answer should never clear overdue speaking practice.

### Scheduling policy

1. Build a daily queue on first open using the student's local date. Prioritize overdue skills, recent mistakes and items due today. Mix old and recent chapters. Use the first lesson as a warm-up when the queue is empty.
2. Start a new skill with a delayed check later in the session and a review tomorrow. For independent correct checks on separate days, move through gaps of 1, 3, 7, 14 and 30 days. Each gap is relative to the last eligible success. Advance at most once per skill per local day.
3. On a miss, show one cue, retry after two other prompts, then offer a model. Recheck tomorrow. On a hinted success, retain the current stage and recheck tomorrow. If audio is unclear, offer typing or retry without penalty. Ignore repeat submissions.
4. Treat an AI observation or an incorrect match answer as a reason to add a follow-up check. Require an independently checked task to advance the schedule. A valid alternative can satisfy a communication goal without proving a particular grammar pattern.
5. After three recent misses, change the cue, introduce a contrast and use one example with a familiar word. Never make students repeat an identical card indefinitely.
6. Cap today's first batch by time. If more than two days of reviews are waiting, pause automatic additions of new words and offer a catch-up plan. Preserve the remaining due dates. Give the student an override.
7. Issue one streak credit per local date for a completed review set, lesson or test. Save the practice date and time zone for offline sync. Respect opt-in reminder windows and quiet hours.

**Daily test** · Use five short, reviewed questions for the standard session, two due items, one recent mistake, one new concept and one older transfer question. Substitute an appropriate learned item for empty categories. Rotate vocabulary, grammar, kanji, reading and listening. Preserve first-attempt results and show corrections after submission. Offer a longer optional set. Keep conversational skill and JLPT practice scores separate.

## 3 · Recommended system

```mermaid
flowchart LR
    A[Flutter app] <--> B[(Local SQLite)]
    A -->|Sign-in| C[Supabase Auth]
    A <-->|HTTPS and Socket.IO| D[NestJS backend]
    D <-->|Attempts, messages and scores| E[(PostgreSQL)]
    D <-->|Presence and event delivery| F[(Redis)]
    D --> G[Reminders and sync jobs]
    G --> H[Push notifications]
    D --> I[Private object storage]
    A <-->|WebRTC audio| J[LiveKit rooms]
    D -->|Room permissions and agent invitation| J
    J <--> K[Yuki voice worker]
    K <--> L[OpenAI Realtime API]
    K <-->|Lesson brief and observations| D
    D <-->|Optional typed coaching| M[OpenAI Responses API]
```

**Flutter** · Riverpod for state, go_router for navigation, Drift/SQLite for cached lessons and pending attempts. Organize by feature. Views call repositories so the same review screen works offline. Keep Japanese audio, kana, Tamil text and English translations separate. Test font fallback, text scaling, screen readers, reduced motion and tap-to-reveal hints.

**NestJS** · Start with one TypeScript backend divided into identity, curriculum, reviews, assessment, friendships, chat, matches, tutor, rewards and notifications. Keep permissions, answer keys and score calculations here. Use PostgreSQL as the durable source of truth. Use Redis for short-lived presence and cross-instance events when scaling. A background worker sends reminders and retries committed events.

**Voice** · Use the [LiveKit Flutter SDK](https://docs.livekit.io/transport/sdk-platforms/flutter/) for calls. A separate LiveKit Agents worker connects to [OpenAI Realtime](https://docs.livekit.io/agents/models/realtime/openai/) for spoken tutoring. Use [explicit agent dispatch](https://docs.livekit.io/agents/server/agent-dispatch/) only in authorized coaching rooms. This keeps one audio interface for learners. Ordinary calls and quizzes incur no AI inference. Hosting and media transport still have costs.

**Content** · Staff upload source material, audio and en/ta translations into a restricted editing interface. A Japanese reviewer checks usage, acceptable variants and distractors. Tamil and English reviewers approve explanations. Publish versioned packs. Existing attempts reference the version used. Provide report, correction and rollback controls.

## 4 · Database design

| Tables | Main fields and invariants |
|---|---|
| profiles, study_goals | Auth user ID, display name, language, time zone, current stage, target, minutes, reminder preference |
| levels, chapters, lessons, concepts, lesson_concepts | Ordered prerequisites, kind, Japanese form, kana, audio reference and version |
| translations, examples, questions, answer_keys | Locale, explanation, examples, alternatives and approval status. Keep answer keys server-only for live tests |
| learning_attempts | Unique client event ID per learner, concept, skill, source, first outcome, assistance, occurred and received times |
| review_state | Unique learner + concept + skill, stage, next due time, lapses, last eligible success, version. Index learner + due time |
| daily_plans, test_runs, test_items | Local date, assigned content versions, first answers and completion |
| friendships, blocks, reports | Unique canonical user pair for friendships, request status, directional blocks and restricted reports |
| rooms, room_members, messages | Room type, membership, consent version, sender, message ID, sequence and deletion state |
| matches, match_players, match_rounds, match_answers | Status, participants, question snapshot, server deadline. One accepted answer per player per round |
| tutor_sessions, tutor_observations | Mode, prompt version, lesson reference, duration, turn, target, assistance and outcome. Deduplicate by session + participant + turn + target |
| reward_ledger, study_days, outbox | Unique reward source, one credit per learner per date, durable events awaiting delivery |

Validate access on every API request, socket event and room join. Resolve the acting user from authentication. Limit access to one's own study history and rooms with active membership. Keep administrative credentials on the server. Store timestamps in UTC and compute study dates using the learner's configured time zone.

**Offline behavior** · Cache published lessons and personal reviews only. Assign each offline attempt a unique ID. On reconnect, insert unseen attempts and recompute affected schedules in chronological order under a transaction. Return the authoritative schedule and rewards. Offline practice cannot submit competitive results. Expire cached private data on logout.

## 5 · Friend conversations and live matches

**Friendship** · Share a short-lived invitation link or QR code. The other learner accepts. Allow private chat, presence by choice, mute, block and report. No public stranger matching for the pilot. A block cancels outstanding invitations, closes shared sessions and prevents new messages.

**Private conversation** · Both students can type Japanese and exchange voice calls. Offer reviewed phrase cards such as もう一度お願いします (“Please say that again”). Let students privately check their own draft before sending. Do not forward a friend's message or ordinary call to the AI.

**Coached conversation** · Create a separate coaching room after both friends accept a clear explanation of AI processing. Show a permanent AI indicator. Alternate the active speaker with labelled turns for the pilot. Give Yuki only the shared scene and approved targets. Each student receives their own follow-up privately. If either leaves or withdraws consent, stop forwarding audio, remove the agent and return to a private call only by choice.

**Live quiz** · Invitation → both ready → countdown → question open → answers locked → reveal → repeat → results → personal revision. Default to five shared, reviewed questions from mutually studied topics. Use 20 seconds per question or an untimed mode agreed before starting. Give 100 points per correct answer and no speed bonus. Equal scores are a draw. Keep XP separate from match points.

| Example time | Backend action | Players see |
|---|---|---|
| 18:00:00 | Rohit invites Meena to N5 drinks and particles | Accept or decline |
| 18:00:08 | Both ready. Server freezes the question set and starts a three-second countdown | Same topic and settings |
| 18:00:11 | Open round 1 of 5 with a server deadline of 18:00:31 | 水（　）ください。 Choose を, が or で |
| 18:00:15 | Rohit selects が. Acknowledge once and lock | Waiting for Meena |
| 18:00:20 | Meena selects を. Both locked. Reveal answer and explanation | Rohit 0 · Meena 100 |
| At finish | Commit totals and reward events once | Rohit 300 · Meena 400. Meena wins |
| Next day | Add a private recall task for Rohit | Ask for tea using お茶をください |

**Failure behavior** · Reject late, invalid or duplicate answers. Rejoin using a fresh snapshot and the existing deadline. Never send a future answer key to the client. A timeout earns zero match points and supplies no evidence of forgetting. If disconnected for a whole round, offer a 30-second reconnect window before the next round. Void an abandoned friendly match without a streak penalty. Recover server failures from durable state or cancel the affected round for both.

## 6 · API and event boundaries

| Interface | Responsibility |
|---|---|
| GET /v1/today | Local-day plan, due count, next activity and existing credits |
| POST /v1/attempts/batch | Validate, deduplicate and synchronize learning evidence |
| POST /v1/tests and POST /v1/tests/{id}/submit | Create a reviewed test and return graded feedback once |
| POST /v1/friend-invites and POST /v1/friend-invites/{id}/accept | Establish mutual access |
| POST /v1/rooms/{id}/consent and POST /v1/rooms/{id}/token | Check participants, blocks and consent, then issue short-lived room credentials |
| POST /v1/tutor-sessions | Validate goal and budget, assemble a lesson brief and request the tutor |
| POST /internal/tutor-observations | Worker-only, validated against session membership and allowed concepts |
| POST /v1/matches and GET /v1/matches/{id} | Reserve a match or recover its present state |
| Socket.IO client → server | chat.send, match.ready, match.answer, match.resume |
| Socket.IO server → client | chat.ack, chat.message, match.invite, round.open, answer.locked, round.result, match.finished |

Include event ID, room or match ID, sequence and server time. Persist messages before acknowledging. Resume after the last received sequence and fetch missed events. Make score submission and its reward entry atomic. These application-level safeguards address the [default delivery behavior of Socket.IO](https://socket.io/docs/v4/delivery-guarantees/).

## 7 · Where AI adds value

The revision engine selects a due target. The backend loads its reviewed examples, level, language and one practical goal. The voice worker uses the [Yuki tutor instructions](Yuki-tutor-prompt.md) to elicit a response, give one correction and ask a new question. It returns a limited observation. The backend schedules a later check. The student can decline AI and still complete the lesson.

Use [speech-to-speech](https://developers.openai.com/api/docs/guides/voice-agents/) for live coaching and optional text generation for explanations or private draft feedback. Reuse recorded audio for fixed lessons. Never put model calls in the live scoring path. Do not rely on the tutor to remember a student across sessions. The database provides the necessary context.

**Controls** · Issue room credentials only after authorization. Keep provider keys server-side. Track usage per student and stop idle sessions. Start with three-minute AI missions, offer text or scripted practice at the limit, and meter voice, media, text, storage and notification costs separately. Retain no raw call recordings or full tutor transcripts in BenGo by default. Confirm provider processing, retention and age requirements before launch. Set explicit retention and deletion controls for chat, reports and learning records.

## 8 · Delivery and acceptance

| Milestone | Build | Demonstration required |
|---|---|---|
| 1. Learning | Flutter screens, auth, PostgreSQL, reviewed N5 sample, revision and daily tests | A Tamil learner changes to English, goes offline, returns and syncs without duplicate XP |
| 2. Friends | Friend invitations, private chat, two-person calls and quiz | Two real devices join, reconnect and get identical final scores. A blocked user cannot rejoin |
| 3. Yuki | Solo speech, text fallback, prompt tests and private revision suggestions | Yuki accepts a valid alternate answer, handles uncertain audio and asks for recall tomorrow |
| 4. Coached pairs | Explicit consent, role swaps, separate observations and revocation | AI stays out of normal calls. Withdrawal stops processing. Personal feedback remains private |
| 5. Expansion | Complete reviewed N5, then N4 and N3 packs, mock tests and more games | Review content quality and delayed recall before releasing each level |

Pilot one N5 café chapter before committing to a full curriculum. Test two real phones on Wi-Fi and mobile data, including microphone denial, interruptions, Bluetooth changes, app backgrounding, timezone boundaries and dropped connections. Measure unaided recall at 7 and 30 days, hint dependence, return rate, mistaken AI corrections, time to first spoken response, disconnects, score mismatches and cost per completed lesson. Compare results by support language. Keep raw conversation content out of analytics.

