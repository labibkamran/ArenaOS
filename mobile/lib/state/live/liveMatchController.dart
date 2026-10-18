// Guest live match state: public score snapshot plus WebSocket score pushes, and the match chat room
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/liveModel.dart';
import '../../services/live/liveService.dart';
import '../shared/errorText.dart';
import 'chatController.dart';

class LiveMatchController extends ChangeNotifier {
  LiveMatchController(this._service, this.matchId)
    : chat = ChatController(_service);

  final LiveService _service;
  final String matchId;
  final ChatController chat;
  StreamSubscription<Map<String, dynamic>>? _feed;
  LiveScore? score;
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
    chat.dispose();
    super.dispose();
  }
}
