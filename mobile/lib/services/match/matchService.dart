// Match detail request with cache fallback and the server-sent-events live score stream
import 'dart:convert';

import '../../models/matchModel.dart';
import '../api/apiClient.dart';

class MatchService {
  MatchService(this._api);

  final ApiClient _api;

  Future<Loaded<MatchDetail>> fetchMatch(String matchId) async {
    final result = await _api.getWithCache('/api/v1/matches/$matchId');
    return Loaded(MatchDetail.fromJson(result.data), fromCache: result.fromCache);
  }

  Stream<MatchDetail> watchMatch(String matchId) async* {
    final response = await _api.openStream('/api/v1/matches/$matchId/stream');
    if (response.statusCode != 200) throw ApiException(code: 'STREAM_FAILED', message: 'Live updates are unavailable.', statusCode: response.statusCode);
    final lines = response.stream.transform(utf8.decoder).transform(const LineSplitter());
    await for (final line in lines) {
      if (!line.startsWith('data: ')) continue;
      final json = jsonDecode(line.substring(6)) as Map<String, dynamic>;
      yield MatchDetail.fromJson(json);
    }
  }
}
