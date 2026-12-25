import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'screens/game_mode_service.dart';
import 'screens/home_screen.dart';
import 'services/ad_service.dart';
import 'services/analytics_service.dart';
import 'services/coin_service.dart';
import 'services/iap_service.dart';
import 'services/power_up_service.dart';
import 'services/score_service.dart';
import 'services/settings_service.dart';
import 'services/shop_service.dart';
import 'services/sound_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  unawaited(
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
  );

  // Only this local read happens before the first frame. Firebase, ads and
  // the store can take seconds on a slow phone: they start afterwards.
  final settings = SettingsService();
  try {
    await settings.loadSettings();
  } catch (e) {
    debugPrint('Settings unavailable: $e');
  }

  final adService = AdService();
  final coinService = CoinService();
  final powerUpService = PowerUpService();
  final shopService = ShopService(
    coinService: coinService,
    powerUpService: powerUpService,
  );
  final iapService = IapService(
    coinService: coinService,
    adService: adService,
    powerUpService: powerUpService,
  );
  final soundService = SoundService();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: coinService),
        ChangeNotifierProvider.value(value: powerUpService),
        ChangeNotifierProvider.value(value: shopService),
        ChangeNotifierProvider.value(value: adService),
        ChangeNotifierProvider.value(value: iapService),
        ChangeNotifierProvider.value(value: soundService),
        ChangeNotifierProvider(create: (_) => ScoreService()),
        ChangeNotifierProvider(create: (_) => GameModeService()),
      ],
      child: const MyApp(),
    ),
  );

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(soundService.initialize());
    unawaited(adService.initialize());
    unawaited(_startFirebase());
    // Binding to the store blocks the main thread: wait until the home screen
    // has settled. The shop starts it earlier if it is opened first.
    Timer(const Duration(seconds: 5), () => unawaited(iapService.ensureReady()));
  });
}

Future<void> _startFirebase() async {
  var ready = false;
  try {
    await Firebase.initializeApp();
    ready = true;
  } catch (e) {
    debugPrint('Firebase unavailable, playing offline: $e');
  }
  try {
    await AnalyticsService.instance.initialize(firebaseEnabled: ready);
  } catch (e) {
    debugPrint('Analytics unavailable: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static ThemeData _theme(Brightness brightness) => ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green,
          brightness: brightness,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsService>(context);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Dino Runner',
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: settings.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: const HomeScreen(),
    );
  }
}
