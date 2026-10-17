// Connectivity and offline queue owner: online/offline/syncing status, persistent pending actions and auto sync
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../config/appConfig.dart';
import '../../models/syncModel.dart';
import '../../services/sync/syncService.dart';
import '../shared/errorText.dart';

enum ConnectionStatus { online, offline, syncing }

class SyncController extends ChangeNotifier {
  SyncController(this._sync);

  final SyncService _sync;
  Timer? _probe;
  ConnectionStatus status = ConnectionStatus.offline;
  List<QueuedAction> actions = [];
  String? lastSyncMessage;

  List<QueuedAction> get pending => actions.where((action) => action.status == ActionStatus.pending).toList();
  List<QueuedAction> get finished => actions.where((action) => action.status != ActionStatus.pending).toList();
  bool get isOnline => status != ConnectionStatus.offline;

  Future<void> start() async {
    actions = await _sync.loadQueue();
    notifyListeners();
    await checkConnection();
    _probe = Timer.periodic(AppConfig.connectivityProbeInterval, (_) => checkConnection());
  }

  Future<void> checkConnection() async {
    if (status == ConnectionStatus.syncing) return;
    final reachable = await _sync.isServerReachable();
    final wasOffline = status == ConnectionStatus.offline;
    status = reachable ? ConnectionStatus.online : ConnectionStatus.offline;
    notifyListeners();
    if (reachable && wasOffline && pending.isNotEmpty) await syncNow();
  }

  void markOffline() {
    if (status == ConnectionStatus.offline) return;
    status = ConnectionStatus.offline;
    notifyListeners();
  }

  Future<void> enqueue({required String type, required int baseVersion, required Map<String, dynamic> payload, required String description}) async {
    final action = QueuedAction(
      actionId: SyncService.newId('act'),
      type: type,
      queuedAt: SyncService.utcNow(),
      baseVersion: baseVersion,
      payload: payload,
      description: description,
    );
    await _sync.save(action);
    actions = [...actions, action];
    notifyListeners();
    if (isOnline) await syncNow();
  }

  Future<void> syncNow() async {
    final batch = pending;
    if (batch.isEmpty || status == ConnectionStatus.syncing) return;
    status = ConnectionStatus.syncing;
    notifyListeners();
    try {
      final results = {for (final result in await _sync.push(batch)) result.actionId: result};
      final updated = <QueuedAction>[];
      for (final action in actions) {
        final result = results[action.actionId];
        if (result == null) {
          updated.add(action);
          continue;
        }
        final next = action.withResult(result.status == 'rejected' ? ActionStatus.rejected : ActionStatus.applied, result.errorCode);
        await _sync.save(next);
        updated.add(next);
      }
      actions = updated;
      final rejected = results.values.where((result) => result.status == 'rejected').length;
      lastSyncMessage = rejected == 0
          ? 'All ${results.length} queued actions were applied.'
          : '${results.length - rejected} applied, $rejected rejected. See the reasons below.';
      status = ConnectionStatus.online;
    } catch (error) {
      lastSyncMessage = describeError(error);
      status = ConnectionStatus.offline;
    }
    notifyListeners();
  }

  Future<void> clearFinished() async {
    await _sync.clearFinished();
    actions = pending;
    lastSyncMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _probe?.cancel();
    super.dispose();
  }
}
