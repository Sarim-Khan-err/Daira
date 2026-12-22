# Daira

A social habit-building app. Take on daily challenges, keep your streak alive and do it alongside friends. Built with Flutter and Firebase.

## Features

- **Challenges:** create your own with daily tasks, or join a public one by category
- **Streaks:** check off each day and track your progress
- **Group challenges:** invite friends and accept invites
- **Feed:** share activity, like and comment
- **Discover:** search for people and challenges, and follow others
- **Leaderboard and notifications**
- **Moderation:** a keyword filter, reporting, and helpline details when a comment suggests self-harm

## Tech

| Part | Used |
|---|---|
| App | Flutter, Dart |
| State | Riverpod |
| Backend | Firebase Authentication, Cloud Firestore |
| Access control | [Firestore security rules](firestore.rules) |

## Run it

You need Flutter 3.19 or newer and your own Firebase project with email/password sign-in and Firestore turned on.

```bash
git clone https://github.com/Sarim-Khan-err/Daira.git
cd Daira
flutter pub get
flutterfire configure     # connect your own Firebase project
flutter run
```

Before using it, paste [`firestore.rules`](firestore.rules) into Firestore Database > Rules in the Firebase console and publish them.

## Project layout

```
lib/
├── models/       data classes
├── providers/    Riverpod providers
├── screens/      auth, onboarding, feed, challenges, discover, profile, ...
├── services/     Firebase access and moderation
└── widgets/      shared UI
```

## Status

Prototype. The AI features (task suggestions and post review) call the Anthropic API without a key, so they do not work yet. They need a small server that keeps the key out of the app.
