// Transfer / loan / release form with visible field requirements and inline validation
import 'package:flutter/material.dart';

import '../../models/clubModel.dart';
import '../../state/club/clubController.dart';
import '../../theme/appTheme.dart';
import '../shared/noticeBanner.dart';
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

  Future<void> _pickDate(TextEditingController controller, String help) async {
    final current = DateTime.tryParse(controller.text) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2025),
      lastDate: DateTime(2028, 12, 31),
      helpText: help,
    );
    if (picked != null) setState(() => controller.text = picked.toIso8601String().substring(0, 10));
  }

  Widget _dateField(TextEditingController controller, String label, String helper) => TextField(
        controller: controller,
        readOnly: true,
        onTap: () => _pickDate(controller, label),
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          prefixIcon: const Icon(Icons.event, color: AppColors.ink),
          suffixIcon: const Icon(Icons.expand_more, color: AppColors.ink),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final brand = Theme.of(context).colorScheme.primary;
    final member = widget.member;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSpacing.radius),
            gradient: LinearGradient(colors: [AppColors.night, Color.lerp(AppColors.steel, brand, 0.55)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
              child: Text(member.position.toUpperCase(), style: const TextStyle(color: AppColors.night, fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(member.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                Text(member.role.replaceAll('_', ' '), style: const TextStyle(color: AppColors.onGlassMuted)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(children: [
          const Icon(Icons.lock_clock_outlined, size: 18, color: AppColors.ink),
          const SizedBox(width: 6),
          Expanded(child: Text('Transfer window: ${widget.windowText}', style: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft))),
        ]),
        const SizedBox(height: AppSpacing.md),
        Text('What do you want to do?', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<String>(
          style: SegmentedButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.7),
            selectedBackgroundColor: AppColors.night,
            selectedForegroundColor: Colors.white,
            foregroundColor: AppColors.ink,
            side: const BorderSide(color: Colors.white),
          ),
          segments: const [
            ButtonSegment(value: 'transfer', label: Text('Transfer'), icon: Icon(Icons.swap_horiz)),
            ButtonSegment(value: 'loan', label: Text('Loan'), icon: Icon(Icons.schedule)),
            ButtonSegment(value: 'release', label: Text('Release'), icon: Icon(Icons.logout)),
          ],
          selected: {_type},
          onSelectionChanged: (value) => setState(() => _type = value.first),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_type != 'release') ...[
          DropdownButtonFormField<SquadOption>(
            initialValue: _destination,
            decoration: const InputDecoration(labelText: 'Destination squad', helperText: 'Where the player will play', prefixIcon: Icon(Icons.shield_outlined, color: AppColors.ink)),
            items: [for (final squad in widget.destinations) DropdownMenuItem(value: squad, child: Text(squad.name))],
            onChanged: (value) => setState(() => _destination = value),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        _dateField(_effective, 'Effective date', 'Tap to choose a date inside the window'),
        if (_type == 'loan') ...[
          const SizedBox(height: AppSpacing.md),
          _dateField(_loanEnd, 'Loan end date', 'The player returns the day after'),
        ],
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _reason,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(labelText: 'Reason', helperText: 'Saved in the roster audit trail', prefixIcon: Icon(Icons.notes, color: AppColors.ink)),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          NoticeBanner(message: _error!, kind: NoticeKind.error, margin: EdgeInsets.zero),
        ],
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(label: 'Submit roster change', icon: Icons.check, isBusy: _busy, onPressed: _submit),
        const SizedBox(height: AppSpacing.sm),
        Row(children: [
          const Icon(Icons.cloud_sync_outlined, size: 18, color: AppColors.ink),
          const SizedBox(width: 6),
          Expanded(child: Text('Works offline: the change is queued and syncs when you reconnect.', style: textTheme.bodySmall?.copyWith(color: AppColors.inkSoft))),
        ]),
      ],
    );
  }
}
