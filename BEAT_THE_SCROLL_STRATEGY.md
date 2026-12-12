# BEAT THE SCROLL — Team Execution Plan

**CITE 2026 | COMSATS Abbottabad | Mobile Application Development**

Team: Hasanat Ahmad, Danial Ahmed, Haseeb Akhtar

Development: 10:00 AM–1:00 PM (180 minutes). Testing and submission: 1:00–1:20 PM. Demonstrations: 1:20–2:40 PM.

> This is a planning document, not prebuilt application code. The official brief requires starting from an empty project, prohibits copied or previously developed projects, and permits AI tools only when members understand their code. Confirm permitted setup and approved Places API during briefing. Do not implement before the official start. Roles assume Danial is comfortable with Firebase and Haseeb with Flutter/API integration; swap if necessary.

## 1. Strategy and stack

Use Flutter, Dart, Provider (or simple ChangeNotifier), Firebase Authentication with email/password, Cloud Firestore, geolocator, and an organizer-approved Places API via HTTP. Use a list rather than a map to save time. Target Android APK first. Use Firebase trusted server-side validation (e.g. callable Cloud Functions if available and permitted) for focus-session rewards. Confirm billing, deployment access, API quota and connectivity immediately; do not assume these services are available. Avoid optional packages and features until all core requirements work.

Three vertical workstreams: each member builds their own screens, logic and integration. Hasanat owns the app shell and merges; Danial owns shared Firebase contracts and security; Haseeb owns location and external API. Everyone tests their own module. No one waits for the entire backend: agree on interfaces and use temporary in-memory fixtures during development only, replacing them before submission.

## 2. Hasanat Ahmad — Team lead, focus and progress

**Owns:** app bootstrap, navigation, dashboard, timer, goal, progress, motivation, integration and APK.

- [ ] Create empty Flutter project and Git repository at official start; add agreed dependencies, initialize Firebase with Danial, commit baseline and share it.
- [ ] Establish Material 3 theme, typography, shared loading/error conventions and navigation: Home, Focus, Places, Favourites. Auth gate uses Danial's auth state.
- [ ] Build dashboard showing today's study minutes, completed sessions, daily goal progress, points and badge; add editable positive daily goal (default 60 minutes).
- [ ] Build focus screen with 25/45/60 minute choices, start, pause, resume, completion and cancel confirmation. Disable repeated taps during requests.
- [ ] Implement explicit timer states: idle, running, paused, completing, completed, cancelled. Use elapsed monotonic time while running rather than decrementing a counter as the source of truth; dispose timers/listeners.
- [ ] Call Danial's start/pause/resume/complete/cancel session methods. Only show earned points after confirmed completion. Do not grant points for cancelled or incomplete sessions.
- [ ] Observe app lifecycle: pause or invalidate a running session on leaving foreground according to agreed policy; on restart reconcile active session with backend, never auto-award. Explain policy in UI.
- [ ] Read completed sessions and user profile from Firebase; calculate today's totals using agreed local-day boundary (Pakistan time for demo), show progress capped at 100%, display lifetime points. Award a simple milestone badge (e.g. first completed session).
- [ ] Integrate Danial's auth and favourites screens and Haseeb's places screens. Resolve navigation and shared dependencies.
- [ ] Run flutter analyze, smoke test, build APK early, rebuild after final fixes. Coordinate screenshots and demo.

**Acceptance:** real authenticated user can set goal, start/pause/resume, complete a valid session, see persisted progress and points, and cannot collect points twice from the same session. Restart and background behavior are predictable.

## 3. Danial Ahmed — Firebase, auth, persistence and security

**Owns:** Firebase configuration, authentication UI, Firestore data layer, trusted session validation, favourites UI, review widget and rules.

- [ ] Configure Firebase project, Android app registration and FlutterFire; enable email/password authentication and Firestore. Share generated client configuration through agreed safe mechanism. Never commit service-account keys or server secrets.
- [ ] Implement login/register screens, email/password validation, loading state, readable Firebase errors, logout and auth-state stream. Ensure profile exists after registration/sign-in without resetting existing points.
- [ ] Implement user profile, daily goal update, session queries and reward interfaces agreed below. Use authenticated UID, server timestamps and atomic writes.
- [ ] Implement trusted session operations if supported: one active session per UID, server-recorded start/pause/resume, validated elapsed running time, transaction on completion, unique session ID and exactly-once points credit. Coordinate lifecycle cancellation with Hasanat. Use server-side timestamps rather than client wall clock for eligibility.
- [ ] Implement favourites repository: save/remove by stable place ID, stream saved places for current UID. Store enough place metadata to render after sign-in without a new Places request (subject to API storage terms).
- [ ] Build My Favourites screen; tapping a saved item opens Haseeb's place details screen.
- [ ] Implement reusable review section for Haseeb: rating 1–5, nonblank trimmed review, reasonable length limit, submit/loading/error, existing review list. Use one review per user per place (upsert) and show own rating/review on return.
- [ ] Deploy Firestore security rules: user-only profile/session/favourite access; authenticated review reads and owner-only review writes; validate fields/ranges; deny client writes to protected points and trusted session state when server functions are used. Never leave database in public test mode.
- [ ] Test registration, logout/login persistence, wrong password, duplicate favourite, invalid review, cross-account access and duplicate completion requests.

**Acceptance:** auth works; user data is isolated; favourites and reviews survive logout/login; rules deployed; session reward validation tested. If trusted backend is unavailable, communicate immediately and implement best available safeguards without claiming full anti-cheat compliance.

## 4. Haseeb Akhtar — Nearby places and location

**Owns:** GPS, Places API, search/filter, distance sorting, nearby list and place details UI.

- [ ] Confirm approved API with organizers; obtain permitted credentials, check quotas and perform a real request early. Agree stable place ID and model with Danial.
- [ ] Configure Android location and internet permissions. Use geolocator to check service enabled, request permission, handle denied/deniedForever, fetch current coordinates with timeout, offer retry/settings action.
- [ ] Build Places service accepting latitude, longitude and category; send actual coordinates and category to approved API; parse JSON defensively. Map library, study centre and café categories to supported API parameters; document any provider limitations.
- [ ] Normalize place ID, name, address, coordinates, category and optional rating/details. Handle missing fields without crashing; never fabricate ratings or addresses.
- [ ] Calculate distance using Geolocator.distanceBetween or Haversine; display meters/kilometers and sort nearest first. Exclude or label places with unknown coordinates rather than inventing distances.
- [ ] Build nearby list with category chips, search by name/address, loading indicator, empty results, retry and refresh. Category changes must trigger appropriate API request; prevent stale requests overwriting newer results.
- [ ] Build place details with name, address, distance, available details, favourite toggle using Danial's repository, and Danial's review widget. Reuse details from favourites navigation.
- [ ] Handle network timeout, non-success HTTP responses, malformed JSON, missing key, quota and GPS errors. Keep API credentials out of source; restrict client keys where supported or use permitted proxy. A key embedded in an APK is not secret.
- [ ] Test real GPS/API on physical Android device; verify categories, sorting, search, details, favourite toggle and review integration.

**Acceptance:** live nearby results retrieved using device coordinates and category; real distances sorted; search/filter work; place details connect to persisted favourites/reviews; failure states do not crash.

## 5. Shared contracts — agree in first 10 minutes

These are proposed interfaces and schemas, not official prescribed implementation. Keep names stable once agreed.

| Contract | Owner | Consumers |
|---|---|---|
| Auth state, signIn, register, signOut | Danial | Hasanat |
| User profile, watchProfile, setDailyGoal | Danial | Hasanat |
| startSession(duration), pauseSession(id), resumeSession(id), completeSession(id), cancelSession(id), watchSessions | Danial | Hasanat |
| Place model and place details route | Haseeb | Danial, Hasanat |
| watchFavourites, saveFavourite(place), removeFavourite(placeId) | Danial | Haseeb |
| ReviewSection(placeId), watchReviews, submitReview | Danial | Haseeb |
| Theme, navigation, Firebase initialization entrypoint | Hasanat | Everyone |

All async writes return a result or throw a handled error. UI shows success only after confirmation. Use stable IDs, authenticated UID from Firebase, server timestamps, typed models and consistent units (seconds for sessions, meters for distance).

### Proposed Firestore schema

| Path | Fields |
|---|---|
| users/{uid} | displayName, dailyGoalMinutes, totalPoints, createdAt |
| users/{uid}/sessions/{sessionId} | durationSeconds, startedAt, completedAt, runningSeconds, status, awardedPoints |
| users/{uid}/private/activeSession | sessionId, state, lastResumedAt, accumulatedSeconds |
| users/{uid}/favourites/{placeId} | name, address, latitude, longitude, category, savedAt (subject to provider terms) |
| places/{placeId}/reviews/{uid} | uid, rating, text, updatedAt |

Use provider-specific stable IDs (encode if unsuitable as document IDs). No private email in public reviews. Points proposal: one point per completed planned study minute. Compute on trusted backend. Daily progress uses completed sessions only. Profile totals and session completion must be updated atomically. Do not store separate mutable daily counters unless necessary.

### Anti-cheat design (mandatory rule, not optional polish)

| Risk | Mitigation | Test |
|---|---|---|
| Repeated XP | Transaction checks session status and credits once | Double-tap completion / replay request |
| Clock manipulation | Server timestamps for eligibility; monotonic UI timer | Change phone clock |
| App switching | Pause/invalidate on lifecycle transition; no background credit; explain policy | Switch apps mid-session |
| Restart | Reconcile server active state; cancel uncertain running interval; no automatic reward | Force stop and reopen |
| Multiple devices | One active session per UID enforced by server transaction | Start same account on two devices |

Client lifecycle reporting cannot prove continuous foreground use to a hostile server client; even server time alone cannot prove attention. Do not claim perfect cheat prevention. If server functions are unavailable, Firestore transactions/rules and conservative cancellation can reduce abuse but may not fully meet the rule; disclose residual limitations to judges. Prioritize a real, tested safeguard over fake XP or an insecure public database.

## 6. Folder ownership

```text
lib/
  main.dart                         # Hasanat
  app/                              # Hasanat: routes, theme, shell
  core/models/place.dart             # Haseeb (shared contract)
  features/auth/                    # Danial
  features/focus/                   # Hasanat: screens, controller
  features/progress/                # Hasanat
  features/places/                  # Haseeb: screens, API, location
  features/favourites/              # Danial
  features/reviews/                 # Danial
  data/firebase/                    # Danial: repositories, models
  firebase_options.dart             # Danial: generated config
firestore.rules                     # Danial
functions/                          # Danial, if supported
pubspec.yaml                        # Hasanat coordinates edits
README.md                           # Hasanat, all contribute notes
```

Keep screens, logic and data separate. Avoid editing another person's files without coordination. Haseeb requests manifest permissions; Danial coordinates Firebase Gradle configuration; Hasanat resolves shared build files.

## 7. Git workflow

Start from empty project during allowed time. Hasanat pushes baseline to main. Each member branches from it: `feat/hasanat-focus`, `feat/danial-firebase`, `feat/haseeb-places`. Use small commits and merge tested increments, not one giant final merge. Hasanat coordinates PRs/merges; others sync main after each integration checkpoint. Never force-push main. Keep secrets and local build artifacts out of Git. Do not commit previously developed app code.

Suggested commands after baseline exists:

```bash
git switch main
git pull --ff-only
git switch -c feat/your-module
# develop and test
git add <owned-files>
git commit -m "feat: implement module milestone"
git push -u origin feat/your-module
```

## 8. Minute-by-minute schedule

| Time | Hasanat | Danial | Haseeb |
|---|---|---|---|
| 09:30–10:00 | Listen, clarify rules and demo | Confirm Firebase/functions permission | Confirm approved API and keys |
| 10:00–10:15 | Empty project, baseline, routes/contracts | Firebase setup, auth enable, contracts | API credential/request test, place contract |
| 10:15–10:45 | Timer UI and controller, dashboard shell | Auth screens, profile, rules skeleton | GPS permissions, API parsing, distance |
| 10:45–11:15 | Pause/resume, lifecycle, goal/progress | Session validation and rewards, auth integration | Nearby list, search and categories |
| 11:15–11:45 | Connect timer and progress to Firebase | Favourites and reviews repositories/UI | Details screen, connect favourites/reviews |
| 11:45–12:10 | Merge and run end-to-end | Deploy rules, persistence and anti-cheat tests | Real-device API/GPS tests, fix errors |
| 12:10–12:35 | First APK, dashboard polish | Fix security/persistence defects | Fix UI/network/permission defects |
| 12:35–12:50 | Full demo rehearsal, final integration | Test second account/device | Test search/filter/reviews, screenshots |
| 12:50–13:00 | Feature freeze, final build | Verify backend deployment | Verify real device and screenshots |
| 13:00–13:20 | Testing, critical fixes, submit APK/source/repo | Verify data/rules, assist debugging | Final screenshots and submission check |

Checkpoints: 10:15 API/Firebase feasibility; 10:45 auth and real places request; 11:45 all core modules connected; 12:10 working main; 12:35 APK; 12:50 freeze. If blocked for more than 10 minutes, notify team and pair briefly. Do not spend an hour polishing a single screen.

## 9. Priorities and fallback decisions

- P0: all official core features, security rules, anti-cheat safeguards, error handling, working APK. Do not drop required features for optional ones.
- P1: coherent UI, accessible contrast, empty/loading states, demo polish.
- P2: optional leaderboard, notifications, offline access, geofencing, advanced analytics, admin screen. Skip unless P0 is verified.
- If API fails: retry, check permissions/quota and switch only to another organizer-approved provider if feasible. Temporary fixtures are for development, not evidence of working API. Show honest error states.
- If Firebase functions fail: keep auth and database functional, use conservative transaction/rule safeguards and disclose gaps. Do not disable security rules.
- If time runs short: use simple list, badge and progress bar; no map, animation, elaborate charts or optional features.
- If release build fails: diagnose early; confirm whether organizers accept a working debug APK as fallback. Do not assume acceptance.

## 10. Final test matrix

| Test | Owner | Expected result |
|---|---|---|
| Register/login/logout and invalid credentials | Danial | Auth gate correct; readable errors |
| Set daily goal and restart | Hasanat | Goal persists |
| Start/pause/resume/cancel | Hasanat | Accurate state; cancelled session earns nothing |
| Valid completion and repeated request | Hasanat + Danial | One saved session and one reward |
| Change clock, background, restart, second device | Hasanat + Danial | No unintended rewards; limitations documented |
| Daily progress, session count, points, badge | Hasanat | Match persisted data |
| GPS denied, disabled, timeout | Haseeb | Helpful message and retry/settings |
| Live API, category, search, sorting | Haseeb | Real results and correct proximity |
| No internet/API failure/empty results | Haseeb | No crash; retry available |
| Save/remove favourite and sign in again | Danial + Haseeb | Correct persistent list |
| Invalid and valid reviews, reload | Danial + Haseeb | Validation and persistence |
| Account isolation and unauthorized writes | Danial | Denied by rules |
| Install APK on physical device | All | Launch and core flow work |

Start a real 25-minute session early enough to demonstrate genuine completion. For development tests only, use a clearly separated short-duration test configuration if permitted; remove it from submission unless organizers approve a short demo duration with the same validation. Never fabricate completed sessions or bypass rewards validation to impress judges.

## 11. Demo and submission

Hasanat introduces the problem, shows dashboard, goal, timer and progress/rewards. Danial demonstrates authentication, persisted favourites/reviews and explains security and reward validation. Haseeb demonstrates GPS, real nearby places, search/filter, distances and error handling. Each explains their own implementation and AI-generated code. Adjust demo length to judges' instructions; no per-team time is specified in the brief.

- [ ] Complete source code and README with setup, architecture, API configuration instructions, known limitations and team contributions.
- [ ] GitHub repository link with organizer access and latest tested commit.
- [ ] Working APK/application build. Run `flutter build apk --release` early; verify install and launch.
- [ ] Screenshots of login, dashboard, focus, progress, nearby list, details/reviews and favourites as implemented.
- [ ] No service-account credentials or unrestricted secret keys committed.
- [ ] Final submission by 1:20 PM according to official instructions.

## 12. Source and decisions

Source: **BEAT THE SCROLL - Mobile Application Development Competition.pdf**, CITE 2026, pages 1–3, sections 1–10. Required features, rules, schedule and deliverables above come from that brief. Team assignments, Flutter packages, schema, points formula, badge, architecture, internal milestones and fallback policies are proposed team decisions, not official rules. Confirm API approval, setup restrictions, backend availability and demo duration at briefing.
