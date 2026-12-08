import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'background/callback_dispatcher.dart';
import 'core/providers.dart';
import 'core/app_update_diagnostics.dart';
import 'core/design.dart';
import 'core/appearance.dart';
import 'domain/models/filter_rules.dart';
import 'features/home/home_screen.dart';
import 'features/detail/detail_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/app_update/app_update_smoke_service.dart';
import 'features/app_update/app_update_presenter.dart';

class CareerPingApp extends ConsumerStatefulWidget {
  const CareerPingApp({super.key});
  @override
  ConsumerState<CareerPingApp> createState() => _CareerPingAppState();
}

class _CareerPingAppState extends ConsumerState<CareerPingApp>
    with WidgetsBindingObserver {
  final navigator = GlobalKey<NavigatorState>();
  late Future<AppSettings> startup;
  String? pendingPayload;
  int homeRevision = 0;
  AppUpdateSmokeSession? updateSmokeSession;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (appUpdateSmokeTestEnabled) {
      updateSmokeSession = AppUpdateSmokeSession.attach(
        refresh: () =>
            ref.read(appUpdateControllerProvider.notifier).debugRefresh(),
        clock: ref.read(appUpdateClockProvider),
      );
    }
    startup = initialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          ref.read(appUpdateControllerProvider.notifier).checkForUpdates(),
        );
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        ref.read(appUpdateControllerProvider.notifier).checkForUpdates(),
      );
    }
  }

  @override
  void dispose() {
    updateSmokeSession?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<AppSettings> initialize() async {
    final services = ref.read(servicesProvider);
    await services.notifications.initialize(onTap: handleTap);
    // Periodic work is eligible to run immediately after registration. Finish
    // initial migrations before either onboarding or startup can schedule it.
    await services.db.customSelect('SELECT 1').getSingle();
    pendingPayload = await services.notifications.launchPayload();
    final settings = await services.settings.load();
    if (settings.onboarded) {
      try {
        await scheduleChecks(settings.interval);
        await services.repo.put('schedule.error', '');
      } catch (e) {
        await services.repo.put('schedule.error', e.toString());
      }
    }
    return settings;
  }

  void handleTap(String? payload) {
    if (!mounted) return;
    if (navigator.currentState == null) {
      pendingPayload = payload;
      return;
    }
    final id = int.tryParse(payload ?? '');
    if (id != null) {
      navigator.currentState!.push(
        MaterialPageRoute(builder: (_) => DetailScreen(id: id)),
      );
    } else if (payload == 'matches') {
      navigator.currentState!.popUntil((r) => r.isFirst);
      setState(() {
        homeRevision++;
      });
    }
  }

  ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          seedColor: careerIndigo,
          brightness: brightness,
        ).copyWith(
          primary: dark ? const Color(0xffcdbfff) : careerIndigo,
          secondary: dark ? const Color(0xffffb7a5) : careerCoral,
          surface: dark ? const Color(0xff201e2b) : Colors.white,
          outlineVariant: dark
              ? const Color(0xff464052)
              : const Color(0xffe5e0eb),
        );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colors,
      fontFamily: 'HankenGrotesk',
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: 'HankenGrotesk',
      textTheme: base.textTheme.copyWith(
        headlineLarge: base.textTheme.headlineLarge?.copyWith(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.w600,
          letterSpacing: -.6,
        ),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.w600,
          letterSpacing: -.4,
        ),
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.w600,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.w600,
        ),
      ),
      scaffoldBackgroundColor: brightness == Brightness.light
          ? careerPaper
          : const Color(0xff15131e),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        systemOverlayStyle: dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xff292534) : const Color(0xfff5f2f8),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: .5)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 50)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigator,
    debugShowCheckedModeBanner: false,
    title: 'CareerPing',
    theme: theme(Brightness.light),
    darkTheme: theme(Brightness.dark),
    themeMode: ref.watch(appearanceProvider).asData?.value ?? ThemeMode.system,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('en')],
    home: FutureBuilder<AppSettings>(
      future: startup,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Could not start CareerPing'),
                      const SizedBox(height: 12),
                      Text('${snapshot.error}'),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => setState(() {
                          startup = initialize();
                        }),
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!snapshot.data!.onboarded) {
          return AppUpdatePresenter(
            navigatorKey: navigator,
            child: OnboardingScreen(
              initial: snapshot.data!,
              onFinish: () {
                setState(() {
                  startup = ref.read(servicesProvider).settings.load();
                });
              },
            ),
          );
        }
        if (pendingPayload != null) {
          final payload = pendingPayload;
          pendingPayload = null;
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => handleTap(payload),
          );
        }
        return AppUpdatePresenter(
          navigatorKey: navigator,
          child: HomeScreen(key: ValueKey(homeRevision)),
        );
      },
    ),
  );
}
