// Guest live match state: public score snapshot plus WebSocket score pushes, and the match chat room
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/liveModel.dart';
import '../../services/live/liveService.dart';
import '../shared/errorText.dart';
import 'chatController.dart';
import 'videoFeedController.dart';

class LiveMatchController extends ChangeNotifier {
  Uri get qrImageUrl => _service.qrImageUrl(matchId);

  LiveMatchController(this._service, this.matchId)
    : chat = ChatController(_service);

  final LiveService _service;
  final String matchId;
  final ChatController chat;
  StreamSubscription<Map<String, dynamic>>? _feed;
  LiveScore? score;
  VideoFeedController? video;
  String? error;
  bool loading = true;

  Future<void> load() async {
    try {
      score = await _service.fetchMatch(matchId);
      error = null;
      _feed = _service.watchScore(matchId).listen((update) {
        score = score?.withUpdate(update);
        notifyListeners();
      }, onError: (_) {});
      unawaited(chat.open(score!.chatRoomId ?? 'chat-$matchId'));
      final path = score!.streamPath;
      if (path != null) video = VideoFeedController(_service.whepUrl(path))..start();
    } catch (failure) {
      error = describeError(failure);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _feed?.cancel();
    video?.dispose();
    chat.dispose();
    super.dispose();
  }
}
