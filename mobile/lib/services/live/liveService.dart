// Guest-readable live endpoints: match score, co-stream session, room chat history/posting and WebSocket feeds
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

  Stream<Map<String, dynamic>> _socket(String path) async* {
    final url = _api
        .uri(path)
        .replace(scheme: _api.serverUrl.startsWith('https') ? 'wss' : 'ws');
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
      _socket('/ws/chat/$roomId')
          .where((event) => event['type'] == 'chat_message')
          .map(ChatMessage.fromJson);
}
