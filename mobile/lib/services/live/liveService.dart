// Live endpoints: guest score/co-stream/chat, creator stream key and co-stream hosting, QR scans, media URLs and WebSocket feeds
import 'dart:convert';
import 'dart:io';

import '../../models/liveModel.dart';
import '../api/apiClient.dart';

class LiveService {
  LiveService(this._api);

  final ApiClient _api;

  Future<LiveScore> fetchMatch(String matchId) async =>
      LiveScore.fromJson(await _api.get('/api/v1/guest/matches/$matchId'));

  Future<CostreamSession> fetchCostream(String sessionId) async =>
      CostreamSession.fromJson(
        await _api.get('/api/v1/guest/costream/$sessionId'),
      );

  Future<List<ChatMessage>> fetchChat(String roomId) async {
    final data = await _api.get('/api/v1/chat/$roomId');
    return (data['messages'] as List)
        .map(
          (item) =>
              ChatMessage.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<ChatMessage?> postChat(String roomId, String text) async {
    final data = await _api.post('/api/v1/chat', {
      'chat_room_id': roomId,
      'text': text,
    });
    final message = data['message'];
    return message == null
        ? null
        : ChatMessage.fromJson(Map<String, dynamic>.from(message as Map));
  }

  Future<StreamKeyInfo> streamKey(String action) async => StreamKeyInfo.fromJson(await _api.post('/api/v1/stream/key', {'action': action}));

  Future<CostreamSession> startCostream() async => CostreamSession.fromJson(await _api.post('/api/v1/costream', const {}));

  Future<void> invite(String sessionId, String playerId) => _api.post('/api/v1/costream/$sessionId/invites', {'player_id': playerId});

  Future<void> join(String sessionId, String inviteToken) => _api.post('/api/v1/costream/$sessionId/join', {'invite_token': inviteToken});

  Future<void> moderate(String sessionId, String action, String playerId) =>
      _api.post('/api/v1/costream/$sessionId/moderate', {'action': action, 'player_id': playerId});

  Future<List<PlayerSummary>> players() async {
    final data = await _api.get('/api/v1/guest/players');
    return (data['players'] as List).map((item) => PlayerSummary.fromJson(Map<String, dynamic>.from(item as Map))).toList();
  }

  Future<Map<String, dynamic>> scan(String shortCode) => _api.get('/api/v1/guest/qr/$shortCode');

  Uri whepUrl(String streamPath) => _api.mediaUri(8889, '/$streamPath/whep');

  Uri whipUrl(String streamKey) => _api.mediaUri(8889, '/live/$streamKey/whip');

  Uri qrImageUrl(String entityId) => _api.uri('/audit/v1/qr/$entityId/export.png');

  Future<WebSocket> openPresence(String sessionId) async {
    final token = await _api.readToken();
    return WebSocket.connect(_wsUrl('/ws/costream/$sessionId?token=${Uri.encodeQueryComponent(token ?? '')}').toString());
  }

  Stream<AppNotice> watchNotifications() async* {
    final token = await _api.readToken();
    if (token == null) return;
    yield* _socket('/ws/notifications?token=${Uri.encodeQueryComponent(token)}').map(AppNotice.fromJson).where((notice) => notice != null).cast<AppNotice>();
  }

  Stream<Map<String, dynamic>> watchRoom(String roomId) => _socket('/ws/chat/$roomId');

  Uri _wsUrl(String path) => Uri.parse('${_api.serverUrl.replaceFirst(RegExp('^http'), 'ws')}$path');

  Stream<Map<String, dynamic>> _socket(String path) async* {
    final url = _wsUrl(path);
    final socket = await WebSocket.connect(url.toString());
    try {
      await for (final frame in socket) {
        yield Map<String, dynamic>.from(jsonDecode(frame as String) as Map);
      }
    } finally {
      await socket.close();
    }
  }

  Stream<Map<String, dynamic>> watchScore(String matchId) =>
      _socket('/ws/matches/$matchId')
          .where((event) => event['type'] == 'score');

  Stream<ChatMessage> watchChat(String roomId) =>
      watchRoom(roomId).where((event) => event['type'] == 'chat_message').map(ChatMessage.fromJson);
}
