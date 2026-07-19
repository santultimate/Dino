import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/home_screen.dart';
import 'screens/game_mode_service.dart';
import 'services/ad_service.dart';
import 'services/analytics_service.dart';
import 'services/coin_service.dart';
import 'services/game_service.dart';
import 'services/iap_service.dart';
import 'services/power_up_service.dart';
import 'services/score_service.dart';
import 'services/settings_service.dart';
import 'services/shop_service.dart';
import 'services/sound_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase temporarily disabled for development
  // TODO: Download correct google-services.json from Firebase Console
  const firebaseInitialized = false;
  if (kDebugMode) {
    print('🚫 Firebase temporarily disabled for development');
    print('💡 Analytics uses local stub — see AnalyticsService');
  }

  await AnalyticsService.instance.initialize();

  final adService = AdService();
  await adService.initialize();

  final coinService = CoinService();
  final powerUpService = PowerUpService();
  await powerUpService.initialize();

  final shopService = ShopService(
    coinService: coinService,
    powerUpService: powerUpService,
  );

  final iapService = IapService(
    coinService: coinService,
    adService: adService,
    powerUpService: powerUpService,
  );
  // Non-blocking: store may be unavailable on simulator.
  unawaited(iapService.initialize());

  await SoundService().initialize();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => GameService()),
        ChangeNotifierProvider(create: (_) => SettingsService()),
        ChangeNotifierProvider.value(value: coinService),
        ChangeNotifierProvider.value(value: powerUpService),
        ChangeNotifierProvider.value(value: shopService),
        ChangeNotifierProvider.value(value: adService),
        ChangeNotifierProvider.value(value: iapService),
        ChangeNotifierProvider(create: (_) => SoundService()),
        Provider(
          create: (_) => ScoreService(firebaseInitialized: firebaseInitialized),
        ),
        ChangeNotifierProvider(create: (_) => GameModeService()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsService>(context);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Dino Game',
      theme: ThemeData.light().copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green,
          brightness: Brightness.light,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(fontSize: 18),
          ),
        ),
      ),
      darkTheme: ThemeData.dark().copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green,
          brightness: Brightness.dark,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            textStyle: const TextStyle(fontSize: 18),
          ),
        ),
      ),
      themeMode: settings.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: const HomeScreen(),
    );
  }
}
