// WebRTC sessions against MediaMTX: WHIP publish (H264 preferred so HLS/recording work) and WHEP playback, non-trickle ICE
import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;

class MediaUnavailable implements Exception {
  const MediaUnavailable(this.statusCode);

  final int statusCode;
}

class MediaSession {
  MediaSession._(this._pc);

  final RTCPeerConnection _pc;
  Uri? _resource;

  static Future<RTCPeerConnection> _connection() => createPeerConnection({'sdpSemantics': 'unified-plan', 'iceServers': <Map<String, dynamic>>[]});

  static Future<MediaSession> play(Uri whepUrl, void Function(MediaStream stream) onStream) async {
    final pc = await _connection();
    final session = MediaSession._(pc);
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) onStream(event.streams.first);
    };
    for (final kind in [RTCRtpMediaType.RTCRtpMediaTypeVideo, RTCRtpMediaType.RTCRtpMediaTypeAudio]) {
      await pc.addTransceiver(kind: kind, init: RTCRtpTransceiverInit(direction: TransceiverDirection.RecvOnly));
    }
    await session._negotiate(whepUrl);
    return session;
  }

  static Future<MediaSession> publish(Uri whipUrl, MediaStream stream, {void Function()? onFailed}) async {
    final pc = await _connection();
    final session = MediaSession._(pc);
    pc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) onFailed?.call();
    };
    final tracks = [...stream.getVideoTracks().take(1), ...stream.getAudioTracks().take(1)];
    for (final track in tracks) {
      await pc.addTrack(track, stream);
    }
    for (final transceiver in await pc.getTransceivers()) {
      if (transceiver.sender.track?.kind == 'video') await _preferH264(transceiver);
    }
    await session._negotiate(whipUrl);
    return session;
  }

  static Future<void> _preferH264(RTCRtpTransceiver transceiver) async {
    try {
      final codecs = (await getRtpSenderCapabilities('video')).codecs ?? const <RTCRtpCodecCapability>[];
      final h264 = codecs.where((codec) => codec.mimeType.toLowerCase() == 'video/h264').toList();
      if (h264.isNotEmpty) await transceiver.setCodecPreferences([...h264, ...codecs.where((codec) => !h264.contains(codec))]);
    } catch (_) {}
  }

  Future<void> _negotiate(Uri url) async {
    final gathered = Completer<void>();
    _pc.onIceGatheringState = (state) {
      if (state == RTCIceGatheringState.RTCIceGatheringStateComplete && !gathered.isCompleted) gathered.complete();
    };
    await _pc.setLocalDescription(await _pc.createOffer());
    await gathered.future.timeout(const Duration(seconds: 2), onTimeout: () {});
    final offer = await _pc.getLocalDescription();
    final response = await http.post(url, headers: {'Content-Type': 'application/sdp'}, body: offer!.sdp).timeout(const Duration(seconds: 8));
    if (response.statusCode != 201) {
      await _pc.close();
      throw MediaUnavailable(response.statusCode);
    }
    final location = response.headers['location'];
    if (location != null) _resource = url.resolve(location);
    await _pc.setRemoteDescription(RTCSessionDescription(response.body, 'answer'));
  }

  Future<void> close() async {
    final resource = _resource;
    _resource = null;
    if (resource != null) unawaited(http.delete(resource).catchError((_) => http.Response('', 499)));
    await _pc.close();
  }
}
