# The AI in development builds (App Check)

The Monthly AI summary (FR-AI-01) calls Gemini through Firebase AI Logic,
which **requires Firebase App Check**: Firebase rejects every request that
does not come from the genuine app.

- **Release builds** (teachers' phones) prove themselves automatically with
  Play Integrity (Android) or DeviceCheck (iOS). Nothing to set up on the
  phone, but Play Integrity needs the app installed from Google Play.
- **Debug builds** (us, from VS Code) use a **debug token** registered in the
  Firebase console. The team's token is built into the app
  (`lib/core/app_check_debug_token.dart`), so there is **no setup**.

## Running

Open **Run and Debug** (Ctrl+Shift+D), pick a configuration from
`.vscode/launch.json`, choose the device at the bottom right (Chrome,
emulator or phone) and press **F5**. `flutter run` from a terminal works too.

| Configuration | Data | AI |
| --- | --- | --- |
| STS Kehadiran (sample data) | Sample classes (Mr. Ali) | Real Gemini |
| STS Kehadiran (real Firestore data) | Real Firestore | Real Gemini |
| STS Kehadiran (fake AI) | Sample classes | Written on the device, no Gemini |

## Keeping the token safe

The token lets anyone who has it use the project's Gemini quota (we are on
the free Spark plan, so at worst the quota runs out; nothing is billed).

- The repository must stay **private**.
- If the token leaks, or when the project ends: Firebase console →
  **Security → App Check → Apps → ⋮ → Manage debug tokens**, delete it under
  each app, add a new one under the **Android, Web and iOS apps**, and
  replace the value in `lib/core/app_check_debug_token.dart`.

## If the AI still shows the statistics instead

| In the logs | Cause | Fix |
| --- | --- | --- |
| `403`, `App attestation failed` | The token is not registered for this app (Android vs Web vs iOS) | Add it under that app in **Manage debug tokens** |
| `Too many attempts` | Many failed tries | Wait 5–10 minutes |
| "Daily AI limit reached" | 5 summaries a day (NFR-AI-03) | Tomorrow; in sample-data mode, restart the app |
| "The AI service is busy" | Gemini overloaded | Retry in a few minutes |
