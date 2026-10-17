// Persistent offline queue, device identity, connectivity probe and batch replay via /api/v1/sync
import 'dart:math';

import '../../models/syncModel.dart';
import '../api/apiClient.dart';
import '../storage/localDatabase.dart';

class SyncService {
  SyncService(this._api, this._db);

  static const _deviceKey = 'device_id';

  final ApiClient _api;
  final LocalDatabase _db;

  static String newId(String prefix) {
    final random = Random.secure();
    final hex = List.generate(12, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    return '$prefix-$hex';
  }

  static String utcNow() => '${DateTime.now().toUtc().toIso8601String().split('.').first}Z';

  Future<String> deviceId() async {
    final existing = await _db.readSetting(_deviceKey);
    if (existing != null) return existing;
    final created = newId('dev');
    await _db.writeSetting(_deviceKey, created);
    return created;
  }

  Future<List<QueuedAction>> loadQueue() => _db.loadActions();

  Future<void> save(QueuedAction action) => _db.saveAction(action);

  Future<void> clearFinished() => _db.deleteFinishedActions();

  Future<bool> isServerReachable() async {
    try {
      await _api.get('/api/v1/ping');
      return true;
    } on ApiException catch (error) {
      return !error.isNetwork;
    }
  }

  Future<List<ActionResult>> push(List<QueuedAction> actions) async {
    final body = await _api.post('/api/v1/sync', {
      'device_id': await deviceId(),
      'actions': [for (final action in actions) action.toContractJson()],
    });
    return [for (final result in body['results'] as List) ActionResult.fromJson(result as Map<String, dynamic>)];
  }
}
