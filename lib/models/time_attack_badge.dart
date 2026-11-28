/// Collector badges for Time Attack (survive / extend milestones).
enum TimeAttackBadge {
  firstChrono,
  firstExtend,
  tripleExtend,
  twoMinutes,
  fiveExtends,
  threeMinutes,
  chronoLegend,
}

extension TimeAttackBadgeX on TimeAttackBadge {
  String get id {
    switch (this) {
      case TimeAttackBadge.firstChrono:
        return 'ta_first_chrono';
      case TimeAttackBadge.firstExtend:
        return 'ta_first_extend';
      case TimeAttackBadge.tripleExtend:
        return 'ta_triple_extend';
      case TimeAttackBadge.twoMinutes:
        return 'ta_two_minutes';
      case TimeAttackBadge.fiveExtends:
        return 'ta_five_extends';
      case TimeAttackBadge.threeMinutes:
        return 'ta_three_minutes';
      case TimeAttackBadge.chronoLegend:
        return 'ta_chrono_legend';
    }
  }

  String get title {
    switch (this) {
      case TimeAttackBadge.firstChrono:
        return 'Premier Chrono';
      case TimeAttackBadge.firstExtend:
        return 'Encore une fois';
      case TimeAttackBadge.tripleExtend:
        return 'Triple Prolongation';
      case TimeAttackBadge.twoMinutes:
        return '2 Minutes';
      case TimeAttackBadge.fiveExtends:
        return 'Survivant Endurant';
      case TimeAttackBadge.threeMinutes:
        return 'Marathoniste';
      case TimeAttackBadge.chronoLegend:
        return 'Légende du Chrono';
    }
  }

  String get description {
    switch (this) {
      case TimeAttackBadge.firstChrono:
        return 'Survis jusqu\'à la fin du premier chrono.';
      case TimeAttackBadge.firstExtend:
        return 'Prolonge le chrono une première fois.';
      case TimeAttackBadge.tripleExtend:
        return 'Prolonge le chrono 3 fois dans une course.';
      case TimeAttackBadge.twoMinutes:
        return 'Accumule 2 minutes de survie au total.';
      case TimeAttackBadge.fiveExtends:
        return 'Prolonge le chrono 5 fois dans une course.';
      case TimeAttackBadge.threeMinutes:
        return 'Accumule 3 minutes de survie au total.';
      case TimeAttackBadge.chronoLegend:
        return 'Prolonge le chrono 10 fois dans une course.';
    }
  }

  String get emoji {
    switch (this) {
      case TimeAttackBadge.firstChrono:
        return '⏱️';
      case TimeAttackBadge.firstExtend:
        return '➕';
      case TimeAttackBadge.tripleExtend:
        return '🔥';
      case TimeAttackBadge.twoMinutes:
        return '🕑';
      case TimeAttackBadge.fiveExtends:
        return '💪';
      case TimeAttackBadge.threeMinutes:
        return '🏆';
      case TimeAttackBadge.chronoLegend:
        return '👑';
    }
  }

  static TimeAttackBadge? fromId(String id) {
    for (final b in TimeAttackBadge.values) {
      if (b.id == id) return b;
    }
    return null;
  }
}
