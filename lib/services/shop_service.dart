import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/power_up_type.dart';
import '../models/purchase_status.dart';
import '../models/shop_item.dart';
import '../utils/iap_config.dart';
import '../utils/prefs_keys.dart';
import 'coin_service.dart';
import 'power_up_service.dart';

/// Cosmetics / power-up shop. Coins always go through [CoinService].
class ShopService extends ChangeNotifier {
  final CoinService coinService;
  final PowerUpService powerUpService;

  List<ShopItem> _items = [];
  List<String> _ownedItems = [];
  String? _selectedSkin;
  String? _selectedBackground;
  bool _isLoading = false;

  List<ShopItem> get items => _items;
  List<String> get ownedItems => _ownedItems;
  String? get selectedSkin => _selectedSkin;
  String? get selectedBackground => _selectedBackground;
  bool get isLoading => _isLoading || coinService.isLoading;
  int get currentCoins => coinService.currentCoins;

  String get selectedBackgroundAsset {
    switch (_selectedBackground) {
      case 'bg_night':
        return 'assets/images/background_night.png';
      case 'bg_sunset':
        return 'assets/images/background_sunset.png';
      case 'bg_cyber':
        return 'assets/images/background_cyber.png';
      case 'bg_classic':
      default:
        return 'assets/images/background.png';
    }
  }

  /// Maps shop power-up catalog ids → runtime [PowerUpType] inventory.
  static const Map<String, PowerUpType> powerUpInventoryMap = {
    'shield': PowerUpType.shield,
    'double_jump': PowerUpType.speedBoost,
    'slow_motion': PowerUpType.healthBoost,
    'magnet': PowerUpType.doubleCoins,
    'invincibility': PowerUpType.damageBoost,
  };

  ShopService({
    required this.coinService,
    required this.powerUpService,
  }) {
    _initializeShop();
    coinService.addListener(_onCoinsChanged);
    _loadUserData();
  }

  void _onCoinsChanged() => notifyListeners();

  void _initializeShop() {
    _items = [
      // SKINS
      const ShopItem(
        id: 'dino_classic',
        name: 'Dino Classique',
        description: 'Le dinosaure original',
        iconAsset: 'assets/images/dino.png',
        price: 0,
        type: ShopItemType.characterSkin,
        status: ShopItemStatus.equipped,
        isNew: false,
      ),
      const ShopItem(
        id: 'dino_golden',
        name: 'Dino Doré',
        description: 'Un dinosaure brillant et précieux',
        iconAsset: 'assets/images/dino_skin_golden.png',
        price: 600,
        type: ShopItemType.characterSkin,
        status: ShopItemStatus.locked,
        isNew: true,
      ),
      const ShopItem(
        id: 'dino_neon',
        name: 'Dino Néon',
        description: 'Un dinosaure aux couleurs vives',
        iconAsset: 'assets/images/dino_skin_neon.png',
        price: 350,
        type: ShopItemType.characterSkin,
        status: ShopItemStatus.locked,
        isNew: false,
      ),
      const ShopItem(
        id: 'dino_robot',
        name: 'Dino Robot',
        description: 'Un dinosaure mécanique futuriste',
        iconAsset: 'assets/images/dino_skin_robot.png',
        price: 900,
        type: ShopItemType.characterSkin,
        status: ShopItemStatus.locked,
        isNew: true,
      ),
      const ShopItem(
        id: 'dino_ghost',
        name: 'Dino Fantôme',
        description: 'Un dinosaure spectral mystérieux',
        iconAsset: 'assets/images/dino_skin_ghost.png',
        price: 1400,
        type: ShopItemType.characterSkin,
        status: ShopItemStatus.locked,
        isNew: false,
      ),

      // POWER-UPS (consumable inventory — recurring sink)
      const ShopItem(
        id: 'double_jump',
        name: 'Double Saut x3',
        description: '3 charges de boost de vitesse',
        iconAsset: 'assets/images/power_up_speed.png',
        price: 220,
        type: ShopItemType.powerUp,
        status: ShopItemStatus.locked,
        isNew: false,
        effectParameters: {'inventory_qty': 3, 'type': 'double_jump'},
      ),
      const ShopItem(
        id: 'shield',
        name: 'Bouclier x3',
        description: '3 charges de bouclier',
        iconAsset: 'assets/images/power_up_shield.png',
        price: 180,
        type: ShopItemType.powerUp,
        status: ShopItemStatus.locked,
        isNew: false,
        effectParameters: {'inventory_qty': 3, 'type': 'shield'},
      ),
      const ShopItem(
        id: 'slow_motion',
        name: 'Ralenti x2',
        description: '2 charges de ralenti / santé',
        iconAsset: 'assets/images/power_up_health.png',
        price: 280,
        type: ShopItemType.powerUp,
        status: ShopItemStatus.locked,
        isNew: true,
        effectParameters: {'inventory_qty': 2, 'type': 'slow_motion'},
      ),
      const ShopItem(
        id: 'magnet',
        name: 'Aimant x3',
        description: '3 charges double pièces',
        iconAsset: 'assets/images/power_up_coins.png',
        price: 200,
        type: ShopItemType.powerUp,
        status: ShopItemStatus.locked,
        isNew: false,
        effectParameters: {'inventory_qty': 3, 'type': 'magnet'},
      ),
      const ShopItem(
        id: 'invincibility',
        name: 'Invincibilité x2',
        description: '2 charges de boost dégâts',
        iconAsset: 'assets/images/power_up_damage.png',
        price: 450,
        type: ShopItemType.powerUp,
        status: ShopItemStatus.locked,
        isNew: true,
        effectParameters: {'inventory_qty': 2, 'type': 'invincibility'},
      ),

      // BACKGROUNDS
      const ShopItem(
        id: 'bg_classic',
        name: 'Fond Classique',
        description: 'Le fond original du jeu',
        iconAsset: 'assets/images/background.png',
        price: 0,
        type: ShopItemType.decoration,
        status: ShopItemStatus.equipped,
        isNew: false,
      ),
      const ShopItem(
        id: 'bg_night',
        name: 'Fond Nocturne',
        description: 'Un fond sombre et mystérieux',
        iconAsset: 'assets/images/background_night.png',
        price: 120,
        type: ShopItemType.decoration,
        status: ShopItemStatus.locked,
        isNew: false,
      ),
      const ShopItem(
        id: 'bg_sunset',
        name: 'Fond Coucher de Soleil',
        description: 'Un fond aux couleurs chaudes',
        iconAsset: 'assets/images/background_sunset.png',
        price: 180,
        type: ShopItemType.decoration,
        status: ShopItemStatus.locked,
        isNew: true,
      ),
      const ShopItem(
        id: 'bg_cyber',
        name: 'Fond Cyberpunk',
        description: 'Un fond futuriste et coloré',
        iconAsset: 'assets/images/background_cyber.png',
        price: 350,
        type: ShopItemType.decoration,
        status: ShopItemStatus.locked,
        isNew: true,
      ),

      // IAP COIN PACKS — never free (closes price:0 exploit)
      ShopItem(
        id: 'coin_pack_small',
        name: 'Pack 100 Pièces',
        description: '100 pièces (achat réel)',
        iconAsset: 'assets/images/coins_pack.png',
        price: -1,
        currencyValue: 100,
        iapProductId: IapConfig.coins100,
        fallbackPriceLabel: IapConfig.fallbackPriceLabels[IapConfig.coins100],
        type: ShopItemType.currencyPack,
        status: ShopItemStatus.locked,
        isNew: false,
      ),
      ShopItem(
        id: 'coin_pack_medium',
        name: 'Pack 500 Pièces',
        description: '500 pièces (achat réel)',
        iconAsset: 'assets/images/coins_pack.png',
        price: -1,
        currencyValue: 500,
        iapProductId: IapConfig.coins500,
        fallbackPriceLabel: IapConfig.fallbackPriceLabels[IapConfig.coins500],
        type: ShopItemType.currencyPack,
        status: ShopItemStatus.locked,
        isNew: false,
      ),
      ShopItem(
        id: 'coin_pack_large',
        name: 'Pack 1000 Pièces',
        description: '1000 pièces (achat réel)',
        iconAsset: 'assets/images/coins_pack.png',
        price: -1,
        currencyValue: 1000,
        iapProductId: IapConfig.coins1000,
        fallbackPriceLabel: IapConfig.fallbackPriceLabels[IapConfig.coins1000],
        type: ShopItemType.currencyPack,
        status: ShopItemStatus.locked,
        isNew: true,
      ),

      // REMOVE ADS (~€3.99 positioning)
      ShopItem(
        id: 'remove_ads',
        name: 'Supprimer les pubs',
        description: 'Plus aucune publicité — offre unique',
        iconAsset: 'assets/images/power_up_shield.png',
        price: -1,
        iapProductId: IapConfig.removeAds,
        fallbackPriceLabel: IapConfig.fallbackPriceLabels[IapConfig.removeAds],
        type: ShopItemType.other,
        status: ShopItemStatus.locked,
        isNew: true,
      ),

      // STARTER PACK (time-limited UI; purchase via IAP)
      ShopItem(
        id: 'starter_pack',
        name: 'Pack Starter',
        description: '300 pièces + power-ups — offre limitée',
        iconAsset: 'assets/images/coins_pack.png',
        price: -1,
        currencyValue: 300,
        iapProductId: IapConfig.starterPack,
        fallbackPriceLabel:
            IapConfig.fallbackPriceLabels[IapConfig.starterPack],
        type: ShopItemType.other,
        status: ShopItemStatus.locked,
        isNew: true,
      ),
    ];

    _ownedItems = ['dino_classic', 'bg_classic'];
    _selectedSkin = 'dino_classic';
    _selectedBackground = 'bg_classic';
  }

  Future<void> _loadUserData() async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      _ownedItems =
          prefs.getStringList(PrefsKeys.ownedItems) ??
          ['dino_classic', 'bg_classic'];
      if (!_ownedItems.contains('dino_classic')) {
        _ownedItems.add('dino_classic');
      }
      if (!_ownedItems.contains('bg_classic')) {
        _ownedItems.add('bg_classic');
      }
      _selectedSkin =
          prefs.getString(PrefsKeys.selectedItem) ?? 'dino_classic';
      _selectedBackground =
          prefs.getString(PrefsKeys.selectedBackground) ?? 'bg_classic';

      await powerUpService.initialize();
    } catch (e) {
      if (kDebugMode) print('Erreur chargement boutique: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _saveUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(PrefsKeys.ownedItems, _ownedItems);
      await prefs.setString(
        PrefsKeys.selectedItem,
        _selectedSkin ?? 'dino_classic',
      );
      await prefs.setString(
        PrefsKeys.selectedBackground,
        _selectedBackground ?? 'bg_classic',
      );
    } catch (e) {
      if (kDebugMode) print('Erreur sauvegarde boutique: $e');
    }
  }

  List<ShopItem> getItemsByType(ShopItemType type) {
    return _items.where((item) => item.type == type).toList();
  }

  bool isItemOwned(String itemId) {
    if (itemId == 'remove_ads') return false; // handled by IapService
    if (powerUpInventoryMap.containsKey(itemId)) return false;
    return _ownedItems.contains(itemId);
  }

  int inventoryCountFor(String itemId) {
    final type = powerUpInventoryMap[itemId];
    if (type == null) return 0;
    return powerUpService.ownedPowerUps[type] ?? 0;
  }

  /// Soft-currency purchase only. IAP items return [PurchaseStatus.requiresIap].
  Future<PurchaseStatus> attemptPurchase(String itemId) async {
    final item = _items.firstWhere((item) => item.id == itemId);

    if (item.isIap) {
      return PurchaseStatus.requiresIap;
    }

    // Free defaults (classic skin / bg) — equip only, never grant currency.
    if (item.price <= 0) {
      if (item.type == ShopItemType.characterSkin ||
          item.type == ShopItemType.decoration) {
        if (!_ownedItems.contains(itemId)) {
          _ownedItems.add(itemId);
          await _saveUserData();
        }
        await selectItem(itemId);
        return PurchaseStatus.success;
      }
      return PurchaseStatus.failed;
    }

    if (item.type == ShopItemType.currencyPack) {
      // Hard block: coin packs must never be soft-currency purchasable.
      return PurchaseStatus.requiresIap;
    }

    if (item.type != ShopItemType.powerUp && _ownedItems.contains(itemId)) {
      return PurchaseStatus.alreadyOwned;
    }

    if (!coinService.canAfford(item.price)) {
      return PurchaseStatus.notEnoughCoins;
    }

    final spent = await coinService.spendCoins(item.price, reason: 'shop_$itemId');
    if (!spent) return PurchaseStatus.notEnoughCoins;

    if (item.type == ShopItemType.powerUp) {
      final type = powerUpInventoryMap[itemId];
      final qty = (item.effectParameters?['inventory_qty'] as int?) ?? 1;
      if (type != null) {
        await powerUpService.purchasePowerUp(type, qty);
      }
      notifyListeners();
      return PurchaseStatus.success;
    }

    _ownedItems.add(itemId);
    if (item.type == ShopItemType.characterSkin) {
      _selectedSkin = itemId;
    } else if (item.type == ShopItemType.decoration) {
      _selectedBackground = itemId;
    }

    await _saveUserData();
    notifyListeners();
    return PurchaseStatus.success;
  }

  Future<void> selectItem(String itemId) async {
    final item = _items.firstWhere((item) => item.id == itemId);

    if (item.type == ShopItemType.characterSkin) {
      _selectedSkin = itemId;
    } else if (item.type == ShopItemType.decoration) {
      _selectedBackground = itemId;
    }

    await _saveUserData();
    notifyListeners();
  }

  Future<void> addCoins(int amount, {String source = 'gameplay'}) async {
    await coinService.addCoins(amount, source: source);
  }

  Future<bool> spendCoins(int amount, {String reason = 'purchase'}) {
    return coinService.spendCoins(amount, reason: reason);
  }

  ShopItem? getItemById(String itemId) {
    try {
      return _items.firstWhere((item) => item.id == itemId);
    } catch (_) {
      return null;
    }
  }

  List<ShopItem> getOwnedItems() {
    return _items.where((item) => _ownedItems.contains(item.id)).toList();
  }

  List<ShopItem> getAvailableItems() {
    return _items
        .where(
          (item) =>
              item.isIap ||
              _ownedItems.contains(item.id) ||
              coinService.canAfford(item.price),
        )
        .toList();
  }

  @override
  void dispose() {
    coinService.removeListener(_onCoinsChanged);
    super.dispose();
  }
}