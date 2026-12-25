
# Hifz vrt 🌸

*Svaki dan, malo po malo.*

**Hifz vrt** ("Hifz garden") is an iOS app for keeping memorized Qur'an (hifz) fresh through regular revision (*murāja'a*). Your 30 juz are a garden. Every surah you know is a flower. Revise on time and the garden blooms. Fall behind and it wilts.

This is a native **SwiftUI** port of the original single-file web prototype (`hifz.html`). The interface is in Bosnian and English, switchable in Settings (and on the first screen).

### Languages
All interface text goes through `tr("bosanski", "English")` (`Data/DayMath.swift`); dates and plural forms through `BS`, surah names through `Quran.name` (English transliterations in `Quran.namesEN`). The choice lives in `Store.language` (UserDefaults `hifz-vrt-lang`): existing users stay on Bosnian, new installs follow the phone (Bosnian for bs/hr/sr, otherwise English). Switching rebuilds every screen and reschedules the notifications in the new language.

## Features

| Tab | What it does |
| --- | --- |
| **Danas** (Today) | Animated seasonal landscape with your flower. The flower grows with memorized pages and wilts when revision falls behind. Also shows a reminder card, stats (surahs known, streak, days per full cycle) and today's revision list. Each surah is rated *čvrsto* / *greške* / *slabo*. **Dodaj obnovu** adds your own tasks (a whole surah, an ayah range or a page range) for today, tomorrow or any date; they carry a *moje* badge and can be long-pressed to delete. |
| **Vrt** (Garden) | 30 juz shown as flowers (seed, bud, bloom, fading, wilted). Tap a juz to set each surah to *Ne / Učim / Znam*. For surahs you're still learning, enter the ayah you know up to. You can also add per-surah mistake notes or mark a whole juz at once. |
| **Podsjetnik** (Plan) | A 7-day forecast of what comes up each day (your own tasks marked *moje* next to the day), plus a 4-week consistency calendar. |
| **Više** (Settings) | Daily budget in pages, surahs or ayahs. Revision order (one juz after another, or one surah from each known juz in turn) with a live preview of the next 3 days. Notification times, flower theme, name, time zone, light/dark mode, backup and restore, and a full reset. |

### The automatic scheduler
`HifzVrt/Model/Engine.swift` holds the scheduler, a direct port of the web logic:

- **Cycle length** = everything memorized ÷ daily budget (in the selected unit).
- A surah rated **čvrsto** returns after a full cycle. **greške** returns after 55% of a cycle and **slabo** after 30%.
- Surahs learned in the **last 30 days** come back every 1–3 days.
- Each day is filled with the most overdue surahs first (weakest first when tied), up to the budget. Surahs bigger than the budget are **split into parts**.
- **Revision order** (`AppState.order`): *sequential* keeps mushaf order; *mixed* interleaves surahs across juz within each due-day group, while overdue and weak surahs still come first. New installs default to mixed; older data and backups keep sequential.
- **Own tasks** (`AppState.custom`, keyed by day) take their share of the daily budget first, so the automatic plan shrinks and the day stays the same size. A task covering the whole surah counts as a real revision; a part goes into the log (streak), and only a *slabo* rating brings the surah back sooner. Re-planning during the day keeps what was already rated.

### Living scene
- The **season** comes from the date. There are 12 phases, from "first snow" through "full bloom" to "late autumn", and the southern hemisphere is flipped.
- The **time of day** uses real sunrise and sunset times calculated for the chosen city.
- Five **flower themes** (sakura, rose, tulip, lavender, sunflower) recolor the whole app.

### Notifications
Real local notifications (`UserNotifications`), scheduled 7 days ahead and rebuilt whenever anything changes:
- **Morning**: today's plan, at the time you choose.
- **Late**: sent at 13:00 if any surah is overdue.
- **Evening**: only if today's revision isn't finished.

The settings screen can also send a sample of each notification.

## Requirements

- Xcode 15 or newer
- iOS 17 or newer, iPhone only
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) is recommended for generating the Xcode project

## Getting started

```bash
brew install xcodegen      # once
xcodegen generate          # creates HifzVrt.xcodeproj from project.yml
open HifzVrt.xcodeproj
```

In Xcode, select the **HifzVrt** target, go to **Signing & Capabilities**, choose your Team (and change the bundle id `com.hifzvrt.app` if needed), then run it on a simulator or device.

**Without XcodeGen:** create a new iOS App project in Xcode (SwiftUI, iOS 17), delete the generated `ContentView.swift` and `*App.swift`, and drag the contents of `HifzVrt/` into the project. Set the display name to "Hifz vrt".

## Project structure

```
project.yml                  XcodeGen spec (target, Info.plist keys)
HifzVrt/
  App/HifzVrtApp.swift       @main entry, root TabView, splash, onboarding & intro presentation
  Data/
    Quran.swift              surah names, ayah counts, start pages, juz boundaries
    DayMath.swift            "yyyy-MM-dd" day arithmetic + Bosnian plurals/dates
  Model/
    Models.swift             AppState (backup-compatible JSON), SurahState, PlanItem, units
    Engine.swift             revision scheduler
    Store.swift              ObservableObject: persistence, actions, derived values, notifications
  Theme/Theme.swift          flower palettes, colors, shared styles
  Drawing/
    FlowerArt.swift          the five flower heads + small garden icons (Canvas)
    PlantView.swift          the big living flower on "Danas"
    Season.swift             seasonal phases, sunrise/sunset, time of day, city list
    Landscape.swift          sky/mountains/trees/snow scene + falling particles
  Views/                     TodayView, GardenView (+ juz sheet), PlanView, SettingsView,
                             OnboardingView (+ intro, splash, petal rain)
  Services/                  NotificationService, share sheet wrapper
  Resources/Assets.xcassets  AppIcon (empty, add a 1024×1024 PNG), accent & launch colors
```

## Data & backups

- Progress is stored on the phone in `Application Support/hifz-state.json`. Profile and theme are stored in `UserDefaults`. Nothing leaves the device.
- **Sačuvaj kopiju** exports a JSON file through the share sheet (Files, AirDrop, Mail…). **Vrati iz kopije** restores one.
- The backup format matches the web version's (`v: 2`), so a backup exported from the browser prototype can be restored in the iOS app and vice versa. Older `v: 1` web data isn't supported.

## Differences from the web prototype

- **Fonts:** system fonts replace Cormorant Garamond, Mulish and Amiri. The serif design stands in for the headings. You can bundle the Google Fonts and swap them in `Font.serif` in `Theme.swift`.
- **Tour:** a paged intro replaces the interactive spotlight tour.
- **Notifications:** the web version could only preview them. The app sends real local notifications.
- **Dropdowns and wheels:** native iOS pickers replace the custom time-zone drawer and time wheel.
- **Theme:** "Kao telefon" (follow the system) is added as a third theme option.

## Status

The app was written on Windows without Xcode, so it hasn't been compiled or run yet. Expect a few small compile fixes on the first build in Xcode. The app icon is still a placeholder.
