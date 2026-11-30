# Firestore security rules tests

`rules_suite.mjs` checks the Firestore rules against the **local Firestore
emulator** only: no real project, no data, no credentials, no cost. It uses
the emulator's unsigned test tokens to act as user `u1`, user `u2`, or a
signed-out client.

It covers the profile (`users/{uid}`), the Watch List
(`users/{uid}/watchlist/{movieId}`) and the Watch History
(`users/{uid}/watchHistory/{movieId}`):
- owner, other-user and unauthenticated access;
- reads, listing, creates, updates and deletes;
- field and type validation;
- default deny for every other collection, sub-collection and
  collection-group query.

## Requirements
- Firebase CLI (`npm i -g firebase-tools`)
- Java 11+ (for the emulator)
- Node 18+ (for `fetch`)

## Run

From the project root, against the rules in `firebase.json`
(`firestore.rules`):

```bash
firebase emulators:exec --only firestore --project demo-movie-rules-check \
  "node firestore_tests/rules_suite.mjs demo-movie-rules-check"
```

`demo-*` project IDs never touch a real Firebase project.

The deployed `firestore.rules` includes the Watch List and Watch History
rules, so all sections (A-D) run against it directly.

The script prints PASS/FAIL per check and exits with code 1 if any check
fails.
