# ArenaOS mobile app (Flutter, Android)

The ArenaOS app for organizers, club managers, players and viewers. It covers fixtures, live match detail, standings, club profiles, the store, roster management, scoring entry and the creator studio (go live, co-stream, QR scanner). It works offline using a SQLite cache and a persistent sync queue.

- Run: `flutter run`
- Release build: `flutter build apk --release` (the prebuilt APK is in `release/app-release.apk`)
- Server address: tap the gear icon on the sign-in screen (emulator `http://10.0.2.2:8080`, phone `http://<laptop LAN IP>:8080`)
- Layout: `lib/screens` (UI), `lib/state` (ChangeNotifier controllers), `lib/services` (API, storage, sync, live, deep links), `lib/components`, `lib/theme`

See the [root README](../README.md) and [ADR-007](../ADR.md) for the architecture.
