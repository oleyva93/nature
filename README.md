<div align="center">

<img src="nature/Assets.xcassets/AppIcon.appiconset/mac-256.png" width="128" alt="Nature app icon: a sun rising behind a Mexican pyramid">

# Nature

**Learn Mexico by playing.**

A quiz app about Mexican history, geography and culture for iPhone, iPad and Mac, built with SwiftUI.

</div>

<p align="center">
  <img src="docs/images/login.png" width="31%" alt="Sign-in screen with Sol, the sun mascot, rising behind a striped pyramid">
  <img src="docs/images/home.png" width="31%" alt="Home screen with a learning route drawn as a metro line">
  <img src="docs/images/lesson.png" width="31%" alt="Lesson screen after a correct answer">
</p>

## About

Nature turns Mexican history and culture into short daily lessons. It has **650 questions** across **18 topics**, from pre-Hispanic Mexico to film, food and sports. Sol, a little sun, follows your progress along the way.

The app's interface and questions are in Spanish.

## Features

### Learning routes

Inspired by the Mexico City Metro, each of the **16 routes** is a colored line with stations that unlock in order.

- Missed questions come back at the end of the lesson until you get them right.
- Each route ends with a general review built from your own mistakes.
- You can leave a lesson halfway and pick it up later.
- Daily streaks and XP keep you going.

### Reels, exams and games

<p align="center">
  <img src="docs/images/reels.png" width="31%" alt="Reels screen with a full-screen question and topic filters">
  <img src="docs/images/exam.png" width="31%" alt="Exam screen with recent scores and exam history">
  <img src="docs/images/games.png" width="31%" alt="Games screen with the two game modes">
</p>

| Mode | How it works |
| --- | --- |
| **Reels** | Swipe through full-screen questions, filtered by topic. What you still need to learn comes first. |
| **Exam** (*Examen*) | 10 random questions, 8 to pass. Answers are revealed at the end, and past exams are saved for review. |
| **Time trial** (*Contrarreloj*) | True or false: answer as many as you can in 60 seconds. |
| **Survival** (*Supervivencia*) | You have 3 lives. See how far you can go. |

### Beyond the app

- **Widget:** a new question and its answer every 3 minutes, on the Home Screen, Lock Screen or Mac desktop.
- **Notifications:** questions at the interval and hours you choose. Mark them as known or to review without opening the app.
- **Live Activity:** on iPhone, a countdown to midnight when your streak is about to end.
- **Sync:** progress is saved on the device, so you can study offline, and syncs across devices through your account.

## Built with

- **SwiftUI** for the iOS and macOS interface
- **SwiftData** for local progress
- **WidgetKit** and **ActivityKit** for widgets and Live Activities
- **[Clerk](https://clerk.com)** for sign-in (Google, Apple, X or email) and progress sync

## Getting started

You need **Xcode 27** and a device or simulator running **iOS 27**, or a Mac running **macOS 27**.

1. Clone the repository and open the project:

   ```bash
   git clone https://github.com/oleyva93/nature.git
   cd nature
   open nature.xcodeproj
   ```

2. In [`ClerkConfig.swift`](nature/ClerkConfig.swift), set the Publishable Key of your own Clerk app. To try Nature without accounts, leave it empty (`""`): progress then stays on the device.
3. To run on a physical device, choose your team and a unique bundle identifier for both targets under **Signing & Capabilities**.
4. Select the `nature` scheme and run.

> [!IMPORTANT]
> Only the Publishable Key belongs in the app. Never add Clerk's Secret Key (`sk_…`) to the code.

## Project structure

```text
Shared/            Question bank and code used by the app and the widgets
natureWidgets/     Question widget and streak Live Activity
nature/
├── Screens/       Main screens
├── Games/         Game modes and quiz options
├── Routes/        Learning routes and lessons
├── Progress/      Progress model, local storage and sync
├── Notifications/ Local notifications and Live Activity scheduling
└── Design/        Reusable UI components
```

The code is written in English and the interface in Spanish. Read [CLAUDE.md](CLAUDE.md) before renaming anything: some stored keys must never change, or users would lose their progress.
