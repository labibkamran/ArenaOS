// App entry: builds dependencies, restores the session, starts sync and applies the tenant theme
import 'package:flutter/material.dart';

import 'screens/home/homeScreen.dart';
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

class NasconApp extends StatelessWidget {
  const NasconApp({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) => MaterialApp(
        title: 'NaSCon League',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(auth.brandColor),
        home: auth.isSignedIn ? HomeScreen(key: ValueKey(auth.user!.userId)) : const LoginScreen(),
      ),
    );
  }
}
