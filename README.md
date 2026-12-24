# Lowcard

**Stock for a small workshop. A red card sits in every stack, and when it reaches the top, it's time to order.**

[![Boxes are taken from a stack until a red order card stands up on top](media/preview.webp)](https://github.com/Khaled-Karam-DEV/lowcard/raw/main/media/lowcard-promo.mp4)

*Click the picture to download the film (31 seconds, with sound).*

![Lowcard](media/lowcard-cover.png)

Shops have done this with real cards for decades: put a card in the stack, and whoever takes the box above it sends the order. Lowcard is that card, without the walk to the office.

## At a glance

| | |
| --- | --- |
| **For** | A workshop, garage or studio that keeps its own parts |
| **The problem** | A part runs out because nobody said it was low |
| **Runs on** | Android. The same code targets iPhone, not built yet |
| **Built with** | Flutter, Dart, Supabase (PostgreSQL) |
| **Tested** | 47 automated checks, run on every push. [![CI](https://github.com/Khaled-Karam-DEV/lowcard/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Khaled-Karam-DEV/lowcard/actions/workflows/ci.yml) |
| **About** | A personal project, with no client behind it |

## What's in it

- **Shelves of real-looking boxes.** Each part is a stack you can read from across the room, with its red card where you put it.
- **Take one.** Tap the button or swipe the top box away. Two taps are two boxes. Changed your mind? Put it back.
- **The card comes up.** It already says how many, from whom and for how much. Send it, and the order is copied, ready to paste to the supplier. It's only copied once the card has really gone, so two people don't order the same thing.
- **They're here.** Say how many came. The boxes land on every phone in the workshop.
- **No signal in the back room.** Keep taking. It's sent when you're back, and never counted twice.

Left out on purpose: sales, barcodes and accounting.

## Run it

```bash
flutter pub get
flutter run
```

It starts on an invented bicycle workshop and keeps everything on the phone.

## Database

Apply `supabase/migrations` and `supabase/seed.sql` to a Supabase project, turn on anonymous sign-ins, then:

```bash
flutter run --dart-define SUPABASE_URL=... --dart-define SUPABASE_PUBLISHABLE_KEY=...
```

The app asks for the workshop's code once. The seed makes a new one each time and shows it in its last line. Keep it somewhere: the database only stores a fingerprint.

These rules are held by the database itself, not only by the app:

- stock can't go below nothing, however many people reach for the last box
- the same take, sent again after a lost answer, counts once
- a part's card can only be at the supplier once, and comes back once
- stock changes only by writing down who did what, and no phone can edit that
- nobody sees or touches another workshop
- after five wrong codes, a phone waits a quarter of an hour

## Tests

```bash
flutter test                                          # rules, screens, awkward sizes, text up to 3×
cd supabase/tests && npm install && npm test          # the real migration, on Postgres in memory
flutter test supabase/tests/live.dart --dart-define … # four phones on a running Supabase
```

`film/shoot.dart` films the app one frame at a time.

## Good to know

- Tarn Cycles, its people and its suppliers are invented.
- "Send the card" copies the order as text. Lowcard doesn't email suppliers or pay anyone.
- Parts, prices and people are set in the database. There is no screen for editing them yet.
- Everyone with the workshop's code is trusted: the name on a phone is chosen, not proven.
- It was checked as a release build on an Android emulator, and against a local Supabase. The iPhone version has never been built or run.
