import 'package:checkin_flutter/app/app_initializer.dart';
import 'package:checkin_flutter/app/router/app_router.dart';
import 'package:checkin_flutter/core/constants/app_constants.dart';
import 'package:checkin_flutter/core/network/auth_session_manager.dart';
import 'package:checkin_flutter/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CheckinApp extends ConsumerWidget {
  const CheckinApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initialization = ref.watch(appInitializationProvider);

    if (initialization.isLoading) {
      return MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    if (initialization.hasError) {
      return MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: Text('Initialization error: ${initialization.error}'),
          ),
        ),
      );
    }

    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: _SessionLimitWatcher(child: child ?? const SizedBox.shrink()),
        );
      },
    );
  }
}

/// Re-checks the session time limit whenever the app comes back to the
/// foreground, on both Android and iOS.
class _SessionLimitWatcher extends ConsumerStatefulWidget {
  const _SessionLimitWatcher({required this.child});

  final Widget child;

  @override
  ConsumerState<_SessionLimitWatcher> createState() =>
      _SessionLimitWatcherState();
}

class _SessionLimitWatcherState extends ConsumerState<_SessionLimitWatcher>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) {
      ref.read(authSessionProvider.notifier).enforceSessionLimit();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
