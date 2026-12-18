import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'core/theme/app_theme.dart';
import 'ludo/presentation/screens/home_screen.dart';
import 'ludo/presentation/screens/splash_screen.dart';

class LudoApp extends StatelessWidget {
  const LudoApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: services,
      child: MaterialApp(
        title: 'Ludo Offline',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        navigatorObservers: [homeRouteObserver],
        home: const SplashScreen(),
      ),
    );
  }
}
