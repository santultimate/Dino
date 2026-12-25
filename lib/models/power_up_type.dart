// models/power_up_type.dart

/// Ids and pictures are historical (they key the saved stock); the effects are
/// those of [displayName], see RunEngine.
enum PowerUpType {
  healthBoost(
    'Ralenti',
    'health_boost',
    'assets/images/power_up_health.png',
  ),
  speedBoost(
    'Double saut',
    'speed_boost',
    'assets/images/power_up_speed.png',
  ),
  damageBoost(
    'Invincible',
    'damage_boost',
    'assets/images/power_up_damage.png',
  ),
  shield('Bouclier', 'shield', 'assets/images/power_up_shield.png'),
  doubleCoins(
    'Pièces x2',
    'double_coins',
    'assets/images/power_up_coins.png',
  );

  final String displayName;
  final String id;
  final String iconPath;

  const PowerUpType(this.displayName, this.id, this.iconPath);

  static PowerUpType fromId(String id) {
    return values.firstWhere(
      (type) => type.id == id,
      orElse: () => throw ArgumentError('Unknown PowerUpType id: $id'),
    );
  }

  static List<Map<String, dynamic>> get allAsMap =>
      values.map((type) => type.toMap()).toList();

  Map<String, dynamic> toMap() => {
    'displayName': displayName,
    'id': id,
    'iconPath': iconPath,
  };

  @override
  String toString() => displayName;
}
