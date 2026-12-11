import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/services/language_service.dart';
import 'core/services/theme_service.dart';
import 'core/services/profilo_utente_service.dart';
import 'core/services/scanner_service.dart';
import 'core/services/pratica_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/ad_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/localization/app_strings.dart';
import 'features/home/home_screen.dart';
import 'features/agevolazioni/agevolazioni_screen.dart';
import 'features/sbroglia/sbroglia_chat_screen.dart';
import 'features/profilo/profilo_screen.dart';
import 'features/onboarding/language_picker_screen.dart';
import 'features/onboarding/disclaimer_acceptance_screen.dart';
import 'core/widgets/app_nav_bar.dart';
import 'config/constants.dart';

class MioPatronatoApp extends StatelessWidget {
  const MioPatronatoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageService()),
        ChangeNotifierProvider(create: (_) => ThemeService()),
        ChangeNotifierProvider(create: (_) => ProfiloUtenteService()..load()),
        ChangeNotifierProvider(create: (_) => ScannerService()..load()),
        ChangeNotifierProvider(create: (_) => PraticaService()..load()),
      ],
      child: Consumer2<LanguageService, ThemeService>(
        builder: (context, lang, themeSvc, _) {
          final code = lang.currentCode;
          final isRtl = code == 'ar' || code == 'ur';
          return MaterialApp(
            title: Platform.isIOS
                ? 'Smart Bonus Italia'
                : 'Bonus Italia — ISEE NASpI 730',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeSvc.mode,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
              Locale('it', 'IT'),
              Locale('en', 'US'),
              Locale('ar'),
              Locale('ur'),
              Locale('hi'),
              Locale('ro'),
              Locale('fr'),
              Locale('es'),
              Locale('sq'),
              Locale('zh'),
              Locale('bn'),
              Locale('uk'),
              Locale('ru'),
              Locale('pa'),
            ],
            locale: Locale(code),
            builder: (context, child) {
              return Directionality(
                textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const _LanguageGate(),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// _LanguageGate — mostra LanguagePickerScreen al primo avvio, poi MainShell.
// ---------------------------------------------------------------------------
class _LanguageGate extends StatefulWidget {
  const _LanguageGate();

  @override
  State<_LanguageGate> createState() => _LanguageGateState();
}

class _LanguageGateState extends State<_LanguageGate> {
  bool? _languageChosen;
  bool? _disclaimerAccepted;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final lang = await LanguagePickerScreen.alreadyChosen();
    final disc = await DisclaimerAcceptanceScreen.alreadyAccepted();
    if (!mounted) return;
    setState(() {
      _languageChosen = lang;
      _disclaimerAccepted = disc;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_languageChosen == null || _disclaimerAccepted == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_languageChosen == false) {
      return LanguagePickerScreen(
        onComplete: () => setState(() => _languageChosen = true),
      );
    }
    if (_disclaimerAccepted == false) {
      return DisclaimerAcceptanceScreen(
        onAccepted: () => setState(() => _disclaimerAccepted = true),
      );
    }
    return const MainShell();
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  // TEMP_SCREENSHOTS: change initial tab via --dart-define=INITIAL_TAB=N
  int _currentIndex = const int.fromEnvironment('INITIAL_TAB', defaultValue: 0);
  DateTime? _lastBackPress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Richiedi permesso notifiche dopo il primo frame (non bloccante).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await NotificationService.instance.requestPermission();
    });
    _launchAppOpen();
  }

  /// App-open ad at launch, skipped in the very first session.
  Future<void> _launchAppOpen() async {
    final prefs = await SharedPreferences.getInstance();
    final launches = prefs.getInt('app_launch_count') ?? 0;
    await prefs.setInt('app_launch_count', launches + 1);
    await AdService().showAppOpenOnLaunch(firstSession: launches == 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AdService().onAppLifecycle(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _navigateTo(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPress != null && now.difference(_lastBackPress!) < const Duration(seconds: 2)) {
          Navigator.of(context).pop();
        } else {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(s.pressBackAgain),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      },
      child: Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          HomeScreen(
            onNavigateToGuide: () {},
            onNavigateToAgevolazioni: () => _navigateTo(1),
            onNavigateToStrumenti: () {},
            onNavigateToSbroglia: () => _navigateTo(2),
          ),
          const AgevolazioniScreen(),    // index 1 — Bonus
          const SbrogliaScreen(),        // index 2 — Sbroglia.AI
          const ProfiloScreen(),         // index 3 — Profilo
        ],
      ),
      bottomNavigationBar: AppNavBar(
        currentIndex: _currentIndex,
        onTap: _navigateTo,
      ),
    ),
    );
  }
}
