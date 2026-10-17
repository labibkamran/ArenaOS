// Transfer / loan / release form with visible field requirements and inline validation
import 'package:flutter/material.dart';

import '../../models/clubModel.dart';
import '../../state/club/clubController.dart';
import '../../theme/appTheme.dart';
import '../shared/primaryButton.dart';

class RosterActionForm extends StatefulWidget {
  const RosterActionForm({
    super.key,
    required this.member,
    required this.destinations,
    required this.windowText,
    required this.validate,
    required this.onSubmit,
  });

  final RosterMember member;
  final List<SquadOption> destinations;
  final String windowText;
  final String? Function(RosterActionDraft draft) validate;
  final Future<void> Function(RosterActionDraft draft) onSubmit;

  @override
  State<RosterActionForm> createState() => _RosterActionFormState();
}

class _RosterActionFormState extends State<RosterActionForm> {
  String _type = 'transfer';
  SquadOption? _destination;
  final _effective = TextEditingController(text: DateTime.now().toIso8601String().substring(0, 10));
  final _loanEnd = TextEditingController();
  final _reason = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _effective.dispose();
    _loanEnd.dispose();
    _reason.dispose();
    super.dispose();
  }

  RosterActionDraft get _draft => RosterActionDraft(
        member: widget.member,
        type: _type,
        toSquad: _type == 'release' ? null : _destination,
        effectiveDate: _effective.text.trim(),
        loanEndDate: _loanEnd.text.trim(),
        reason: _reason.text,
      );

  Future<void> _submit() async {
    final error = widget.validate(_draft);
    setState(() => _error = error);
    if (error != null) return;
    final verb = const {'transfer': 'transfer', 'loan': 'loan', 'release': 'release'}[_type];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirm $verb'),
        content: Text(_type == 'release'
            ? '${widget.member.name} will leave the league. This is recorded in the audit trail.'
            : '${widget.member.name} will move to ${_destination!.name}. This is recorded in the audit trail.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text('Yes, $verb')),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    await widget.onSubmit(_draft);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Text('Transfer window: ${widget.windowText}', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: AppSpacing.md),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'transfer', label: Text('Transfer'), icon: Icon(Icons.swap_horiz)),
            ButtonSegment(value: 'loan', label: Text('Loan'), icon: Icon(Icons.schedule)),
            ButtonSegment(value: 'release', label: Text('Release'), icon: Icon(Icons.logout)),
          ],
          selected: {_type},
          onSelectionChanged: (value) => setState(() => _type = value.first),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_type != 'release')
          DropdownButtonFormField<SquadOption>(
            initialValue: _destination,
            decoration: const InputDecoration(labelText: 'Destination squad', helperText: 'Where the player will play'),
            items: [for (final squad in widget.destinations) DropdownMenuItem(value: squad, child: Text(squad.name))],
            onChanged: (value) => setState(() => _destination = value),
          ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _effective,
          keyboardType: TextInputType.datetime,
          decoration: const InputDecoration(labelText: 'Effective date', helperText: 'Format YYYY-MM-DD'),
        ),
        if (_type == 'loan') ...[
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _loanEnd,
            keyboardType: TextInputType.datetime,
            decoration: const InputDecoration(labelText: 'Loan end date', helperText: 'Player returns the day after (YYYY-MM-DD)'),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _reason,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(labelText: 'Reason', helperText: 'Saved in the roster audit trail'),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(label: 'Submit roster change', icon: Icons.check, isBusy: _busy, onPressed: _submit),
        const SizedBox(height: AppSpacing.sm),
        const Text('Works offline: the change is queued and synced automatically when you reconnect.'),
      ],
    );
  }
}
