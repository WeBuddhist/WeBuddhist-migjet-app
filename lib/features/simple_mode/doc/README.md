# Simple mode

A Home for elders: a few large bricks, no login, no menus. Behind `BRAND_FEATURE_SIMPLE`, on for Migjet only.

## What it does
- **First page** (`/choose-home`): Simple or Normal, usually answered by a helper. Simple is remembered on the phone. Normal goes to the usual login and is asked again until they sign in.
- **Home** (`/simple`): the moon and Tibetan date, then the bricks. The last two bricks share a row. A brick with no prayers says "coming soon" and can't be pressed.
- **Prayer page** (`/simple/<brick id>`): all of a brick's prayers on one page, set like a prayer book. Play moves the page slowly, because there are no recordings yet.
- **Lesson** (`/simple/learn`): the newest lesson's text, with the teacher's recordings as parts 1, 2, 3. Each part remembers where it was left, and one button goes back 30 seconds. Text and recordings are kept on the phone.
- **Going back to the first page:** hold the moon for three seconds. From the Normal app: the back button on the login page, or the Simple row in Settings.
- **Links and notifications** open the Simple Home while Simple is on.

## Changing the bricks
Everything a brand decides is in `brand/<app-id>/assets/`, not in the code:

| File | What is in it |
|---|---|
| `simple_home.json` | Page colours, and each brick's name, picture, colours and prayers |
| `simple_prayers.json` | The prayers. `<small>…</small>` is yigchung. `source` is shown under a text whose licence asks for it |

- `dates`: the brick shows only on these days, for an in-person session. Bricks with `hideOnSessionDays` make room for it.
- `lunarDay`: shows the next date with this day of the Tibetan month.
- `lessons`: `{"space": …, "language": …, "application": …}` makes the brick open the newest lesson. A lesson is a published plan of that space whose day 1 has a TEXT subtask with recordings: the text is the prayer, its audios are the parts. The newest is the one with the latest start date. With none, the brick says "coming soon". `application` is only for a space that isn't linked to this app yet: the request is then sent as that app's. Leave it out once the space is linked, so its plans can't be found in WeBuddhist.
- `notice`: `{"text": {…}, "audioUrl": "https://…"}` adds the notification brick, which only plays its voice. `null` hides it. The admin page will set it later.

## How it is built
- `domain/home_mode.dart` decides where a path goes. `app_router.dart` asks it before the usual `RouteGuard`.
- `domain/simple_home.dart` holds the bricks, prayers and next prayer day.
- The date comes from the calendar feature's offline engine, so it works with the calendar switched off.
