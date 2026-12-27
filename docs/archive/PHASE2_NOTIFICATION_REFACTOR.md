# Imtihanani – Phase 2 notification refactor

## Scope
This phase separates the notification pipeline into focused components while preserving the public `NotificationService` API used by the rest of the application.

## Changes
- Added `FcmNotificationReceiver` to own Firebase Messaging stream subscriptions (foreground messages, notification-open events, and token refresh events).
- Added `LocalNotificationPresenter` to own local notification plugin initialization, Android channel/permission setup, display, scheduling, and cancellation.
- Added `NotificationNavigationHandler` to own notification destination navigation and exam lookup/fallback behavior.
- Reduced `NotificationService` to orchestration, Firebase setup, user/topic binding, payload parsing, and scheduling policy.
- Kept `NotificationService.instance`, `init`, `bindUser`, `unbindUser`, `syncTopics`, `syncExamNotifications`, `showNow`, and `routeFromData` intact.
- Kept the existing route parser and its tests.

## Compatibility and behavior preservation
- FCM background handler remains registered with the same entry-point function.
- Foreground notification title/body selection and graded-exam preference marker remain unchanged.
- Notification-open and local-notification-tap payloads still pass through `NotificationRouteParser`.
- Pending navigation remains queued until a user is bound and a navigator is available.
- Topic naming, token registration/unregistration, scheduled notification IDs, titles, bodies, and scheduling policy are unchanged.

## Validation
- Source-level reference checks completed for extracted plugin/stream/navigation responsibilities.
- ZIP integrity checked after packaging.
- Flutter/Dart tests and Android build were not run because the Flutter and Dart SDK executables are not installed in this environment. Do not treat this archive as a verified release build until `flutter analyze`, `flutter test`, and the Android release build pass in a Flutter environment.

## Remaining work
- Add injectable interfaces/fakes around Firebase Messaging, repositories, and navigation for deterministic service-level tests.
- Continue modularizing large screens and review dependency injection across the app.
