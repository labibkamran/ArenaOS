// Co-stream state: live session updates, host presence (disconnect hands hosting over), host invite/mute/spotlight/kick, unified chat
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../models/liveModel.dart';
import '../../services/live/liveService.dart';
import '../shared/errorText.dart';
import 'chatController.dart';
import 'videoFeedController.dart';

class CostreamController extends ChangeNotifier {
  CostreamController(this._service, this.sessionId) : chat = ChatController(_service);

  final LiveService _service;
  final String sessionId;
  final ChatController chat;
  StreamSubscription<Map<String, dynamic>>? _updates;
  WebSocket? _presence;
  CostreamSession? session;
  List<PlayerSummary> players = const [];
  final Map<String, VideoFeedController> feeds = {};
  final Map<String, String> _feedPaths = {};
  String? error;
  String? notice;
  String? busyAction;
  bool loading = true;

  bool isHost(String? playerId) => playerId != null && session?.activeHost == playerId;

  bool isOnAir(String? playerId) => playerId != null && (session?.participants.contains(playerId) ?? false);

  Future<void> load({String? playerId}) async {
    loading = true;
    notifyListeners();
    try {
      session = await _service.fetchCostream(sessionId);
      _syncFeeds();
      error = null;
    } catch (failure) {
      error = describeError(failure);
    } finally {
      loading = false;
      notifyListeners();
    }
    if (chat.roomId == null) {
      final room = session?.chatRoomId ?? 'chat-$sessionId';
      unawaited(chat.open(room));
      _updates = _service.watchRoom(room).where((event) => event['type'] == 'costream_update').listen((_) => refresh(), onError: (_) {});
    }
    if (isOnAir(playerId) && _presence == null) unawaited(_goOnAir());
    if (isHost(playerId) && players.isEmpty) unawaited(loadPlayers());
  }

  Future<void> refresh() async {
    try {
      session = await _service.fetchCostream(sessionId);
      _syncFeeds();
      notifyListeners();
      if (players.isEmpty && session?.activeHost != null) unawaited(loadPlayers());
    } catch (_) {}
  }

  void _syncFeeds() {
    final streams = session?.participantStreams ?? const <String, String>{};
    for (final playerId in feeds.keys.toList()) {
      if (streams[playerId] != _feedPaths[playerId]) {
        feeds.remove(playerId)?.dispose();
        _feedPaths.remove(playerId);
      }
    }
    for (final entry in streams.entries) {
      if (feeds.containsKey(entry.key)) continue;
      feeds[entry.key] = VideoFeedController(_service.whepUrl(entry.value))..start();
      _feedPaths[entry.key] = entry.value;
    }
  }

  Future<void> _goOnAir() async {
    try {
      _presence = await _service.openPresence(sessionId);
      _presence!.listen((_) {}, onDone: () => _presence = null, onError: (_) => _presence = null);
    } catch (_) {}
  }

  bool playersFailed = false;

  Future<void> loadPlayers() async {
    try {
      players = await _service.players();
      playersFailed = false;
    } catch (_) {
      playersFailed = true;
    }
    notifyListeners();
  }

  List<PlayerSummary> get invitable => players.where((player) => !(session?.participants.contains(player.playerId) ?? true)).toList();

  Future<void> _run(String label, Future<void> Function() action, String success) async {
    busyAction = label;
    notice = null;
    notifyListeners();
    try {
      await action();
      notice = success;
      await refresh();
    } catch (failure) {
      notice = describeError(failure);
    } finally {
      busyAction = null;
      notifyListeners();
    }
  }

  Future<void> invite(PlayerSummary player) => _run('invite', () => _service.invite(sessionId, player.playerId), 'Invite sent to ${player.name}.');

  Future<void> moderate(String action, String playerId) => _run('$action:$playerId', () => _service.moderate(sessionId, action, playerId), switch (action) {
        'mute' => 'Muted $playerId.',
        'unmute' => 'Unmuted $playerId.',
        'spotlight' => '$playerId is in the spotlight.',
        _ => '$playerId was removed from the stream.',
      });

  Future<void> leave() async {
    await _presence?.close();
    _presence = null;
  }

  @override
  void dispose() {
    _updates?.cancel();
    _presence?.close();
    for (final feed in feeds.values) {
      feed.dispose();
    }
    chat.dispose();
    super.dispose();
  }
}
