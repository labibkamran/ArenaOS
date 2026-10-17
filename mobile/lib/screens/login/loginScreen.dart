// Sign-in screen: full-bleed photo, wordmark, liquid-glass login card in the thumb zone and server settings access
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../components/layout/photoBackdrop.dart';
import '../../components/login/loginForm.dart';
import '../../components/shared/glassSurface.dart';
import '../../state/appScope.dart';
import '../../theme/appTheme.dart';
import '../settings/settingsScreen.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final display = Theme.of(context).textTheme.displaySmall;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.steel,
        resizeToAvoidBottomInset: false,
        body: PhotoBackdrop(
          asset: 'assets/images/login_bg.webp',
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.lg + keyboard,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight:
                        (constraints.maxHeight - AppSpacing.sm - AppSpacing.lg - keyboard).clamp(0, double.infinity),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              tooltip: 'Server settings',
                              color: Colors.white,
                              iconSize: 26,
                              icon: const Icon(Icons.settings_outlined),
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const SettingsScreen(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Semantics(
                            header: true,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                              'NaSCon League',
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: display?.copyWith(
                                color: Colors.white,
                                fontSize: 40,
                                height: 1.05,
                                letterSpacing: -1,
                              ),
                            ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Fixtures, live scores, standings and your club store in one place.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                  height: 1.4,
                                ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                        ],
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) => Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, 24 * (1 - value)),
                            child: child,
                          ),
                        ),
                        child: ListenableBuilder(
                          listenable: auth,
                          builder: (context, _) => GlassSurface(
                            tone: GlassTone.dark,
                            child: LoginForm(
                              isBusy: auth.isBusy,
                              serverUrl: auth.serverUrl,
                              errorMessage: auth.errorMessage,
                              emailProblem: auth.emailProblem,
                              passwordProblem: auth.passwordProblem,
                              onEdited: auth.clearError,
                              onSubmit: auth.signIn,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
