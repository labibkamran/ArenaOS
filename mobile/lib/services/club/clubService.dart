// Club profile and roster squad option requests with cache fallback
import '../../models/clubModel.dart';
import '../api/apiClient.dart';

class ClubService {
  ClubService(this._api);

  final ApiClient _api;

  Future<Loaded<ClubProfile>> fetchClub(String clubId) async {
    final result = await _api.getWithCache('/api/v1/clubs/$clubId');
    return Loaded(ClubProfile.fromJson(result.data), fromCache: result.fromCache);
  }

  Future<RosterOptions> fetchRosterOptions() async {
    final result = await _api.getWithCache('/api/v1/roster/squads');
    return RosterOptions.fromJson(result.data);
  }
}
