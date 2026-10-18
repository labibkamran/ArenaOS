// Live chat panel: message list, composer for signed-in members and a sign-in hint for guests (Appium ids chat-list/input/send)
import 'package:flutter/material.dart';

import '../../models/liveModel.dart';
import '../../theme/appTheme.dart';

class ChatPanel extends StatefulWidget {
  const ChatPanel({
    super.key,
    required this.messages,
    required this.canPost,
    required this.sending,
    required this.onSend,
    this.notice,
  });

  final List<ChatMessage> messages;
  final bool canPost;
  final bool sending;
  final Future<bool> Function(String text) onSend;
  final String? notice;

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (await widget.onSend(_input.text)) _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final recent = widget.messages.reversed.take(30).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            identifier: 'chat-list',
            container: true,
            child: recent.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      'No messages yet.',
                      style: text.bodyMedium?.copyWith(color: AppColors.muted),
                    ),
                  )
                : Column(
                    children: [
                      for (final message in recent)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            message.sender,
                            style: text.labelMedium?.copyWith(
                              color: AppColors.steel,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            message.text,
                            style: text.bodyMedium?.copyWith(
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          if (widget.notice != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                widget.notice!,
                style: text.bodySmall?.copyWith(color: AppColors.danger),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          if (widget.canPost)
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    identifier: 'chat-input',
                    child: TextField(
                      controller: _input,
                      maxLength: 500,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Message',
                        counterText: '',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Semantics(
                  identifier: 'chat-send',
                  child: FilledButton(
                    onPressed: widget.sending ? null : _submit,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(
                        AppSpacing.minTouch,
                        AppSpacing.minTouch,
                      ),
                    ),
                    child: widget.sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Send'),
                  ),
                ),
              ],
            )
          else
            Text(
              'Sign in to join the chat. Guests can follow along.',
              style: text.bodySmall?.copyWith(color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}
