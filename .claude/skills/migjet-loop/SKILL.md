---
name: migjet-loop
description: Runs the WeBuddhist Method for the Migjet app, one stage at a time - user feedback, a card, mock-ups shown to the user until they're satisfied, the build behind a feature switch with a pull request, then a test release and feeling it again with users. Use when the Solution Engineer brings notes from a user visit, asks to make a card or a mock-up, says a user approved or rejected a mock-up, asks to build or release a feature, or asks "where are we" on a card.
---

# The Migjet loop

Migjet is the community app for ordinary Ladakhi people, made from the WeBuddhist app. The Solution Engineer and the Community Partner spend about 60% of their time with users and 40% with AI. This skill is the 40%: keep each session short and send them back to users.

The loop, for one need at a time:

```
1 Feedback ──> 2 Card ──> 3 Mock ──> user satisfied? ──no──> 3 Mock again
                                          │ yes
                                          v
               6 Feel again <── 5 Release <── 4 Build
                    │
                    └──> 1 Feedback, same user first, then more users
```

Nothing gets built until a user has chosen a mock-up and said it does their job. A mock-up costs an hour; a feature nobody wants costs weeks.

## Start here every time
1. Find where the work stands: ask which card it's about, or list the board's cards and their Status (`gh project item-list <number> --owner WeBuddhist`).
2. Say the stage and the one next step, then do only that stage. Don't skip a stage because the answer seems obvious.

## Where things live
| What | Where | Why |
|---|---|---|
| Feedback Digest, User Constitution, Solution Journal | Google Drive, `WeBuddhist shared drive / 1 Partners / Migjet × WeBuddhist / Migjet App`. Drafts in `~/src/migjet-records/`, which the Solution Engineer uploads | They hold real people's words. This repo is public: never commit them |
| Cards | The GitHub project "Migjet x WB" (organization WeBuddhist), as draft items | One board per partner. Draft items aren't public issues |
| Mock-ups | Magic Patterns, through its MCP server; or a private claude.ai artifact if it isn't connected | Thrown away once the feature is built |
| Code | `WeBuddhist/WeBuddhist-migjet-app`, branch from `main`, pull request into `main` | |

If the board doesn't exist, ask before creating it (`gh project create --owner WeBuddhist --title "Migjet x WB"`), and add a single-select field Status with the options `Feedback`, `Mock`, `Approved`, `Building`, `In review`, `Released`, `Feel again`.

Privacy everywhere outside Drive: no real names, phone numbers, photos of people or personal stories on cards, in mock-ups, commits or pull requests. Write "an elderly woman in Leh", not her name. Mock-ups use made-up data.

## 1 Feedback
The Solution Engineer gives notes, a voice-memo transcript or a story, in any language.
- Draft a Feedback Digest entry in `~/src/migjet-records/feedback-digest.md`: date; who (a description, not a name) and where; the phone; the job they were trying to do and why it mattered that day; what happened, as observed; what they said, in their words; what they enjoyed; evidence (where the screenshot or voice note is); and last, under its own heading, "What we think it means". Keep what was seen apart from what we think it means.
- Ask the Solution Engineer to check it with the user: "Did I understand you? What did I miss?"
- Compare with earlier entries and the User Constitution. If the same pain shows up in two or more entries, or the user named it as their main pain, propose a card. Otherwise it stays in the digest: most observations never become a card.
- When a need is confirmed with users, propose a change to the User Constitution (`~/src/migjet-records/user-constitution.md`): 1-3 personas and 1-3 main jobs, five at most of each; for each job its routine, pains, joys, constraints, evidence and confidence, and its success measures: can they finish the job more easily, with less effort, with more meaning or joy; baseline and target.

## 2 Card
Only with the Solution Engineer's yes. Add a draft item to "Migjet x WB" with Status `Feedback`:
- **Title:** the need, in the user's terms: "Find the evening prayer in one tap", not "Add a button".
- **Body:** the job and why it matters; the pain; the User Constitution job it serves; the success measure; links to the Drive entries; "Who tests it: <description>".
No solution on the card yet.

## 3 Mock
Set Status `Mock`.
- Read the card and the User Constitution. Offer two different options, each one small. Say what each assumes about the user.
- Make both as clickable phone-sized mock-ups in Magic Patterns (`create design`), styled as Migjet: colours, fonts and name from `brand/migjet/brand.json`, the logo from `brand/migjet/assets/`, and a real screenshot of the current screen to start from. Text in the language the user reads; ask the Solution Engineer if unsure.
- Give the Solution Engineer the links to open on a phone with the user, and three questions to ask: Can you do <the job> with this? Where would you get stuck? Which one would you use tomorrow?
- **Each round** the Solution Engineer reports back: add a Solution Journal entry (`~/src/migjet-records/solution-journal.md`: date, round, what we showed, what the user did and said, decision), then change only what the user asked or struggled with, and show again.
- **Stop when** the user, not the Solution Engineer, has used the mock-up and said it does their job. Then set Status `Approved` and add the approved design's link to the card.
- After four rounds without that, say so: the need may be wrong. Go back to stage 1 with the user.

## 4 Build
Set Status `Building`. Build only the approved mock-up, in Flutter, matching the app's own widgets and theme rather than the mock-up's web code.
1. `git switch main && git pull`, then `git switch -c feat/<short-name>`.
2. A new feature goes behind a new switch `BRAND_FEATURE_<NAME>`, as `AGENTS.md` describes: add it to every `brand/*/brand.json` and `lib/core/brand/brand.dart`, on in `brand/migjet/`, off in `brand/webuddhist/` and `brand/template/`. A switch removes only the feature's ways in; a link into a feature that's off opens Home. A change to a feature Migjet already has needs no new switch, unless WeBuddhist shouldn't get it.
3. Commit in small steps, each one working: the switch, then the feature, then its tests, then analytics if any. Conventional Commits with a scope: `feat(prayers): …`, `test(prayers): …`. Never commit `.env*`, the records, or the temporary Firebase file.
4. Run the checks in `AGENTS.md` before pushing. Fix failures; don't skip a test.
5. Build and install on the Solution Engineer's phone: `flutter build apk --debug --flavor prod -t lib/main_staging.dart --dart-define-from-file=brand/migjet/brand.json`, then `adb install -r build/app/outputs/flutter-apk/app-prod-debug.apk`. Ask them to compare it with the approved mock-up.
6. Push the branch and open the pull request in Migjet's own repo, never the mother app's: `gh pr create --repo WeBuddhist/WeBuddhist-migjet-app --base main`. Body: the need in the user's words, the approved mock-up link, what changed, the switch, how it was tested, screenshots without people in them. Set Status `In review`.
7. Never push to `main` and never merge: a person reviews and merges.

## 5 Release
After the pull request is merged. Set Status `Released`.
- Build from `main` and install it on the test users' phones the same way, or send the APK file to the Solution Engineer to share. This is a test release on the testing server.
- A Play Store release isn't set up for Migjet yet: the workflows in `.github/workflows/` build WeBuddhist (`org.pecha.app`) and upload it on a push to `main`. Don't enable or run them in this repo. For a store release, the Solution Engineer asks the lead developer.
- If the feature could help every community, note it for the fortnightly review with the mother app's core team: it's behind a switch, so it can go to `develop` without changing WeBuddhist.

## 6 Feel again
Set Status `Feel again`. The same user tries the real feature first, then more users.
- Back to stage 1: a new Feedback Digest entry, and the card's success measure: easier to get the job done? Less pain? More joy?
- Done when the measure is met with more than one user: close the card. If not, a new round from stage 3 on the same card.
