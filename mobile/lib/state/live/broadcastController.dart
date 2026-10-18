// App-wide creator broadcast (keeps streaming across screens): stream key generate/rotate/revoke, camera preview, WHIP go-live/stop, flip, timer
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../models/liveModel.dart';
import '../../services/live/liveService.dart';
import '../../services/live/mediaSession.dart';
import '../shared/errorText.dart';

enum BroadcastState { idle, starting, live }

class BroadcastController extends ChangeNotifier {
  BroadcastController(this._service);

  final LiveService _service;
  final RTCVideoRenderer preview = RTCVideoRenderer();
  MediaStream? _camera;
  MediaSession? _session;
  Timer? _ticker;
  StreamKeyInfo? key;
  BroadcastState state = BroadcastState.idle;
  Duration elapsed = Duration.zero;
  String? message;
  bool busy = false;
  bool frontCamera = true;

  bool get isLive => state == BroadcastState.live;

  bool _rendererReady = false;

  Future<void> open() async {
    if (!_rendererReady) {
      await preview.initialize();
      _rendererReady = true;
    }
    if (_camera == null) await _startCamera();
    if (key == null) await _keyAction('generate', quiet: true);
  }

  Future<void> release() async {
    if (isLive || state == BroadcastState.starting) return;
    for (final track in _camera?.getTracks() ?? const <MediaStreamTrack>[]) {
      await track.stop();
    }
    await _camera?.dispose();
    _camera = null;
    preview.srcObject = null;
  }

  Future<void> _startCamera() async {
    try {
      _camera = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': {'facingMode': frontCamera ? 'user' : 'environment', 'width': 1280, 'height': 720, 'frameRate': 25},
      });
      preview.srcObject = _camera;
      message = null;
    } catch (_) {
      message = 'Camera or microphone permission was denied. Allow them in Android settings to go live.';
    }
    notifyListeners();
  }

  Future<void> flipCamera() async {
    final video = _camera?.getVideoTracks();
    if (video == null || video.isEmpty) return;
    await Helper.switchCamera(video.first);
    frontCamera = !frontCamera;
    notifyListeners();
  }

  Future<void> _keyAction(String action, {bool quiet = false}) async {
    busy = true;
    notifyListeners();
    try {
      key = await _service.streamKey(action);
      if (!quiet) message = action == 'revoke' ? 'Key revoked. Anyone using it was disconnected.' : 'New key issued. The old key no longer works.';
    } catch (error) {
      message = describeError(error);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> rotateKey() async {
    if (isLive) await stop();
    await _keyAction('rotate');
  }

  Future<void> revokeKey() async {
    if (isLive) await stop();
    await _keyAction('revoke');
  }

  Future<void> goLive() async {
    final camera = _camera;
    if (camera == null || state != BroadcastState.idle) return;
    if (key == null || !key!.isActive) await _keyAction('generate', quiet: true);
    final active = key;
    if (active == null || !active.isActive) return;
    state = BroadcastState.starting;
    message = null;
    notifyListeners();
    try {
      _session = await MediaSession.publish(_service.whipUrl(active.streamKey), camera, onFailed: _mediaFailed);
      state = BroadcastState.live;
      elapsed = Duration.zero;
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        elapsed += const Duration(seconds: 1);
        notifyListeners();
      });
    } on MediaUnavailable catch (error) {
      state = BroadcastState.idle;
      message = error.statusCode == 409 || error.statusCode == 401 || error.statusCode == 400
          ? 'The media server rejected this stream key. Rotate the key and try again.'
          : 'Could not reach the media server (${error.statusCode}). Check the server address.';
    } catch (_) {
      state = BroadcastState.idle;
      message = 'Could not reach the media server. Check you are on the same network as the server.';
    }
    notifyListeners();
  }

  Future<void> _mediaFailed() async {
    if (state == BroadcastState.idle) return;
    await stop();
    message = 'The server accepted the stream but video could not flow. Connect this phone to the same Wi-Fi as the server (not as its hotspot) and try again, or stream with OBS using the key below.';
    notifyListeners();
  }

  Future<void> stop() async {
    _ticker?.cancel();
    await _session?.close();
    _session = null;
    state = BroadcastState.idle;
    message = 'Broadcast ended. The recording is being saved to your replays.';
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _session?.close();
    for (final track in _camera?.getTracks() ?? const <MediaStreamTrack>[]) {
      track.stop();
    }
    _camera?.dispose();
    preview.srcObject = null;
    preview.dispose();
    super.dispose();
  }
}
