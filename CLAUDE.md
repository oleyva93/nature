# Nature

SwiftUI app (iOS and macOS, plus a widget extension) for learning Mexican history and culture.

## Language rule

- **Code is always in English**: types, functions, variables, enum cases, comments, log messages, file names, folder names and asset names.
- **The app is always in Spanish**: every text the user sees or hears, including accessibility labels, notifications, widgets, Live Activities and the question bank content.
- If you find Spanish in code, rename it, except for the stored values below.

## Stored values: never rename

Some strings stay in Spanish because they are already saved on devices or in Clerk. Changing one loses user data. Rename the Swift symbol if needed, but keep the stored value.

| What | Where |
| --- | --- |
| Progress JSON keys (`"racha"`, `"niveles"`…) | `StudyProgress.CodingKeys` |
| Short JSON keys (`f`, `r`, `s`, `p`, `t`, `m`) | `Exam`, `Lesson` |
| SwiftData class `ProgresoLocal` and its `originalName`s; use the alias `LocalProgress` | `LocalProgress.swift` |
| UserDefaults keys (`"avisosActivos"`…, `"ultimoUsuario"`) and the `"invitado"` user | `NotificationSettings`, `ProgressStore` |
| Notification identifiers and `userInfo` keys | `NotificationScheduler` |
| Case, city, place, clue and suspect ids (in English, but saved in games), and the order of a case's `stops` and of a testimony's `versions` | `nature/Detective/**/*.json` |
| Fact ids in the spaced-review memory: destination clue ids and `question-N` | `FactMemory`, `DetectiveCase.facts` |
| Widget `kind` (`"PreguntaWidget"`) | `NatureWidgets.swift` |

- Question numbers (`n`) and step ids are stored too: never reorder or reuse them. Add new questions at the end of `questions.json` and new steps at the end of their route.
- New `StudyProgress` fields need a `CodingKeys` case and `decodeIfPresent` with a default.

## Structure

- `Shared/`: code and question bank used by both the app and the widgets
- `natureWidgets/`: question widget and streak Live Activity
- `nature/Screens/`: main screens
- `nature/Games/`: the Games screen, with the detective cases grouped by stage of history, and the shared quiz options view
- `nature/Detective/`: detective game. Cities, suspects and photo credits are shared JSON files; each case is a JSON file in `Cases/`, listed in `CaseLibrary` and in a stage of `GameStage.all`. A testimony can have `versions` that teach other facts; FSRS (`CaseMemory.swift`) picks one per game, the facts about to be forgotten first. Photos live in `Assets.xcassets/Detective` and every one needs an entry in `photos.json`
- `nature/Routes/`: learning routes and lessons
- `nature/Progress/`: progress model, local storage and Clerk sync
- `nature/Notifications/`: local notifications and Live Activity scheduling
- `nature/Design/`: reusable UI components
- `natureTests/`: unit tests, including a validator that plays every detective case
- `docs/detective/`: game design (`season-1-plan.md`), old script and technical plan

Xcode uses synchronized folders: files added to these folders join the target without editing `project.pbxproj`.

## Build

Check both platforms, since some code is platform-specific:

```bash
xcodebuild -project nature.xcodeproj -scheme nature -destination 'generic/platform=iOS Simulator' build
xcodebuild -project nature.xcodeproj -scheme nature -destination 'generic/platform=macOS' build
```

Run the tests after editing a case:

```bash
xcodebuild -project nature.xcodeproj -scheme nature -destination 'platform=iOS Simulator,name=iPhone 17,OS=27.0' test
```
