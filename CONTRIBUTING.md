# Contributing to IlmLoop

Thank you for helping improve IlmLoop. Keep changes focused, explain the user impact, and avoid committing project credentials or personal data.

## Tooling

Use the same major toolchain versions as continuous integration:

- Flutter 3.29.0 with Dart 3.7
- Node.js 22 with npm
- Java 21 for the Firebase Emulator Suite

## Development workflow

1. Fork the repository and create a branch from `main`.
2. Install the pinned-compatible Flutter toolchain and run `flutter pub get`.
3. Run `npm ci` to install the locked Firebase rules-test dependencies.
4. Copy `firebase.defines.example.json` to the ignored `firebase.defines.json` only when connected Firebase behavior is needed.
5. Make a focused change and add or update tests for behavior you modify.
6. Run the quality checks before opening a pull request.

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build web --release
npm run test:rules
```

## Pull requests

- Use a clear title and describe both the problem and the solution.
- Link related issues and include screenshots or recordings for visible UI changes.
- Document schema, rule, index, or configuration changes and their rollout impact.
- Update README migration guidance whenever a data contract changes.
- Keep unrelated refactors out of feature or bug-fix pull requests.
- Confirm that no Firebase values, service-account files, signing keys, tokens, or user data are included.

## Firebase rules and data-contract changes

The application and rules share strict assumptions that contributors must preserve:

- Authenticated-readable `users/{uid}` profiles exclude `email`, `fcmToken`, `averageRating`, and legacy `photoUrl`; owner-only account and messaging data lives under `users/{uid}/private/account` and `users/{uid}/private/messaging`.
- Skills expose `userName`, not `userEmail`, and are maintained as atomic deterministic `<exchangeId>_offer` / `<exchangeId>_request` pairs.
- Chats use sorted participant IDs and transaction-only creation; identity fields are immutable.
- Sessions must be future-dated and reference the matching offer.
- Reviews use `<sessionId>_<reviewerUid>` and require a confirmed session between reviewer and reviewed user.

When changing one of these contracts, update the client, rules, tests, and migration documentation together. Do not deploy a stricter schema over incompatible production documents. Existing projects with legacy public user fields or old skill records require an administrative migration before rollout; newly initialized projects using the current client do not.

Use a dedicated development project for manual testing. Do not test destructive migrations against production data.

Rules changes must include emulator-backed allow and deny coverage. Install the locked dependencies and run:

```bash
npm ci
npm run test:rules
```

The command uses the reserved demo project ID `demo-ilmloop` and starts local Firestore, Realtime Database, and Cloud Storage emulators, so it needs no Firebase login or live project credentials. Coverage includes paired skills, chats/messages, sessions/reviews, notifications/private documents/public profiles, presence, and profile-photo storage authorization.

Changes to `firestore.rules`, `database.rules.json`, `storage.rules`, or `firestore.indexes.json` should explain the affected client queries and deployment order in the pull request.

## Commit style

Prefer short, imperative commits such as:

```text
feat: add marketplace category filters
fix: prevent duplicate session requests
docs: clarify Firebase setup
```

## Reporting problems

Open an issue with reproduction steps, expected behavior, actual behavior, platform, and Flutter version. Report security concerns privately to the repository owner; do not publish credentials, private messages, or personal information in an issue.

## Legal note

Only submit code and assets that you have the right to contribute.
