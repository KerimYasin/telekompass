import 'package:equatable/equatable.dart';

import '../config/plan_category_rules.dart';
import '../utils/format_helper.dart';

class Plan extends Equatable {
  final String id;
  final String operatorId;
  final String operatorName;
  final String name;
  final String type; // postpaid, prepaid, business
  final double dataGb;
  final int minutes;
  final int sms;
  final double basePrice;
  final double? firstMonthDiscount;
  final int? contractMonths;
  final DateTime? validUntil;
  final List<HiddenCost> hiddenCosts;
  final bool isUnlimitedData;
  final double setupFee;
  final double cancellationFee;
  final String? sourceUrl;
  /// Faturalama periyodu: 'daily' | 'weekly' | 'monthly'
  final String billingPeriod;

  const Plan({
    required this.id,
    required this.operatorId,
    required this.operatorName,
    required this.name,
    required this.type,
    required this.dataGb,
    required this.minutes,
    required this.sms,
    required this.basePrice,
    this.firstMonthDiscount,
    this.contractMonths,
    this.validUntil,
    this.hiddenCosts = const [],
    this.isUnlimitedData = false,
    this.setupFee = 0.0,
    this.cancellationFee = 0.0,
    this.sourceUrl,
    this.billingPeriod = 'monthly',
  });

  factory Plan.fromJson(Map<String, dynamic> json) {
    final operator = json['operator'];

    return Plan(
      id: '${json['id']}',
      operatorId: '${json['operator_id']}',
      operatorName: operator is Map<String, dynamic>
          ? (operator['name'] as String? ?? 'Unknown')
          : (json['operator_name'] as String? ?? 'Unknown'),
      name: json['name'] as String? ?? '',
      type: json['type'] as String? ?? json['plan_type'] as String? ?? 'postpaid',
      dataGb: _asDouble(json['data_gb']),
      minutes: _asInt(json['minutes']),
      sms: _asInt(json['sms']),
      basePrice: _asDouble(json['base_price']),
      firstMonthDiscount: _asNullableDouble(json['first_month_discount']),
      contractMonths: _asNullableInt(json['contract_months']),
      validUntil: json['valid_until'] != null
          ? DateTime.parse(json['valid_until'] as String)
          : null,
      hiddenCosts:
          (json['hidden_costs'] as List<dynamic>?)
              ?.map((e) => HiddenCost.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      isUnlimitedData: json['is_unlimited_data'] as bool? ?? false,
      setupFee: _asDouble(json['setup_fee']),
      cancellationFee: _asDouble(json['cancellation_fee']),
      sourceUrl: json['source_url'] as String?,
      billingPeriod: json['billing_period'] as String? ?? 'monthly',
    );
  }

  static double _asDouble(dynamic value) {
    if (value == null) {
      return 0.0;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString()) ?? 0.0;
  }

  static double? _asNullableDouble(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString());
  }

  static int _asInt(dynamic value) {
    if (value == null) {
      return 0;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value.toString()) ?? 0;
  }

  static int? _asNullableInt(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(value.toString());
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'operator_id': operatorId,
    'name': name,
    'type': type,
    'data_gb': dataGb,
    'minutes': minutes,
    'sms': sms,
    'base_price': basePrice,
    'first_month_discount': firstMonthDiscount,
    'contract_months': contractMonths,
    'valid_until': validUntil?.toIso8601String(),
    'is_unlimited_data': isUnlimitedData,
    'setup_fee': setupFee,
    'cancellation_fee': cancellationFee,
    'source_url': sourceUrl,
  };

  // Periyota göre minimum makul fiyat eşikleri (₺)
  static const Map<String, double> _minPriceByPeriod = {
    'daily': 1.0,
    'weekly': 5.0,
    'monthly': 15.0,
  };
  static const double _maxPrice = 5000.0;

  /// Fiyat veri tabanında veya CSV'de hatalı girilmiş görünüyorsa true döner.
  bool get hasPriceAnomaly {
    final floor =
        _minPriceByPeriod[billingPeriod] ?? _minPriceByPeriod['monthly']!;
    return basePrice < floor || basePrice > _maxPrice;
  }

  /// Fiyat_TL eşiği (₺) — CSV/API `base_price` alanı ile eşleşir.
  static const double priceCategoryThreshold =
      PlanCategoryRules.priceCategoryThreshold;

  /// Monthly effective cost after discount if applicable
  double get effectivePrice {
    if (firstMonthDiscount != null) {
      return basePrice - firstMonthDiscount!;
    }
    return basePrice;
  }

  /// Superbox / Turbobox paketleri fiyatına bakılmaksızın özel tarifededir.
  bool get isForceSpecialTariffPlan =>
      PlanCategoryRules.isForceSpecialTariffPlan(name);

  /// Premium Turkcell aileleri — fiyat <=450 olsa bile ana tarifededir.
  bool get isForceMainTariffPlan =>
      PlanCategoryRules.isForceMainTariffPlan(name);

  /// Kara liste — API'de gösterilmez (Uzaklar 1 GB @ 3900 TL vb.).
  bool get isBlacklistedPlan {
    final n = name.trim().toLowerCase().replaceAll('ı', 'i');
    if (n == 'uzaklar 1 gb') return true;
    if (basePrice == 3900 && n.contains('uzaklar') && n.contains('1 gb')) {
      return true;
    }
    return false;
  }

  /// Ana Tarife: Fiyat_TL > 450, force-main aile veya Superbox/Turbobox değil
  bool get isMainTariff =>
      PlanCategoryRules.isMainTariff(name, basePrice);

  /// Özel Tarifeler: Fiyat_TL <= 450 veya Superbox/Turbobox (force-main hariç)
  bool get isSpecialTariff =>
      PlanCategoryRules.isSpecialTariff(name, basePrice);

  /// Total cost if you consider hidden costs
  double get totalCost {
    var total = effectivePrice;
    for (var cost in hiddenCosts) {
      total += cost.amount;
    }
    return total;
  }

  /// Is plan unlimited?
  bool get isUnlimited =>
      isUnlimitedData ||
      isUnlimitedQuota(minutes) ||
      isUnlimitedQuota(sms);

  /// Total one-time costs (setup etc.)
  double get totalOneTimeCost => setupFee;

  @override
  List<Object?> get props => [
    id,
    operatorId,
    name,
    type,
    dataGb,
    minutes,
    sms,
    basePrice,
    firstMonthDiscount,
    contractMonths,
    validUntil,
    hiddenCosts,
    isUnlimitedData,
    setupFee,
    cancellationFee,
    sourceUrl,
    billingPeriod,
  ];
}

class HiddenCost extends Equatable {
  final String costType;
  final double amount;
  final String appliresWhen;
  final String? description;

  const HiddenCost({
    required this.costType,
    required this.amount,
    required this.appliresWhen,
    this.description,
  });

  factory HiddenCost.fromJson(Map<String, dynamic> json) {
    return HiddenCost(
      costType: json['cost_type'] as String? ?? '',
      amount: _asHiddenCostDouble(json['amount']),
      appliresWhen: json['applies_when'] as String? ?? '',
      description: json['description'] as String?,
    );
  }

  static double _asHiddenCostDouble(dynamic value) {
    if (value == null) {
      return 0.0;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString()) ?? 0.0;
  }

  Map<String, dynamic> toJson() => {
    'cost_type': costType,
    'amount': amount,
    'applies_when': appliresWhen,
  };

  @override
  List<Object?> get props => [costType, amount, appliresWhen];
}
