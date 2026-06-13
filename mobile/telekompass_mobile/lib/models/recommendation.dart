import 'package:equatable/equatable.dart';



/// Kim için tarife aranıyor?

enum TargetAudience {

  standart('standart', 'Standart'),

  ogrenci('ogrenci', 'Öğrenci / Genç'),

  cocuk('cocuk', 'Çocuk'),

  emekli('emekli', 'Emekli'),

  kamu('kamu', 'Kamu / Öğretmen'),

  yurtDisi('yurt_disi', 'Yurt Dışı');



  final String value;

  final String label;



  const TargetAudience(this.value, this.label);



  static TargetAudience fromValue(String value) {

    return TargetAudience.values.firstWhere(

      (e) => e.value == value,

      orElse: () => TargetAudience.standart,

    );

  }

}



/// İsteğe bağlı kullanım tercihleri (çoklu seçim).

enum UsagePreference {

  sosyal('sosyal', 'Sosyal medya yoğun'),

  prime('prime', 'Prime / Netflix'),

  evInternet('ev_internet', 'Ev interneti / modem'),

  aile('aile', 'Aile / 2 hat');



  final String value;

  final String label;



  const UsagePreference(this.value, this.label);



  static UsagePreference? fromValue(String value) {

    for (final p in UsagePreference.values) {

      if (p.value == value) return p;

    }

    return null;

  }

}



/// POST /api/v1/recommendations için istek gövdesi

class RecommendationRequest extends Equatable {

  final String targetAudience;

  final bool isNewCustomer;

  final double currentMonthlyBill;

  final int monthsRemainingInContract;

  final double estimatedCancellationFee;

  final bool isUsageFilterActive;

  final double? minDataGb;

  final int? minMinutes;

  final int? minSms;

  final List<String> usagePreferences;



  const RecommendationRequest({

    required this.targetAudience,

    required this.isNewCustomer,

    required this.currentMonthlyBill,

    required this.monthsRemainingInContract,

    required this.estimatedCancellationFee,

    this.isUsageFilterActive = false,

    this.minDataGb,

    this.minMinutes,

    this.minSms,

    this.usagePreferences = const [],

  });



  Map<String, dynamic> toJson() => {

    'target_audience': targetAudience,

    'is_new_customer': isNewCustomer,

    'current_monthly_bill': currentMonthlyBill,

    'months_remaining_in_contract': monthsRemainingInContract,

    'estimated_cancellation_fee': estimatedCancellationFee,

    'is_usage_filter_active': isUsageFilterActive,

    if (isUsageFilterActive && minDataGb != null) 'min_data_gb': minDataGb,

    if (isUsageFilterActive && minMinutes != null) 'min_minutes': minMinutes,

    if (isUsageFilterActive && minSms != null) 'min_sms': minSms,

    if (usagePreferences.isNotEmpty) 'usage_preferences': usagePreferences,

  };



  @override

  List<Object?> get props => [

    targetAudience,

    isNewCustomer,

    currentMonthlyBill,

    monthsRemainingInContract,

    estimatedCancellationFee,

    isUsageFilterActive,

    minDataGb,

    minMinutes,

    minSms,

    usagePreferences,

  ];

}



/// API'den dönen tek bir tarife önerisi

class RecommendationResult extends Equatable {

  final int id;

  final String name;

  final String operatorName;

  final String operatorSlug;

  final double dataGb;

  final int minutes;

  final int sms;

  final bool isUnlimitedData;

  final double monthlyPrice;

  final String targetAudience;

  final bool isAdvantageousForSwitch;

  final double savingsVsCurrent;

  final double totalCostWithCancellation;



  const RecommendationResult({

    required this.id,

    required this.name,

    required this.operatorName,

    required this.operatorSlug,

    required this.dataGb,

    required this.minutes,

    required this.sms,

    this.isUnlimitedData = false,

    required this.monthlyPrice,

    required this.targetAudience,

    required this.isAdvantageousForSwitch,

    required this.savingsVsCurrent,

    required this.totalCostWithCancellation,

  });



  factory RecommendationResult.fromJson(Map<String, dynamic> json) {

    final rawId = json['plan_id'] ?? json['id'] ?? 0;

    int parsedId = 0;

    if (rawId is int) {

      parsedId = rawId;

    } else {

      parsedId = rawId.toString().hashCode.abs();

    }



    final isUnlimited = json['is_unlimited_data'] as bool? ?? false;

    final rawDataGb = json['data_gb'];

    final dataGb = isUnlimited ? 0.0 : _asDouble(rawDataGb);



    return RecommendationResult(

      id: parsedId,

      name: json['plan_name'] as String? ?? json['name'] as String? ?? '',

      operatorName: json['operator_name'] as String? ?? 'Bilinmiyor',

      operatorSlug: '',

      dataGb: dataGb,

      minutes: _asInt(json['minutes']),

      sms: _asInt(json['sms']),

      isUnlimitedData: isUnlimited,

      monthlyPrice: _asDouble(

        json['effective_monthly_cost'] ??

            json['monthly_price'] ??

            json['base_price'],

      ),

      targetAudience: json['target_audience'] as String? ?? 'standart',

      isAdvantageousForSwitch: json['is_advantageous'] as bool? ?? false,

      savingsVsCurrent: _asDouble(json['savings_vs_current']),

      totalCostWithCancellation:

          _asDouble(json['total_cost_with_cancellation_fee'] ??

              json['total_cost_with_cancellation']),

    );

  }



  static double _asDouble(dynamic v) {

    if (v == null) return 0.0;

    if (v is num) return v.toDouble();

    return double.tryParse(v.toString()) ?? 0.0;

  }



  static int _asInt(dynamic v) {

    if (v == null) return 0;

    if (v is int) return v;

    if (v is num) return v.toInt();

    return int.tryParse(v.toString()) ?? 0;

  }



  @override

  List<Object?> get props => [

    id,

    name,

    operatorName,

    dataGb,

    minutes,

    sms,

    isUnlimitedData,

    monthlyPrice,

    isAdvantageousForSwitch,

    savingsVsCurrent,

  ];

}

