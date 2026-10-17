// Club screen owner: cached profile, roster squad options and queued roster transfer/loan/release actions
import 'package:flutter/foundation.dart';

import '../../models/clubModel.dart';
import '../../services/club/clubService.dart';
import '../../services/sync/syncService.dart';
import '../shared/errorText.dart';
import '../sync/syncController.dart';

class RosterActionDraft {
  const RosterActionDraft({
    required this.member,
    required this.type,
    required this.effectiveDate,
    required this.reason,
    this.toSquad,
    this.loanEndDate,
  });

  final RosterMember member;
  final String type;
  final SquadOption? toSquad;
  final String effectiveDate;
  final String? loanEndDate;
  final String reason;
}

class ClubController extends ChangeNotifier {
  ClubController(this._clubs, this._sync, this.clubId);

  final ClubService _clubs;
  final SyncController _sync;
  final String clubId;

  ClubProfile? profile;
  RosterOptions? options;
  bool isLoading = true;
  bool fromCache = false;
  String? errorMessage;

  Future<void> load({bool withRosterOptions = false}) async {
    isLoading = true;
    notifyListeners();
    try {
      final loaded = await _clubs.fetchClub(clubId);
      profile = loaded.value;
      fromCache = loaded.fromCache;
      if (withRosterOptions) options = await _clubs.fetchRosterOptions();
      errorMessage = null;
    } catch (error) {
      errorMessage = describeError(error);
    }
    isLoading = false;
    notifyListeners();
  }

  List<SquadOption> get destinations => (options?.squads ?? const []).where((squad) => squad.squadId != clubId).toList();

  String? validate(RosterActionDraft draft) {
    if (draft.type != 'release' && draft.toSquad == null) return 'Choose the destination squad.';
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(draft.effectiveDate)) return 'Enter the effective date as YYYY-MM-DD.';
    if (draft.type == 'loan') {
      final end = draft.loanEndDate ?? '';
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(end)) return 'Enter the loan end date as YYYY-MM-DD.';
      if (end.compareTo(draft.effectiveDate) <= 0) return 'The loan must end after it starts.';
    }
    if (draft.reason.trim().isEmpty) return 'Add a short reason for the audit trail.';
    return null;
  }

  Future<void> submit(RosterActionDraft draft, String requestedBy) async {
    final leagueId = options?.leagueId ?? draft.member.leagueId;
    final verb = const {'transfer': 'Transfer', 'loan': 'Loan', 'release': 'Release'}[draft.type];
    final target = draft.toSquad == null ? '' : ' to ${draft.toSquad!.name}';
    await _sync.enqueue(
      type: 'roster_transfer',
      baseVersion: draft.member.version,
      payload: {
        'request_id': SyncService.newId('tr'),
        'league_id': leagueId,
        'player_id': draft.member.playerId,
        'type': draft.type,
        'from_squad_id': clubId,
        'to_squad_id': draft.toSquad?.squadId,
        'effective_date': draft.effectiveDate,
        'loan_end_date': draft.type == 'loan' ? draft.loanEndDate : null,
        'reason': draft.reason.trim(),
        'requested_by': requestedBy,
      },
      description: '$verb ${draft.member.name}$target',
    );
    if (_sync.isOnline) await load(withRosterOptions: true);
  }
}
