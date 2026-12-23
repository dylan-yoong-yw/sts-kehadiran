# The AI in development builds (App Check)

The Monthly AI summary (FR-AI-01) calls Gemini through Firebase AI Logic,
which **requires Firebase App Check**: Firebase rejects every request that
does not come from the genuine app.

- **Release builds** (teachers' phones) prove themselves automatically with
  Play Integrity (Android) or DeviceCheck (iOS). No token is involved.
- **Debug builds** (us, from VS Code) use a **debug token** registered in the
  Firebase console. The team shares one registered token, kept in each
  person's local `.env` file, never in git.

## One-time setup

1. Copy `.env.example` to `.env` in the project folder (`.env` is
   git-ignored):

   ```
   Copy-Item .env.example .env
   ```

2. Open `.env` and replace `paste-the-team-token-here` with the team token
   from our group chat:

   ```
   APPCHECK_DEBUG_TOKEN=the-team-token
   ```

3. Check that git does not see it: `git status` must not list `.env`.

## Running

Open **Run and Debug** (Ctrl+Shift+D), pick a configuration from
`.vscode/launch.json`, choose the device at the bottom right (Chrome,
emulator or phone) and press **F5**. Every configuration reads `.env`, so the
same token works on every device and browser, on any port, and after
reinstalling the app.

| Configuration | Data | AI |
| --- | --- | --- |
| STS Kehadiran (sample data) | Sample classes (Mr. Ali) | Real Gemini |
| STS Kehadiran (real Firestore data) | Real Firestore | Real Gemini |
| STS Kehadiran (fake AI) | Sample classes (Mr. Ali) | Written on the device, no Gemini |

Firestore is the default: the sample data and fake AI configurations pass
`--dart-define=USE_FIRESTORE=false` to show sample classes instead.

The configurations need a `.env` file to exist; if you have no token yet,
copy `.env.example` anyway: the placeholder is ignored, and the device makes
up its own token as described below.

From a terminal, pass the file yourself:

```
flutter run -d chrome --dart-define-from-file=.env
```

Without `--dart-define-from-file=.env` (or without a `.env`), the app still
starts, but each device or browser makes up its own debug token, printed in
the logs, which must be registered in the Firebase console before the AI
works there.

## Keeping the token safe

The repository is **public**. Anyone with the token can get past App Check
and use the project's Gemini quota (on the Spark plan nothing is billed, but
the quota could run out and the AI summary would stop working for teachers).

- The token never goes in git: not in code, `launch.json`, issues, PR
  comments or commit messages. Share it only in the team's private chat.
  `test/app_check_debug_token_test.dart` fails if a token-like value is
  written into the token file, `launch.json` or `.env.example`.
- To rotate it (if it leaks, or when the project ends): Firebase console →
  **Security → App Check → Apps → ⋮ → Manage debug tokens**, delete it under
  the **Android, Web and iOS apps**, register a new one under all three,
  update your `.env`, and send the new token to the team privately.

## If the AI still shows the statistics instead

| In the logs | Cause | Fix |
| --- | --- | --- |
| `403`, `App attestation failed` | No token passed, or not registered for this app (Android vs Web vs iOS) | Check `.env` holds the current team token and you ran with `--dart-define-from-file=.env` (F5 does); check the console lists it for that app |
| `Too many attempts` | Many failed tries | Wait 5–10 minutes |
| "Daily AI limit reached" | 5 summaries a day (NFR-AI-03) | Tomorrow; in sample-data mode, restart the app |
| "The AI service is busy" | Gemini overloaded | Retry in a few minutes |
