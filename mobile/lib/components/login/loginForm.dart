// Sign-in form: labelled email and password fields with inline errors, visibility toggle and busy-safe submit
import 'package:flutter/material.dart';

import '../../theme/appTheme.dart';
import '../shared/noticeBanner.dart';
import '../shared/primaryButton.dart';

class LoginForm extends StatefulWidget {
  const LoginForm({
    super.key,
    required this.isBusy,
    required this.serverUrl,
    required this.errorMessage,
    required this.emailProblem,
    required this.passwordProblem,
    required this.onEdited,
    required this.onSubmit,
  });

  final bool isBusy;
  final String serverUrl;
  final String? errorMessage;
  final String? Function(String email) emailProblem;
  final String? Function(String password) passwordProblem;
  final VoidCallback onEdited;
  final void Function(String email, String password) onSubmit;

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _hidePassword = true;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _submit() {
    final emailError = widget.emailProblem(_email.text);
    final passwordError = widget.passwordProblem(_password.text);
    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
    });
    if (emailError == null && passwordError == null) {
      widget.onSubmit(_email.text, _password.text);
    }
  }

  void _edited() {
    if (_emailError != null || _passwordError != null) {
      setState(() {
        _emailError = null;
        _passwordError = null;
      });
    }
    widget.onEdited();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: darkGlassTheme(Theme.of(context)),
      child: Builder(builder: _buildForm),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sign in', style: theme.textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Use the email your league or club gave you.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.onGlassMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _email,
            enabled: !widget.isBusy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email, AutofillHints.username],
            autocorrect: false,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _edited(),
            onSubmitted: (_) => _passwordFocus.requestFocus(),
            decoration: InputDecoration(
              labelText: 'Email',
              prefixIcon: const Icon(Icons.mail_outline),
              errorText: _emailError,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _password,
            focusNode: _passwordFocus,
            enabled: !widget.isBusy,
            obscureText: _hidePassword,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            onChanged: (_) => _edited(),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              errorText: _passwordError,
              suffixIcon: IconButton(
                tooltip: _hidePassword ? 'Show password' : 'Hide password',
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
          ),
          if (widget.errorMessage != null) ...[
            const SizedBox(height: AppSpacing.sm),
            NoticeBanner(
              message: widget.errorMessage!,
              kind: NoticeKind.error,
              margin: EdgeInsets.zero,
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: widget.isBusy ? 'Signing in…' : 'Sign in',
            isBusy: widget.isBusy,
            onPressed: _submit,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              const Icon(
                Icons.dns_outlined,
                size: 18,
                color: AppColors.onGlassMuted,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Server ${widget.serverUrl}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.onGlassMuted,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
