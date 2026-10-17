// Selected league owner: fixtures and standings with loading, cached and error states
import 'package:flutter/foundation.dart';

import '../../models/matchModel.dart';
import '../../models/standingsModel.dart';
import '../../services/league/leagueService.dart';
import '../shared/errorText.dart';

enum FixtureFilter { all, live, upcoming, results }

class LeagueController extends ChangeNotifier {
  LeagueController(this._leagues);

  final LeagueService _leagues;

  String? leagueId;
  List<MatchSummary> fixtures = [];
  Standings? standings;
  bool isLoading = false;
  bool fromCache = false;
  String? errorMessage;

  FixtureFilter filter = FixtureFilter.all;

  void setFilter(FixtureFilter value) {
    filter = value;
    notifyListeners();
  }

  bool standingsClubOnly = false;

  void setStandingsClubOnly(bool value) {
    standingsClubOnly = value;
    notifyListeners();
  }

  String query = '';

  void setQuery(String value) {
    query = value.trim().toLowerCase();
    notifyListeners();
  }

  List<MatchSummary> get visibleFixtures => fixtures
      .where((match) => query.isEmpty || '${match.home.name} ${match.away.name} ${match.venue ?? ''}'.toLowerCase().contains(query))
      .where(
        (match) => switch (filter) {
          FixtureFilter.all => true,
          FixtureFilter.live => match.isLive,
          FixtureFilter.upcoming => match.isUpcoming || match.status == 'postponed',
          FixtureFilter.results => match.status == 'completed',
        },
      )
      .toList();

  List<MatchSummary> get liveMatches => fixtures.where((match) => match.isLive).toList();

  int get playedCount => fixtures.where((match) => match.status == 'completed').length;

  int get upcomingCount => fixtures.where((match) => match.isUpcoming).length;

  num get totalScored => fixtures
      .where((match) => !match.isUpcoming)
      .fold<num>(0, (sum, match) => sum + match.home.score + match.away.score);

  MatchSummary? get nextMatch {
    final upcoming = fixtures.where((match) => match.isUpcoming && match.scheduledAt != null).toList()
      ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    return upcoming.isEmpty ? null : upcoming.first;
  }

  Future<void> select(String id) async {
    leagueId = id;
    await refresh();
  }

  Future<void> refresh() async {
    final id = leagueId;
    if (id == null) return;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final loadedFixtures = await _leagues.fetchFixtures(id);
      final loadedStandings = await _leagues.fetchStandings(id);
      fixtures = loadedFixtures.value;
      standings = loadedStandings.value;
      fromCache = loadedFixtures.fromCache || loadedStandings.fromCache;
    } catch (error) {
      errorMessage = describeError(error);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
