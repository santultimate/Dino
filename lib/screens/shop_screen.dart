import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/purchase_status.dart';
import '../models/shop_item.dart';
import '../services/iap_service.dart';
import '../services/shop_service.dart';
import '../utils/iap_config.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  @override
  void initState() {
    super.initState();
    final iap = context.read<IapService>();
    WidgetsBinding.instance.addPostFrameCallback((_) => iap.ensureReady());
  }

  @override
  Widget build(BuildContext context) {
    final shopService = Provider.of<ShopService>(context);
    final iap = Provider.of<IapService>(context);

    return Scaffold(
      backgroundColor: Colors.grey[900],
      appBar: AppBar(
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        title: const Text(
          '🏪 Boutique',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (iap.removeAdsOwned)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Chip(
                label: Text('Sans pubs', style: TextStyle(fontSize: 11)),
                backgroundColor: Colors.green,
                labelStyle: TextStyle(color: Colors.white),
                visualDensity: VisualDensity.compact,
              ),
            ),
          Container(
            margin: const EdgeInsets.all(8.0),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.amber.shade700,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.amber.shade300, width: 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.monetization_on,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 4),
                Text(
                  '${shopService.currentCoins}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body:
          shopService.isLoading
              ? const Center(
                child: CircularProgressIndicator(color: Colors.greenAccent),
              )
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (iap.isAvailable &&
                      iap.isStarterPackOfferActive &&
                      !iap.starterPackPurchased)
                    _StarterPackBanner(iap: iap),
                  if (!iap.isAvailable && !iap.isLoading)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Google Play est indisponible pour le moment : seuls les '
                        'articles payables en pièces peuvent être achetés.',
                        style: TextStyle(
                          color: Colors.orange.shade200,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: iap.isAvailable ? () => iap.restorePurchases() : null,
                    icon: const Icon(Icons.restore, color: Colors.white70),
                    label: const Text(
                      'Restaurer les achats',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                  _buildCategorySection(
                    context,
                    shopService,
                    ShopItemType.characterSkin,
                    '🦖 Dinosaures',
                  ),
                  _buildCategorySection(
                    context,
                    shopService,
                    ShopItemType.powerUp,
                    '⚡ Bonus à utiliser en course',
                  ),
                  _buildCategorySection(
                    context,
                    shopService,
                    ShopItemType.decoration,
                    '🎨 Décors',
                  ),
                  _buildCategorySection(
                    context,
                    shopService,
                    ShopItemType.currencyPack,
                    '💰 Packs de pièces',
                  ),
                  _buildCategorySection(
                    context,
                    shopService,
                    ShopItemType.other,
                    '⭐ Offres spéciales',
                  ),
                ],
              ),
    );
  }

  Widget _buildCategorySection(
    BuildContext context,
    ShopService shopService,
    ShopItemType type,
    String categoryName,
  ) {
    var items = shopService.getItemsByType(type);
    final iap = context.read<IapService>();

    if (type == ShopItemType.other) {
      items = items.where((item) {
        if (item.id == 'starter_pack') {
          return iap.isStarterPackOfferActive && !iap.starterPackPurchased;
        }
        if (item.id == 'remove_ads') {
          return !iap.removeAdsOwned;
        }
        return true;
      }).toList();
    }

    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.green.shade800,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.greenAccent, width: 2),
          ),
          child: Text(
            categoryName,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 210,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            itemBuilder: (_, index) {
              final item = items[index];
              return _ShopItemCard(item: item);
            },
          ),
        ),
      ],
    );
  }
}

class _StarterPackBanner extends StatelessWidget {
  final IapService iap;

  const _StarterPackBanner({required this.iap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.deepOrange.shade800, Colors.amber.shade800],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🎁 Pack de départ',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '300 pièces + 4 bonus · ${iap.priceLabel(IapConfig.starterPack)}',
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: () => _buyIap(context, IapConfig.starterPack),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.deepOrange.shade900,
            ),
            child: const Text('Acheter maintenant'),
          ),
        ],
      ),
    );
  }
}

Future<void> _buyIap(BuildContext context, String productId) async {
  final iap = context.read<IapService>();
  final result = await iap.buy(productId);
  if (!context.mounted) return;

  final msg = switch (result) {
    IapPurchaseResult.success => 'Achat réussi !',
    IapPurchaseResult.pending => 'Achat en cours…',
    IapPurchaseResult.storeUnavailable =>
      'Google Play est indisponible. Réessaie plus tard.',
    IapPurchaseResult.productUnavailable =>
      'Cet article est indisponible pour le moment.',
    IapPurchaseResult.alreadyOwned => 'Déjà possédé / restauré.',
    IapPurchaseResult.cancelled => 'Achat annulé.',
    IapPurchaseResult.error => 'L\'achat n\'a pas abouti. Réessaie.',
  };

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor:
          result == IapPurchaseResult.pending ||
                  result == IapPurchaseResult.success ||
                  result == IapPurchaseResult.alreadyOwned
              ? Colors.green
              : Colors.red,
    ),
  );
}

class _ShopItemCard extends StatelessWidget {
  final ShopItem item;

  const _ShopItemCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final shopService = Provider.of<ShopService>(context);
    final iap = Provider.of<IapService>(context);
    final isPowerUp = item.type == ShopItemType.powerUp;
    final invCount = isPowerUp ? shopService.inventoryCountFor(item.id) : 0;
    final isOwned = !isPowerUp &&
        (item.id == 'remove_ads'
            ? iap.removeAdsOwned
            : item.id == 'starter_pack'
            ? iap.starterPackPurchased
            : shopService.isItemOwned(item.id));
    final isSelected =
        shopService.selectedSkin == item.id ||
        shopService.selectedBackground == item.id;

    final priceText = item.isIap
        ? iap.priceLabel(item.iapProductId!)
        : isOwned
        ? (isSelected ? 'ÉQUIPÉ' : 'POSSÉDÉ')
        : isPowerUp
        ? '${item.price} 💰 (x${(item.effectParameters?['inventory_qty'] as int?) ?? 1})'
        : '${item.price} 💰';

    return GestureDetector(
      onTap: () async {
        if (item.isIap) {
          if (isOwned) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Déjà possédé.')),
            );
            return;
          }
          await _buyIap(context, item.iapProductId!);
          return;
        }

        if (isOwned && !isPowerUp) {
          await shopService.selectItem(item.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${item.name} sélectionné !'),
                backgroundColor: Colors.green,
              ),
            );
          }
        } else {
          final result = await shopService.attemptPurchase(item.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(_purchaseMessage(result, invCount)),
                backgroundColor:
                    result == PurchaseStatus.success
                        ? Colors.green
                        : Colors.red,
              ),
            );
          }
        }
      },
      child: Container(
        width: 160,
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.grey.shade800,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                isSelected
                    ? Colors.greenAccent
                    : isOwned
                    ? Colors.green
                    : Colors.grey.shade600,
            width: 3,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 60,
                  width: 60,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.grey.shade700,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: _shopIcon(item),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    item.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    isPowerUp
                        ? '${item.description}\nStock: $invCount'
                        : item.description,
                    style: const TextStyle(fontSize: 11, color: Colors.white70),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color:
                        isOwned
                            ? Colors.green.shade700
                            : item.isIap
                            ? Colors.blue.shade700
                            : Colors.amber.shade700,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isOwned && !item.isIap && !isPowerUp
                        ? (isSelected ? 'ÉQUIPÉ' : 'POSSÉDÉ')
                        : priceText,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            if (item.isNew)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'NOUVEAU',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _shopIcon(ShopItem item) {
    return Image.asset(
      item.iconAsset,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade600,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.image, color: Colors.white, size: 30),
        );
      },
    );
  }

  String _purchaseMessage(PurchaseStatus status, int invBefore) {
    switch (status) {
      case PurchaseStatus.success:
        return item.type == ShopItemType.powerUp
            ? '${item.name} ajouté à l\'inventaire !'
            : 'Achat réussi ! ${item.name} ajouté.';
      case PurchaseStatus.alreadyOwned:
        return 'Vous possédez déjà ${item.name}.';
      case PurchaseStatus.notEnoughCoins:
        return 'Pièces insuffisantes. Il vous faut ${item.price} pièces.';
      case PurchaseStatus.requiresIap:
        return 'Cet article s\'achète avec Google Play.';
      case PurchaseStatus.storeUnavailable:
        return 'Google Play est indisponible.';
      case PurchaseStatus.pending:
        return 'Achat en cours…';
      case PurchaseStatus.failed:
        return 'Erreur lors de l\'achat. Veuillez réessayer.';
    }
  }
}
