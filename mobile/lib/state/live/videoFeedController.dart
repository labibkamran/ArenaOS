// One live video feed: owns the renderer and the WHEP session, reports connecting/live/offline and retries while offline
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../services/live/mediaSession.dart';

enum FeedState { idle, connecting, live, offline }

class VideoFeedController extends ChangeNotifier {
  VideoFeedController(this.whepUrl);

  final Uri whepUrl;
  final RTCVideoRenderer renderer = RTCVideoRenderer();
  MediaSession? _session;
  Timer? _retry;
  FeedState state = FeedState.idle;
  bool _disposed = false;

  Future<void> start() async {
    if (_disposed) return;
    state = FeedState.connecting;
    notifyListeners();
    try {
      if (renderer.textureId == null) await renderer.initialize();
      _session = await MediaSession.play(whepUrl, (stream) {
        renderer.srcObject = stream;
        state = FeedState.live;
        if (!_disposed) notifyListeners();
      });
    } catch (_) {
      state = FeedState.offline;
      if (!_disposed) notifyListeners();
      _retry = Timer(const Duration(seconds: 5), start);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _session?.close();
    renderer.srcObject = null;
    renderer.dispose();
    super.dispose();
  }
}
