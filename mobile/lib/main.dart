// App entry: builds dependencies, restores the session, starts sync, applies the tenant theme and routes nascon:// deep links
import 'dart:async';

import 'package:flutter/material.dart';

import 'components/shared/appToast.dart';
import 'models/liveModel.dart';
import 'screens/home/homeScreen.dart';
import 'screens/live/costreamScreen.dart';
import 'screens/live/liveMatchScreen.dart';
import 'screens/login/loginScreen.dart';
import 'state/appScope.dart';
import 'theme/appTheme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final deps = await AppDependencies.create();
  await deps.auth.restore();
  await deps.sync.start();
  runApp(AppScope(deps: deps, child: const NasconApp()));
}

class NasconApp extends StatefulWidget {
  const NasconApp({super.key});

  @override
  State<NasconApp> createState() => _NasconAppState();
}

class _NasconAppState extends State<NasconApp> {
  final _navigator = GlobalKey<NavigatorState>();
  StreamSubscription<DeepLinkTarget>? _links;
  StreamSubscription<AppNotice>? _notices;
  bool _wasSignedIn = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_links != null) return;
    final deps = AppScope.of(context);
    final deepLinks = deps.deepLinks;
    _links = deepLinks.links.listen(_open);
    _notices = deps.notifications.notices.listen(_showNotice);
    deps.auth.addListener(_syncNotifications);
    _syncNotifications();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initial = await deepLinks.initialLink();
      if (initial != null) _open(initial);
    });
  }

  void _syncNotifications() {
    final deps = AppScope.of(context);
    final signedIn = deps.auth.isSignedIn;
    if (signedIn == _wasSignedIn) return;
    _wasSignedIn = signedIn;
    signedIn ? deps.notifications.connect() : deps.notifications.disconnect();
  }

  void _showNotice(AppNotice notice) {
    final context = _navigator.currentContext;
    if (context == null) return;
    showAppToast(
      context,
      icon: notice.isInvite ? Icons.videocam_rounded : Icons.local_shipping_outlined,
      iconColor: notice.isInvite ? AppColors.success : const Color(0xFF93C5FD),
      title: notice.title,
      message: notice.message,
      actionLabel: notice.isInvite ? 'Join' : null,
      onAction: notice.isInvite ? () => _acceptInvite(notice) : null,
    );
  }

  Future<void> _acceptInvite(AppNotice notice) async {
    final error = await AppScope.of(context).notifications.acceptInvite(notice);
    final navigatorContext = _navigator.currentContext;
    if (error != null && navigatorContext != null && navigatorContext.mounted) {
      showAppToast(navigatorContext, icon: Icons.error_outline, iconColor: AppColors.onGlassError, title: 'Could not join', message: error);
      return;
    }
    _open(DeepLinkTarget(LinkKind.costream, notice.sessionId!));
  }

  @override
  void dispose() {
    _links?.cancel();
    _notices?.cancel();
    super.dispose();
  }

  void _open(DeepLinkTarget target) {
    final Widget? screen = switch (target.kind) {
      LinkKind.match => LiveMatchScreen(matchId: target.id),
      LinkKind.costream => CostreamScreen(sessionId: target.id),
      _ => null,
    };
    if (screen == null) return;
    _navigator.currentState?.push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) => MaterialApp(
        navigatorKey: _navigator,
        title: 'NaSCon League',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(auth.brandColor),
        home: auth.isSignedIn
            ? HomeScreen(key: ValueKey(auth.user!.userId))
            : const LoginScreen(),
      ),
    );
  }
}
