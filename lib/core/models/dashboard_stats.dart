class DashboardStats {
  const DashboardStats({
    required this.revenueCents,
    required this.investmentCents,
    required this.stockValueCents,
    required this.soldCount,
    required this.profitCents,
    required this.goalCents,
    required this.salesCount,
    required this.productsCount,
    required this.openFiadoCents,
    required this.openServiceOrders,
    required this.activeWarranties,
    required this.opportunitiesCount,
    required this.periodStart,
    required this.periodEnd,
  });

  final int revenueCents;
  final int investmentCents;
  final int stockValueCents;
  final int soldCount;
  final int profitCents;
  final int goalCents;
  final int salesCount;
  final int productsCount;
  final int openFiadoCents;
  final int openServiceOrders;
  final int activeWarranties;
  final int opportunitiesCount;
  final DateTime periodStart;
  final DateTime periodEnd;

  double get goalProgress => goalCents == 0 ? 0 : (profitCents / goalCents).clamp(0, 1);
  double get marginPercent => revenueCents == 0 ? 0 : (profitCents / revenueCents) * 100;

  DashboardStats copyWith({
    int? revenueCents,
    int? investmentCents,
    int? stockValueCents,
    int? soldCount,
    int? profitCents,
    int? goalCents,
    int? salesCount,
    int? productsCount,
    int? openFiadoCents,
    int? openServiceOrders,
    int? activeWarranties,
    int? opportunitiesCount,
    DateTime? periodStart,
    DateTime? periodEnd,
  }) {
    return DashboardStats(
      revenueCents: revenueCents ?? this.revenueCents,
      investmentCents: investmentCents ?? this.investmentCents,
      stockValueCents: stockValueCents ?? this.stockValueCents,
      soldCount: soldCount ?? this.soldCount,
      profitCents: profitCents ?? this.profitCents,
      goalCents: goalCents ?? this.goalCents,
      salesCount: salesCount ?? this.salesCount,
      productsCount: productsCount ?? this.productsCount,
      openFiadoCents: openFiadoCents ?? this.openFiadoCents,
      openServiceOrders: openServiceOrders ?? this.openServiceOrders,
      activeWarranties: activeWarranties ?? this.activeWarranties,
      opportunitiesCount: opportunitiesCount ?? this.opportunitiesCount,
      periodStart: periodStart ?? this.periodStart,
      periodEnd: periodEnd ?? this.periodEnd,
    );
  }
}

class ChartPoint {
  const ChartPoint({required this.label, required this.valueCents});

  final String label;
  final int valueCents;
}
