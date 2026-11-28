// Receives arenaos:// deep links from the Android activity (cold-start link and links delivered while running)
import 'dart:async';

import 'package:flutter/services.dart';

import '../../models/liveModel.dart';

class DeepLinkService {
  DeepLinkService() {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'onLink') return;
      final target = DeepLinkTarget.parse(call.arguments as String?);
      if (target != null) _links.add(target);
    });
  }

  static const _channel = MethodChannel('arenaos/deeplink');
  final _links = StreamController<DeepLinkTarget>.broadcast();

  Stream<DeepLinkTarget> get links => _links.stream;

  Future<DeepLinkTarget?> initialLink() async {
    try {
      return DeepLinkTarget.parse(
        await _channel.invokeMethod<String>('initialLink'),
      );
    } on MissingPluginException {
      return null;
    }
  }
}
