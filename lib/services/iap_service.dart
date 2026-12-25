import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/iap_config.dart';
import '../utils/prefs_keys.dart';
import 'ad_service.dart';
import 'analytics_service.dart';
import 'coin_service.dart';
import 'power_up_service.dart';
import '../models/power_up_type.dart';

enum IapPurchaseResult {
  success,
  cancelled,
  pending,
  storeUnavailable,
  productUnavailable,
  error,
  alreadyOwned,
}

/// Store-backed purchases for coin packs, remove-ads, and starter pack.
class IapService with ChangeNotifier {
  final CoinService coinService;
  final AdService adService;
  final PowerUpService? powerUpService;

  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  bool _available = false;
  bool _loading = false;
  bool _removeAdsOwned = false;
  bool _starterPackPurchased = false;
  DateTime? _starterPackFirstSeen;
  final Map<String, ProductDetails> _products = {};
  String? _lastError;

  bool get isAvailable => _available;
  bool get isLoading => _loading;
  bool get removeAdsOwned => _removeAdsOwned;
  bool get starterPackPurchased => _starterPackPurchased;
  String? get lastError => _lastError;
  Map<String, ProductDetails> get products => Map.unmodifiable(_products);

  bool get isStarterPackOfferActive {
    if (_starterPackPurchased) return false;
    final first = _starterPackFirstSeen;
    if (first == null) return true;
    return DateTime.now().difference(first) < IapConfig.starterPackDuration;
  }

  Duration? get starterPackRemaining {
    if (!isStarterPackOfferActive || _starterPackFirstSeen == null) return null;
    final end = _starterPackFirstSeen!.add(IapConfig.starterPackDuration);
    final left = end.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  IapService({
    required this.coinService,
    required this.adService,
    this.powerUpService,
  });

  Future<void>? _starting;

  /// Connects to the store once; tries again later if it was unavailable.
  Future<void> ensureReady() {
    if (_available) return Future.value();
    return _starting ??= initialize().whenComplete(() => _starting = null);
  }

  Future<void> initialize() async {
    _loading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      _removeAdsOwned = prefs.getBool(PrefsKeys.removeAds) ?? false;
      _starterPackPurchased =
          prefs.getBool(PrefsKeys.starterPackPurchased) ?? false;

      final firstSeenMs = prefs.getInt(PrefsKeys.starterPackFirstSeen);
      if (firstSeenMs == null) {
        _starterPackFirstSeen = DateTime.now();
        await prefs.setInt(
          PrefsKeys.starterPackFirstSeen,
          _starterPackFirstSeen!.millisecondsSinceEpoch,
        );
      } else {
        _starterPackFirstSeen =
            DateTime.fromMillisecondsSinceEpoch(firstSeenMs);
      }

      if (_removeAdsOwned) {
        await adService.setAdsRemoved(true);
      }

      _available = await _iap.isAvailable();
      if (!_available) {
        if (kDebugMode) {
          print('🛒 Store unavailable (simulator / no Play Services)');
        }
        _loading = false;
        notifyListeners();
        return;
      }

      _subscription ??= _iap.purchaseStream.listen(
        _onPurchaseUpdates,
        onError: (Object e) {
          if (kDebugMode) print('🛒 purchaseStream error: $e');
        },
      );

      await _queryProducts();
      await _iap.restorePurchases();
    } catch (e) {
      _lastError = e.toString();
      _available = false;
      if (kDebugMode) print('🛒 IapService init failed: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> _queryProducts() async {
    final response = await _iap.queryProductDetails(IapConfig.allProductIds);
    if (response.error != null && kDebugMode) {
      debugPrint('🛒 queryProductDetails error: ${response.error}');
    }
    _products
      ..clear()
      ..addEntries(
        response.productDetails.map((p) => MapEntry(p.id, p)),
      );
    if (kDebugMode) {
      print('🛒 Products loaded: ${_products.keys.toList()}');
      if (response.notFoundIDs.isNotEmpty) {
        print('🛒 Not found (expected until store setup): ${response.notFoundIDs}');
      }
    }
    notifyListeners();
  }

  String priceLabel(String productId) {
    final product = _products[productId];
    if (product != null) return product.price;
    return _loading ? '…' : 'Indisponible';
  }

  Future<IapPurchaseResult> buy(String productId) async {
    _lastError = null;

    if (productId == IapConfig.removeAds && _removeAdsOwned) {
      return IapPurchaseResult.alreadyOwned;
    }
    if (productId == IapConfig.starterPack && _starterPackPurchased) {
      return IapPurchaseResult.alreadyOwned;
    }
    if (productId == IapConfig.starterPack && !isStarterPackOfferActive) {
      _lastError = 'Offre starter expirée';
      return IapPurchaseResult.productUnavailable;
    }

    if (!_available) {
      // Dev / simulator fallback: do not grant paid content for free.
      _lastError = 'Boutique Google Play indisponible.';
      notifyListeners();
      return IapPurchaseResult.storeUnavailable;
    }

    final product = _products[productId];
    if (product == null) {
      _lastError = 'Article indisponible.';
      notifyListeners();
      return IapPurchaseResult.productUnavailable;
    }

    final param = PurchaseParam(productDetails: product);
    try {
      final started = IapConfig.isNonConsumable(productId)
          ? await _iap.buyNonConsumable(purchaseParam: param)
          : await _iap.buyConsumable(purchaseParam: param);
      if (!started) return IapPurchaseResult.error;
      return IapPurchaseResult.pending;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) print('🛒 buy error: $e');
      notifyListeners();
      return IapPurchaseResult.error;
    }
  }

  Future<void> restorePurchases() async {
    if (!_available) return;
    try {
      await _iap.restorePurchases();
    } catch (e) {
      _lastError = e.toString();
      notifyListeners();
    }
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.pending) {
        continue;
      }

      if (purchase.status == PurchaseStatus.error) {
        _lastError = purchase.error?.message ?? 'Erreur achat';
        notifyListeners();
      } else if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        await _deliver(purchase);
      }

      if (purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }
    }
  }

  Future<void> _deliver(PurchaseDetails purchase) async {
    final id = purchase.productID;
    final prefs = await SharedPreferences.getInstance();

    if (id == IapConfig.removeAds) {
      _removeAdsOwned = true;
      await prefs.setBool(PrefsKeys.removeAds, true);
      await adService.setAdsRemoved(true);
      await AnalyticsService.instance.logPurchase(productId: id);
      notifyListeners();
      return;
    }

    if (id == IapConfig.starterPack) {
      if (_starterPackPurchased &&
          purchase.status == PurchaseStatus.restored) {
        return;
      }
      _starterPackPurchased = true;
      await prefs.setBool(PrefsKeys.starterPackPurchased, true);
      final coins = IapConfig.coinPackAmounts[id] ?? 300;
      await coinService.addCoins(coins, source: 'iap_starter');
      await _grantStarterPowerUps();
      await AnalyticsService.instance.logPurchase(productId: id);
      notifyListeners();
      return;
    }

    final coins = IapConfig.coinPackAmounts[id];
    if (coins != null) {
      // Consumables: grant on purchased; ignore restore duplicates carefully.
      if (purchase.status == PurchaseStatus.purchased) {
        await coinService.addCoins(coins, source: 'iap_$id');
        await AnalyticsService.instance.logPurchase(productId: id);
      }
      notifyListeners();
    }
  }

  Future<void> _grantStarterPowerUps() async {
    final powerUps = powerUpService;
    if (powerUps == null) return;
    for (final entry in IapConfig.starterPackPowerUps.entries) {
      try {
        final type = PowerUpType.fromId(entry.key);
        await powerUps.purchasePowerUp(type, entry.value);
      } catch (_) {
        // Unknown mapping — skip
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}