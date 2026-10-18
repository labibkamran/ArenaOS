// Room chat state: history, live WebSocket feed with de-duplication, and moderated posting for signed-in members
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/liveModel.dart';
import '../../services/live/liveService.dart';
import '../shared/errorText.dart';

class ChatController extends ChangeNotifier {
  ChatController(this._service);

  final LiveService _service;
  final List<ChatMessage> messages = [];
  final Set<String> _seen = {};
  StreamSubscription<ChatMessage>? _feed;
  String? roomId;
  bool sending = false;
  String? notice;

  Future<void> open(String room) async {
    roomId = room;
    try {
      for (final message in await _service.fetchChat(room)) {
        _add(message);
      }
    } catch (_) {}
    _feed = _service.watchChat(room).listen(_add, onError: (_) {});
    notifyListeners();
  }

  void _add(ChatMessage message) {
    if (!_seen.add(message.messageId)) return;
    messages.add(message);
    notifyListeners();
  }

  Future<bool> send(String text) async {
    final room = roomId;
    if (room == null || text.trim().isEmpty || sending) return false;
    sending = true;
    notice = null;
    notifyListeners();
    try {
      final message = await _service.postChat(room, text.trim());
      if (message == null) {
        notice = 'Your message was blocked by chat moderation (flooding).';
      } else {
        _add(message);
      }
      return message != null;
    } catch (error) {
      notice = describeError(error);
      return false;
    } finally {
      sending = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _feed?.cancel();
    super.dispose();
  }
}
