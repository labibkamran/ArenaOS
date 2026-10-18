// App-wide real-time notices for the signed-in user (order status, co-stream invites) over /ws/notifications, with reconnect
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/liveModel.dart';
import '../../services/live/liveService.dart';
import '../shared/errorText.dart';

class NotificationController extends ChangeNotifier {
  NotificationController(this._service);

  final LiveService _service;
  final _notices = StreamController<AppNotice>.broadcast();
  StreamSubscription<AppNotice>? _feed;
  Timer? _retry;
  bool _active = false;

  Stream<AppNotice> get notices => _notices.stream;

  void connect() {
    if (_active) return;
    _active = true;
    _listen();
  }

  void _listen() {
    _feed?.cancel();
    _feed = _service.watchNotifications().listen(_notices.add, onError: (_) => _scheduleRetry(), onDone: _scheduleRetry);
  }

  void _scheduleRetry() {
    if (!_active) return;
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 3), _listen);
  }

  void disconnect() {
    _active = false;
    _retry?.cancel();
    _feed?.cancel();
    _feed = null;
  }

  Future<String?> acceptInvite(AppNotice notice) async {
    try {
      await _service.join(notice.sessionId!, notice.inviteToken!);
      return null;
    } catch (error) {
      return describeError(error);
    }
  }

  @override
  void dispose() {
    disconnect();
    _notices.close();
    super.dispose();
  }
}
