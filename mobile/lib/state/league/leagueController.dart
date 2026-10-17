// Selected league owner: fixtures and standings with loading, cached and error states
import 'package:flutter/foundation.dart';

import '../../models/matchModel.dart';
import '../../models/standingsModel.dart';
import '../../services/league/leagueService.dart';
import '../shared/errorText.dart';

class LeagueController extends ChangeNotifier {
  LeagueController(this._leagues);

  final LeagueService _leagues;

  String? leagueId;
  List<MatchSummary> fixtures = [];
  Standings? standings;
  bool isLoading = false;
  bool fromCache = false;
  String? errorMessage;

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
