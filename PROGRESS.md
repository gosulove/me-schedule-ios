# Progress

Spec version implemented: see `SPEC_VERSION` (2.0.0).

| Step | Status | Notes |
|---|---|---|
| S1 | Done, confirmed | XcodeGen project, tokens, 23 icons, app icon, CI build, TestFlight upload workflow |
| S2 | Done (dev branch) | SwiftData Tag/Event, default tags on first launch, Debug-only sample data |
| S3 | Done (dev branch) | Home: week strip, ring card, large/compact cards, empty state |
| S4 | Done (dev branch) | New/edit sheet, delete + bottom confirmation, `···` menu, tag editor sheet (used by `+ New Tag`) |
| S5 | Done (dev branch) | Month calendar, day list, No events card |
| S6 | Done (dev branch) | Settings page, tag list, add/edit/delete tag with confirmation |
| S7 | Done | Local reminders |
| S8 | Done | Polish pass against the designs; merged to main; TestFlight upload run by the owner (see below) |

## S1 notes
- Project is generated from `project.yml` (XcodeGen); the `.xcodeproj` is not committed.
- `MyPlan/Tokens.swift` mirrors `design/tokens.json` (1.2.0). Icons are template images in `Assets.xcassets/Icons` (`AppIcon.house.image`, tinted at runtime).
- Home is a shell: title "My Plan" only.
- CI (`.github/workflows/build.yml`): simulator build on every push; the claude/** branch run commits `screenshots/01-home.png` (simulator, clock fixed to 09:42). Pushes to main and manual runs also archive and upload to TestFlight when these Secrets exist: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`. Without them the upload step is skipped.
- Screenshot is the empty shell, so there is nothing to compare against `design/screens/01-home.png` yet (S3).
- Build verified green on GitHub Actions (macos-26, simulator). The archive/upload step has not run yet (no Secrets); it is untested until the first upload.

## Segment 1 (S2 + S3) notes
- Build and unit tests pass on CI. `screenshots/01-home.png` (sample data, clock fixed 09:42) matches `design/screens/01-home.png` apart from: tag gradients follow tokens 1.2.0 (Dining is cyan to blue, not the blue in the PNG); compact-card icons are the filled `plus-cross` / `house` as design-spec says; status bar is the real simulator one.
- Sample data: Debug build + launch argument `-UseSampleData` only (in-memory store, fixed now). Not compiled into Release.
- Decisions where the spec is silent:
  - Ring card shows the event in progress (earliest start), else the next timed event today; all-day events never go in the ring. The ring event is not repeated in the list below.
  - NEXT ring fill = 1 - minutes/60 (empty when an hour or more away). Durations of 60+ min read like `in 2 h 15 min`.
  - Large card = first remaining event not yet finished today (all-day counts); on other days the first event of the day. Finished events stay below as compact cards, in time order.
  - An event shows on every day it overlaps (multi-day, past midnight). All-day events store start/end as dates and show `All day`.
  - Default tags are created once on first launch; deleted defaults do not come back.
  - Swiping the week strip moves the selected date by 7 days.
  - New event start = the next whole hour of the current time, on the selected day.
- Settings, month, and add/edit/delete buttons exist on Home but are wired in segments 2 and 3.

## Segment 2 (S4 + S5) notes
- CI green (build + unit tests). Screenshots 01, 03, 04, 05, 06, 07 are in `screenshots/` (one simulator, sample data, 09:42). 02 (`···` menu) is a system menu that cannot be opened from a launch argument, so it has no screenshot.
- Differences from the designs, all deliberate:
  - Date/time rows use the system compact `DatePicker` (two pills: `4 Dec 2026` and `10:00`, 24 h, English) instead of one pill like `4 Dec, 14:00`, because the spec asks for the system picker. The switch is the system switch (green when on).
  - Tag gradients follow tokens 1.2.0 (Dining differs from the PNG); Health and Family use the filled `plus-cross` / `house` icons.
  - The 05 PNG shows a filled example form; the screenshot is the empty new-event form. Placeholder text `Event title` / `Optional` is added.
  - Delete confirmation is a custom bottom card (design 07) rather than the system dialog, because iOS 26 shows the system dialog as a popover without Cancel.
- Decisions where the spec is silent:
  - Changing Starts moves Ends by the same amount (duration kept); Ends cannot be set before Starts.
  - Turning All-day on snaps both dates to midnight; turning it off restores the previous time of day and duration. All-day events show `All day`.
  - Saving selects the event's start day on Home.
  - `+ New Tag` in the form opens the tag editor; the new tag is selected in the event automatically. Tag names are unique (case-insensitive); Save is disabled otherwise.
  - Month: tapping a greyed day from the neighbouring month selects it and switches month. Colour bar is the first tag's colour, grey with no tag.
  - Swipe-back works on the month page although the navigation bar is hidden.
- Unit tests added: month grid, event create/update/delete, draft normalising, tag order, deleting a tag keeps events, unique tag names.

## Segment 3 (S6) notes
- Settings (design 08): Notifications switch and Default reminder menu are stored on the device (`AppSettings`). The new-event form already reads the default reminder. The Notifications switch only takes effect once reminders exist (S7).
- Tag management (design 09): tap a tag row (whole row, not just `›`) to edit; `+ Add Tag` creates; Delete Tag asks `Delete {name}?` first and keeps the events (they only lose that tag). Names must be unique; Save is disabled for empty or duplicate names. New tags go to the end of the list.
- Screenshots 08 and 09 added.

## Segment 4 (S7 + S8) notes
- Reminders: `Reminders` (pure logic, unit tested) decides fire times and the nearest 64; `NotificationScheduler` rebuilds all pending local notifications from the events. It runs after save, delete, the Notifications switch, and whenever the app becomes active. Permission is requested the first time an event with a reminder is saved (or when Notifications is switched back on). Title = event title; body = `12:00 - 13:30 · Place`. All-day reminders count from 09:00 on the day. Banners also show while the app is open.
- If notification permission is refused in iOS Settings, the app does not show any hint; reminders simply do not appear.
- S8 polish: the card shadow was blurring the text inside cards; it now sits on the background only. Delete confirmation, tag editor, and all pages were walked through against the designs (see the notes above for the remaining deliberate differences).
- CI also built the Release configuration once (`[release-check]` commit) and it passed, so the archive step compiles.
- Not verifiable in the simulator screenshots: actual notification delivery, the `···` menu (02), swipe-back, date picker popups. These need the check on a real iPhone.

## v2.0 (spec 2.0.0)
- Home is now a main card plus an `All Upcoming` list, with `Past ›` leading to a new Past page. Removed: week strip, ring card, large card and `···` menu (and their code: ring/week logic, `deleteTarget`, root-level delete dialog). Delete now only lives in the edit page. `MARKETING_VERSION` = 2.0.
- Data is untouched: no model change, same store and settings, so existing events, tags and reminders carry over. Reminders still rebuild after save/delete/launch.
- Rules implemented as written in features.md 2.0: upcoming = end later than now (all-day counts to the end of its last day); main card = earliest-start live timed event, else the first upcoming one, and it is not repeated in the list; chips/lines `N min left`, `in 25 min`, `in 2 h 15 min`, `Today`, `Tomorrow`, `in N days`; Past is newest-finished first with `Today` / `Yesterday` / `N days ago`.
- Choices where the spec is silent:
  - Home date line shows today; tapping it opens the month calendar on today. New event from Home goes on today, from the calendar on the selected day.
  - The home screen refreshes every 15 s (Past every 30 s), so events move to Past within seconds of ending.
  - Event with no tag: main card uses `#8e8e93 → #636366`, grey calendar icon. The main card glow uses the tag colour at 30 % (the design uses a fixed blue).
  - Hours over 60 in the live chip read `2 h 15 min left`.
  - Empty Past shows plain `No past events` text.
- Screenshots 01-home and 10-past are regenerated by CI; 03–09 are from v1 and unchanged (the pages did not change). 02 is gone with the menu.
- Unit tests added: upcoming/past split, main-card choice, relative texts, past texts, hero date line.

## v2.1 (spec 2.1.0)
- Start-only events: no end time, no All-day. An event moves to Past one hour after it starts; the live chip reads `Just now` / `N min ago`; cards show only the start time. `MARKETING_VERSION` = 2.1.
- Reminder default is `1 hour before`; new Repeat 1–9 (default 1, 5 minutes apart). Ring i = start − lead + (i−1)×5 min; later rings still fire after the start time; only future times are scheduled; every ring counts toward the 64-notification limit. Repeat is greyed out when Reminder is None. Notification ids are `<event id>#<i>`.
- Settings page: Reminders block removed (no notification switch, no default reminder). Permission is asked on the first save of an event with a reminder.
- Starts is now two buttons with custom panels (date: month grid; time: hour 00–23 / minute 00–55). Date tap closes; hour keeps the panel open; minute closes; tap outside closes and keeps the value. A minute not on the 5-minute grid is left unhighlighted and kept.
- Tags are single-select (tap another to replace, tap the selected one to clear). A tag created from the form replaces the selection.
- Tapping a notification (cold start, background, any page) goes to Home: open sheets are dismissed (unsaved edits dropped) and the navigation stack is cleared. A tap that arrives before the UI exists is kept and applied once it is up.
- Upgrade from 2.0 (`Migration.run`, every launch, idempotent, never deletes): all-day events → that day 09:00; several tags → the first; end time unused; repeat 1; reminders kept; the old Notifications / Default reminder settings are removed. Reminders are rebuilt on launch.
- Storage: no table is dropped or renamed. The old `end`, `allDay`, `tagIds` columns stay in the store (unused / single element) so the 2.0 store opens as is; the only schema change is a new `repeatCount` column with default 1 (automatic lightweight migration).
- Spec-silent choices: a live event that began before midnight says `Yesterday · 23:30` on the main card; the sample data's Team Sync keeps only its first tag (Work).
- Added the `repeat` icon (from the design HTML) as an imageset since design/icons has none.
- Unit tests: reminder times (Repeat, clamping, past times skipped, 64 cap), Past rule and relative texts, upgrade from 2.0 (all-day, tags, reminders kept, idempotent). Earlier CRUD / tag-deletion tests kept, adapted.
- Screenshots regenerated by CI: 01, 05, 06, 07, 08, 10, 11, 12.

## v2.1.1 (spec 2.1.1)
- Past rule: an event moves to Past the moment its start time arrives (upcoming = start later than now). There is no "in progress" state any more: the main card is always the next event with `NEXT UP`; the `NOW`, `Just now` and `N min ago` texts and the live-event code are gone. Past is kept forever; moving an event's time into the future brings it back to Home.
- Header of New / Edit Event and New / Edit Tag is fixed with the page background; only the content scrolls under it (the content no longer draws outside the scroll area), and it stays visible when the keyboard is up.
- Notes: main card shows the note under a white 30 % divider, max 2 lines; list cards (Home and Past) get a 4th line (14 pt, 1 line, line breaks read as spaces) and are 110 pt high; cards without a note are unchanged.
- No data change; existing events, tags and reminders carry over. The 2.1 reminder rebuild on launch is unchanged.
- Spec-silent: a past-due event's date line always says `Today` / `Tomorrow` / full date by its start day; only reachable states are upcoming ones, so nothing else needed.
- Sample data now carries the notes from the spec sample.
- Unit tests changed only for the Past rule, main-card choice and relative text. Screenshots regenerated: 01-home, 10-past, 05-new-event.

## v2.1.2 (spec 2.1.2; 2.1.1 was already done)
- Same-time events: when several timed events start in the same minute, the main card is replaced by `NEXT UP · N EVENTS` + black countdown capsule + date line, with side-by-side cards (2 = equal width, 3+ = sideways scroll, 158 pt). Order: start time, then creation time. None of them repeat in All Upcoming. One event still shows the normal main card.
- Anytime events (no date, or date only): `Anytime` section with a count between the main card and All Upcoming; dashed cards (no shadow); first line `No date yet` / `Fri 11 Dec · No time`, then the title, then the note on the third line (not a 4th line). Order: oldest created first. They never remind, never enter the main card, All Upcoming or Past, and are never moved automatically; they are removed only from the edit page. Adding a date and a time makes them timed events. The section is hidden when empty; if nothing timed is upcoming, the Anytime section still shows above `All Upcoming` / `Past ›` and the empty state.
- Form: `No date` / `No time` buttons at the bottom of the panels (close immediately). `No date` also clears the time and greys the time button. While date or time is missing, Reminder shows None and Reminder / Repeat are greyed; the earlier choice is kept in the form and returns once both are set (default `1 hour before` / `1 time` for an event that was saved without them). Saved Anytime events store no reminder. Date panel without a date opens on the current month with nothing highlighted; time panel without a time highlights nothing, an hour tap gives minute 00; a minute tap with no hour uses the hour of the next whole hour.
- Month: date-only events show the red dot and are listed first on their day with `No time`; events with no date are not in the month view.
- Storage (nothing is dropped or renamed): `start` stays a non-optional date. Three new columns with defaults: `hasDate` (true), `hasTime` (true), `createdAt` (epoch). Existing events therefore stay timed events and nothing needs to be rewritten. An event without a date stores `start` = 1970-01-01 and `hasDate` = false. `Migration.run` (every launch) makes sure no date implies no time and that Anytime events store no reminder.
- Reminders: only timed events are scheduled (Anytime = none).
- Tests: Anytime / timed / Past classification, same-time grouping and order, reminder times (Anytime never remind, repeat, 64 cap), migration of events from before (default columns, consistency, idempotence), saving Anytime events.
- Screenshots regenerated by CI: 01-home, 03-month, 11-pick-date, 12-pick-time, 13-same-time, 14-anytime-form (13 uses `-ShowScreen same-time`, which adds the two extra 12:00 events from the spec note; Debug only). 10-past and 05 are unchanged.

## v2.2 (spec 2.2.0)
- Done: every home card has a Done circle (main card 46 white, side-by-side cards 34 white, Anytime tiles 34 grey, All Upcoming 44 grey at the left, replacing the tag icon). Tapping it opens a system alert `Mark as done?` with the event title (long titles cut at 60 characters), `Cancel` / `Done`; it never opens the event. Done sets `doneAt`; the event moves to Past and its remaining reminders are cancelled (reminders are rebuilt from the data, which skips done events).
- Past: every row has a `↩` circle and a system alert `Undo?` / title / `Cancel` / `Undo`. Rows show the start date-time (or `No date`) and a green `✓ Done · Today / Yesterday / N days ago` (by the Done day); others show the start-day text. Order: newest arrival first (Done time, or start time for elapsed events).
- Undo: before the start time → Done cleared, back on Home, reminders rebuilt; No date → back to Anytime; start time already passed (done or not) → becomes `No date`, Done cleared, reminder None (goes to Anytime). Nothing is deleted.
- Edit page: green `Mark as Done` (Past events: black `Undo`) above Delete Event, same alerts. Confirming saves the form first, then applies Done / Undo and closes the page. Disabled while the title is empty. The new-event page has no such button. Done state only changes through Done / Undo (editing never touches it).
- Anytime is now two-column tiles (116 pt, tag-coloured top edge, tag icon, Done circle, 1-line title and note; no date text, no tag pill). Odd counts leave the last cell empty.
- Only two kinds of start: date + time, or No date. `No time` is gone; after `No date` the time button is hidden, Reminder shows None, and Reminder / Repeat are greyed. Picking a date from No date sets the time to the next whole hour; the earlier reminder choice returns. Time panel has no `No time` button.
- Upgrade: events saved in 2.1.x with a date but no time become `No date` (old date dropped, reminder None); everything else is kept; `doneAt` is empty for all old events. Storage: one new optional column (`doneAt`); the `hasTime` column stays but always equals `hasDate`. `Migration.run` is idempotent and never deletes.
- Month: events with a date (done ones too) show as before; No date events are not listed.
- Spec-silent: the alert's Done button uses the system style (not green); in the sample-data screenshots `-ShowScreen past` marks Dentist Visit as done (design 10), `done-confirm` / `undo-confirm` open the alerts after 0.8 s (Debug only). No left swipe, no undo bar.
- Tests: migration (date-only → No date, idempotent, nothing lost), the three homes (timed / Anytime / Past) and their order, Done / Undo rules, reminders cancelled on Done and restored on Undo.
- Screenshots regenerated by CI: 01, 03, 06, 10, 12, 13, 14, 15, 16.

## v2.3 (spec 2.3.0)
- All Upcoming and Past use the date-block list card: white, radius 20, padding 10 (14 on the right), 10 between cards. Left block 58×62 (radius 14) in the tag gradient (no tag: grey gradient) with the start day (23 heavy) and upper-case month (11 bold). Title 16 heavy, 1 line; second line 13; note as a 1-line third line (line breaks read as spaces). The tag pill and the left Done circle are gone; the Done / `↩` circle (34, 2 stroke, tap area 44) is on the right. Height follows the content. Main card, side-by-side cards and Anytime tiles are unchanged.
- Second line: All Upcoming `Mon 08:00 · Tomorrow`; Past `Sat 22:30 · Yesterday`; finished events show only the green `✓ Done · Today`, as in design 10. Spec-silent: when the start is not in the current year the year follows the time (`Mon 08:00 2027 · in 31 days`). A finished No date event shows the tag icon (calendar if no tag) in the block.
- Month bug: the list's ScrollView had `scrollClipDisabled`, so rows drew over the calendar. Removed; the ScrollView now clips at its top edge, below the fixed buttons, month row, calendar and selected-day title. The list has an id per selected day, so choosing another day starts it at the top.
- No data change. Nothing in the store is touched.
- Tests: only the date-block second line (weekday, time, optional year) was added to the existing date tests; the old first-line test for the removed Past line was replaced.
- Screenshots (CI): 01-home, 03-month, 10-past; plus `03-month-busy` (`-ShowScreen month-busy`, Debug only: seven events on 4 Dec, list scrolled to the end after 0.8 s) to show the calendar stays visible.

## v2.4 (spec 2.4.0)
- Tags: 16 colours (`tagPalette`) and 40 icons (`tagIconChoices`) with the spec gradients; the 30 new icons are imported from design/icons/tag as template imagesets (`icon-<name>`). Edit Tag uses 8-column grids (colour circles 38, icon circles 42 / icon 20, black ring on the selected colour). Existing tags keep their colour and icon (all old colours are in the new palette).
- Urgent field: `Event.urgent` (new column, default false → every existing event is not urgent; nothing else in the store changes; no table or column dropped). New / Edit Event has the red `Urgent` switch under Repeat (warning icon from design/icons/urgent.svg), not affected by No date. Spec-silent: the switch uses the system toggle in the Urgent red; the off-state track is the system grey (not exactly `#d6d6dc`).
- Home: the title, date, buttons and the red Urgent card are pinned; the rest scrolls below (the scroll view clips at its top edge; a soft shadow appears under the pinned area once the list has scrolled). One Urgent event = one card (title, status, Done circle 36); several = one card `URGENT · N` with a row each (Done circle 30), three rows high and then scrolling inside the card. Order: overdue (earliest first), future (earliest first), No date (oldest created first). Tap outside the circle → edit page; circle → the usual `Mark as done?` alert.
- An Urgent event that is not done is in none of NEXT UP, side-by-side cards, Anytime, All Upcoming or Past (its start time passing does nothing); only Done moves it to Past. The empty state ignores Urgent events. Month still lists dated Urgent events; No date ones are not shown.
- Status texts: single `Overdue · was Today 09:00` / `Yesterday 21:00` / `Mon 7 Dec 21:00` (year added when not this year); future `Today 21:00 · in 2 h` / `Tomorrow 09:00` / `Wed 9 Dec 09:00`; `No date`. Several: `Overdue`, `Today 21:00`, `Wed 9 Dec`, `No date`. Spec-silent: tomorrow with several is `Tomorrow`.
- Undo of an Urgent event (Past row or edit page): clears Done, keeps Urgent and the start time, back in the pinned card, reminders rebuilt. Non-urgent Undo is unchanged (elapsed → No date). Editing keeps its rule: the edit page saves the form first, so turning Urgent on in the form of an elapsed Past event and then pressing Undo keeps it urgent.
- Reminders: ordinary reminder / repeat rules are unchanged. A timed, not-done Urgent event also asks again at its start time and every 30 minutes after (Reminder None too); only the next 8 are scheduled (ids `<uuid>#u1…#u8`, body `Overdue · 09:00` plus ` · location`). Spec-silent: "from the start time" means the first ask is at the start time itself (or the next 30-minute step if already past); an ask that falls exactly on an ordinary ring is not doubled. They count in the 64 limit. They are topped up at every `sync`: app returning to the foreground, launch, tapping a notification (added a sync there), save, Done, Undo, delete. No date Urgent never remind; Done cancels them all.
- Tests added (few): Urgent order / stays out of Past until Done / status texts; ask-again times (next 8, start in the future, no double ring, no date / done, 64 cap); Urgent Done then Undo keeps Urgent and start, new events are not urgent.
- Screenshots regenerated by CI: 01-home (with Pay IRAS Bill as the only Urgent), 05-new-event, 06-edit-event, 09-edit-tag, 17-urgent-several (`-ShowScreen urgent-several` adds Call Plumber and Submit Visa Form), 18-new-urgent (`-ShowScreen new-urgent`). Debug only.
