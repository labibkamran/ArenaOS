// Co-stream viewer state: session layout, active host and participants, plus the unified chat room
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/liveModel.dart';
import '../../services/live/liveService.dart';
import '../shared/errorText.dart';
import 'chatController.dart';

class CostreamController extends ChangeNotifier {
  CostreamController(this._service, this.sessionId)
    : chat = ChatController(_service);

  final LiveService _service;
  final String sessionId;
  final ChatController chat;
  CostreamSession? session;
  String? error;
  bool loading = true;

  Future<void> load() async {
    loading = true;
    notifyListeners();
    try {
      session = await _service.fetchCostream(sessionId);
      error = null;
    } catch (failure) {
      error = describeError(failure);
    } finally {
      loading = false;
      notifyListeners();
    }
    if (chat.roomId == null) {
      unawaited(chat.open(session?.chatRoomId ?? 'chat-$sessionId'));
    }
  }

  @override
  void dispose() {
    chat.dispose();
    super.dispose();
  }
}
