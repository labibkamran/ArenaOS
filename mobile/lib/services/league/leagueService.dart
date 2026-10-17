// Home, fixtures and standings requests with offline cache fallback
import '../../models/homeModel.dart';
import '../../models/matchModel.dart';
import '../../models/standingsModel.dart';
import '../api/apiClient.dart';

class LeagueService {
  LeagueService(this._api);

  final ApiClient _api;

  Future<Loaded<HomeData>> fetchHome() async {
    final result = await _api.getWithCache('/api/v1/home');
    return Loaded(HomeData.fromJson(result.data), fromCache: result.fromCache);
  }

  Future<Loaded<List<MatchSummary>>> fetchFixtures(String leagueId) async {
    final result = await _api.getWithCache('/api/v1/leagues/$leagueId/fixtures');
    final fixtures = [for (final item in result.data['fixtures'] as List) MatchSummary.fromJson(item as Map<String, dynamic>)];
    return Loaded(fixtures, fromCache: result.fromCache);
  }

  Future<Loaded<Standings>> fetchStandings(String leagueId) async {
    final result = await _api.getWithCache('/api/v1/leagues/$leagueId/standings');
    return Loaded(Standings.fromJson(result.data), fromCache: result.fromCache);
  }
}
