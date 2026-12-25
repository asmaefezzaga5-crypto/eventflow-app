import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'communaute/core/theme.dart';
import 'core/router.dart';

class EventFlowApp extends ConsumerWidget {
  const EventFlowApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'EventFlow',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      darkTheme: appThemeSombre(),
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}
