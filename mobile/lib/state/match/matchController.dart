// Match screen owner: cached detail, live SSE updates with retry, and queued scoring/correction actions
import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/matchModel.dart';
import '../../models/syncModel.dart';
import '../../services/match/matchService.dart';
import '../../services/sync/syncService.dart';
import '../shared/errorText.dart';
import '../sync/syncController.dart';

class MatchController extends ChangeNotifier {
  MatchController(this._matches, this._sync, this.matchId) {
    _sync.addListener(_onQueueChanged);
  }

  final MatchService _matches;
  final SyncController _sync;
  final String matchId;

  MatchDetail? detail;
  bool isLoading = true;
  bool fromCache = false;
  bool isLive = false;
  String? errorMessage;
  StreamSubscription<MatchDetail>? _live;
  Timer? _retry;
  bool _disposed = false;

  List<QueuedAction> get pendingForMatch => _sync.pending
      .where((action) => action.type == 'score_event' && action.payload['match_id'] == matchId)
      .toList();

  Future<void> load() async {
    try {
      final loaded = await _matches.fetchMatch(matchId);
      detail = loaded.value;
      fromCache = loaded.fromCache;
      errorMessage = null;
    } catch (error) {
      errorMessage = describeError(error);
    }
    isLoading = false;
    _notify();
    _connectLive();
  }

  void _connectLive() {
    if (_disposed) return;
    _live?.cancel();
    _live = _matches.watchMatch(matchId).listen(
      (update) {
        detail = update;
        fromCache = false;
        isLive = true;
        _notify();
      },
      onError: (_) => _scheduleReconnect(),
      onDone: _scheduleReconnect,
      cancelOnError: true,
    );
  }

  void _scheduleReconnect() {
    isLive = false;
    _notify();
    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 4), _connectLive);
  }

  void _onQueueChanged() => _notify();

  Future<void> _queueEvent(String type, Map<String, dynamic> payload, String description) async {
    final current = detail;
    if (current == null) return;
    await _sync.enqueue(
      type: 'score_event',
      baseVersion: current.version,
      payload: {'event_id': SyncService.newId('evt'), 'match_id': matchId, 'type': type, 'payload': payload},
      description: description,
    );
  }

  String teamName(String teamId) {
    final summary = detail?.summary;
    if (summary == null) return teamId;
    return summary.home.teamId == teamId ? summary.home.name : summary.away.name;
  }

  Future<void> recordScore(String teamId, String eventType) =>
      _queueEvent('score', {'team_id': teamId, 'event_type': eventType}, '${eventType.replaceAll('_', ' ')} for ${teamName(teamId)}');

  Future<void> startMatch() => _queueEvent('match_start', {}, 'Start match');

  Future<void> endMatch() => _queueEvent('match_end', {}, 'End match');

  Future<void> changeStatus(String type, String reason) =>
      _queueEvent(type, {'reason': reason}, '${type.replaceFirst('match_', '').replaceAll('_', ' ')} match: $reason');

  String? validateKickoff(String value) {
    final parsed = DateTime.tryParse(value.trim().replaceFirst(' ', 'T'));
    if (parsed == null) return 'Use the format YYYY-MM-DD HH:MM';
    if (parsed.isBefore(DateTime.now())) return 'Choose a time in the future';
    return null;
  }

  Future<void> reschedule(String localDateTime) {
    final utc = DateTime.parse(localDateTime.trim().replaceFirst(' ', 'T')).toUtc();
    final iso = '${utc.toIso8601String().split('.').first}Z';
    return _queueEvent('match_reschedule', {'scheduled_at': iso}, 'Reschedule to ${localDateTime.trim()}');
  }

  Future<void> correctEvent(MatchEvent event, String reason) => _queueEvent(
        'compensation',
        {'compensates': event.eventId, 'reason': reason},
        'Correct event #${event.sequence} (${event.type})',
      );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sync.removeListener(_onQueueChanged);
    _live?.cancel();
    _retry?.cancel();
    super.dispose();
  }
}
