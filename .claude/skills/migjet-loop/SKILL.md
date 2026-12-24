---
name: migjet-loop
description: Runs all work on the Migjet app from one plain request, calling every other skill itself - talk and agree a plan, mock-ups shown to users, build in small commits, code review, phone test, release, feel again. Use FIRST whenever someone asks for a new feature, a change, a fix or a redesign in Migjet, brings notes from a user visit, says a user liked or rejected a mock-up, says a phone test passed or failed, or asks "where are we". Start here before writing any code, even if the request sounds simple.
---

# The Migjet loop

Migjet is the community app for ordinary Ladakhi people, made from the WeBuddhist app. The person you work with talks to users and to you. They type plain sentences: **you** choose and call the skills, move the card, commit, review and build. Never ask them to run a command or name a skill.

```
Talk ──> Mock-up ──> user satisfied? ──no──> Mock-up again
                          │ yes
                          v
        Build ──> Review ──> Phone test (dev) ──> Release (main) ──> Feel again ──> Talk
```

## Stop only here
Between these points, keep going without asking:
1. **Plan:** they agree the one-page plan.
2. **Mock-up:** a user, not the person you work with, has tried it and said it does their job.
3. **Phone test:** they have tried it from `dev` and say it works.
4. **Merge to `main`:** they say yes to that pull request. A yes covers that pull request only.

Also stop for anything the plan didn't cover that costs money, needs new backend work, or can't be undone.

## Start every time
1. Find the card on the board (below) and read its Status. No card: this is a new need, start at stage 1.
2. Say the stage and the next step in one line, then do it.

**A small bug fix** (something that worked, or should work, and doesn't) skips stage 2: use `engineering:debug` to find the cause, write a test that fails, fix it, then go on from Review. If the fix changes how something looks or behaves, it isn't small.

## Where things live
| What | Where |
|---|---|
| Plans, Feedback Digest, User Constitution, Solution Journal | `../records/`, next to this repo and outside git. They hold real people's words, and this repo is public: never commit them or paste from them |
| Cards | Board "Migjet x WB", project 176 in the WeBuddhist organization, as draft items |
| Mock-ups | A Magic Patterns project (MagicOS) |
| Code | This repo |
| Backend | `../WeBuddhist-Backend`, a read-only reference. See the `migjet-backend` skill |

**Privacy** on cards, mock-ups, commits and pull requests: no real names, phone numbers, photos of people or personal stories. Write "an elderly woman in Leh". Mock-ups use made-up data.

## The board
Move the card yourself as each stage starts:

| Status | Means |
|---|---|
| Feedback | A need heard from users; talking it through |
| Plan agreed | The plan has a yes |
| Mock-up | Designs being shown to users |
| Approved | A user said the mock-up does their job |
| Building | On a `feat/` branch |
| In review | Checks and code review, fixing what they find |
| Phone test | Merged into `dev`, on the phone |
| Released | In `main`, with users |
| Feel again | Watching users with the real feature |
| Done | The success measure is met with more than one user |

```sh
gh project item-list 176 --owner WeBuddhist --format json
gh project item-create 176 --owner WeBuddhist --title "…" --body "…" --format json
gh project field-list 176 --owner WeBuddhist --format json     # Status field id and option ids
gh project item-edit --project-id <project> --id <item> --field-id <status> --single-select-option-id <option>
```

## 1 Talk
Status `Feedback`.
- Ask, a few at a time, only what you can't find out yourself: who is this for, what were they trying to do, what happened, how do we know, what would "better" look like. Keep what was seen apart from what we think it means.
- Read the User Constitution and earlier digest entries, then the feature's `lib/features/<feature>/doc/README.md`. Say so if the app already does this, or if a feature that is switched off would.
- Add a Feedback Digest entry in `../records/feedback-digest.md`: date, who (a description), the job, what happened, their words, evidence, then "What we think it means".
- Write the plan in `../records/plans/<short-name>.md`, one page: the need in the user's words; the smallest thing that meets it; what is left out; screens touched; new or existing switch; backend (existing endpoint, or needs new work); how it will be measured; risks.
- Card title is the need, not the solution: "Find the evening prayer in one tap", not "Add a button".

**Stop: agree the plan.** Then Status `Plan agreed`.

## 2 Mock-up
Status `Mock-up`.
- In Magic Patterns, use the project "Migjet": `list_projects`, else `create_project`. Call `read_project_guide` before writing anything in it, then `ask_magicos` for new designs. To change a screen the app already has, rebuild it from the Flutter code first, so users see their own app.
- Offer two small, clearly different options as clickable phone screens. Say what each assumes about the user.
- Style from `brand/migjet/brand.json` and `DESIGN.md`. Text in the language the user reads; ask if unsure.
- Run `impeccable` critique on both and fix what matters before anyone sees them.
- Hand over the links and three questions for the user: Can you do <the job> with this? Where would you get stuck? Which one would you use tomorrow?
- Each round, add a Solution Journal entry in `../records/solution-journal.md` (date, what we showed, what the user did and said, decision). Change only what the user asked for or struggled with.
- After four rounds without a yes, say the need may be wrong and go back to stage 1.

**Stop: a user says it does their job.** Status `Approved`, and add the design's link to the card.

## 3 Build
Status `Building`. Build only the approved mock-up, in Flutter, never by copying its web code.
1. `git switch main && git pull`, then `git switch -c feat/<short-name>` (`fix/<short-name>` for a bug).
2. Follow `migjet-flutter`. For layout, tests and other Flutter work, use the matching `dart-flutter` plugin skill. For data, follow `migjet-backend`.
3. A new feature goes behind a new `BRAND_FEATURE_<NAME>` switch, as `AGENTS.md` describes: on in `brand/migjet/`, off in `brand/webuddhist/` and `brand/template/`.
4. **Commit step by step**, as each step works, not at the end:
   switch → data and domain → screen → ways in → tests → translations → the feature's `doc/README.md`.
   - One idea per commit, and each one passes `flutter analyze` and the tests for what it touched.
   - Conventional Commits with a scope: `feat(prayers): …`, `test(prayers): …`.
   - Stage files by name. Never `git add .` or `git add -A`. Read `git diff --staged` before each commit.
   - Never commit `.env*`, anything from `../records/`, or the local change to `android/app/src/prod/google-services.json`.

## 4 Review
Status `In review`. Do all of it, in this order, without being asked:
1. `simplify`, and commit its cleanups on their own.
2. `code-review` at high effort against `main`. Check each finding against the code, fix the real ones, one `fix(…)` commit each, and note why you left any.
3. Screens changed: `impeccable` audit (it reads Flutter), plus the checklist in `migjet-flutter`.
4. Sign-in, personal data, storage or the network layer changed: `security-review`.
5. Every check in `AGENTS.md`, and the brand tests again with `brand/migjet/brand.json`. Run `flutter pub get --enforce-lockfile` first, by itself. Then the Tolgee checks and `flutter analyze --no-pub` can run beside the full `flutter test --no-pub`; without `--no-pub` they refresh packages at the same time and the tests fail to start. Run the brand test runs one after another: test runs share `build/`. Read the end of each log: it must say all tests passed. Fix failures; never skip or weaken a test.

If fixes changed much, review once more.

## 5 Phone test
Status `Phone test`. `dev` is only for trying things on our own phone. It may hold several unfinished features and is never merged into `main`.
1. `git switch dev && git pull`, `git merge --no-ff feat/<short-name>`, `git push`.
2. `flutter build apk --debug --flavor prod -t lib/main_staging.dart --dart-define-from-file=brand/migjet/brand.json`
3. `adb devices`, then `adb install -r build/app/outputs/flutter-apk/app-prod-debug.apk`. No phone listed: ask them to plug it in with USB debugging on.
4. Say in three lines what to try, including once with no internet.

**Stop: they say it works.** If not, fix it on the `feat/` branch, review the fix, and merge into `dev` again.

## 6 Release
1. Push the `feat/` branch and open the pull request in this repo, never the mother app's: `gh pr create --repo WeBuddhist/WeBuddhist-migjet-app --base main`. Body: the need, the approved mock-up, what changed, the switch, how it was tested, review results, screenshots without people.
2. **Stop: ask for a yes to merge**, naming the pull request. Never push straight to `main`.
3. After the merge, Status `Released`. Build from `main` as above for the users' phones.
4. Use `migjet-map` to refresh the mind map.

This is a test release on the testing server. **Don't enable or run the GitHub workflows in this repo:** they build and upload WeBuddhist (`org.pecha.app`), not Migjet. For a store release, ask the lead developer.

If the feature could help every community, say so: behind its switch, it can go to the mother app's `develop`.

## 7 Feel again
Status `Feel again`. The same user first, then more users. New Feedback Digest entry against the card's measure: easier? less pain? more joy? Met with more than one user: Status `Done`. If not, back to stage 2 on the same card.
