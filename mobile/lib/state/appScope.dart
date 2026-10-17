// Dependency scope: builds services once and exposes app-wide controllers and per-screen controller factories
import 'package:flutter/widgets.dart';

import '../services/api/apiClient.dart';
import '../services/auth/authService.dart';
import '../services/auth/tokenStore.dart';
import '../services/club/clubService.dart';
import '../services/league/leagueService.dart';
import '../services/match/matchService.dart';
import '../services/storage/localDatabase.dart';
import '../services/store/storeService.dart';
import '../services/sync/syncService.dart';
import 'auth/authController.dart';
import 'club/clubController.dart';
import 'league/leagueController.dart';
import 'match/matchController.dart';
import 'store/storeController.dart';
import 'sync/syncController.dart';

class AppDependencies {
  AppDependencies._(this._matches, this._clubs, this.auth, this.sync, this.league, this.store);

  final MatchService _matches;
  final ClubService _clubs;
  final AuthController auth;
  final SyncController sync;
  final LeagueController league;
  final StoreController store;

  static Future<AppDependencies> create() async {
    final db = await LocalDatabase.open();
    final tokens = TokenStore();
    final api = ApiClient(db, tokens);
    await api.loadServerUrl();
    final leagues = LeagueService(api);
    return AppDependencies._(
      MatchService(api),
      ClubService(api),
      AuthController(AuthService(api, tokens), leagues, api),
      SyncController(SyncService(api, db)),
      LeagueController(leagues),
      StoreController(StoreService(api)),
    );
  }

  MatchController matchController(String matchId) => MatchController(_matches, sync, matchId);

  ClubController clubController(String clubId) => ClubController(_clubs, sync, clubId);
}

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.deps, required super.child});

  final AppDependencies deps;

  static AppDependencies of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.deps;

  @override
  bool updateShouldNotify(AppScope oldWidget) => oldWidget.deps != deps;
}
