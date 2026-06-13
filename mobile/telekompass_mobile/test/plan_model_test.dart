import 'package:flutter_test/flutter_test.dart';
import 'package:telekompass_mobile/models/plan.dart';

void main() {
  test('plan model parses backend response with nested operator and string amounts', () {
    final plan = Plan.fromJson({
      'id': 'plan-1',
      'operator_id': 'op-1',
      'name': 'Demo Plan',
      'plan_type': 'postpaid',
      'data_gb': 20,
      'minutes': 1000,
      'sms': 250,
      'base_price': '349.90',
      'first_month_discount': '50.00',
      'contract_months': 12,
      'valid_until': '2026-07-11T20:49:58.872075Z',
      'operator': {
        'id': 'op-1',
        'slug': 'turkcell',
        'name': 'Turkcell',
        'logo_url': null,
      },
      'hidden_costs': [
        {
          'cost_type': 'Hat Aktivasyonu',
          'amount': '39.90',
          'description': 'Yeni hat acilis ucreti',
          'applies_when': 'Sadece ilk ay',
        },
      ],
    });

    expect(plan.operatorName, 'Turkcell');
    expect(plan.hiddenCosts.first.amount, 39.9);
    expect(plan.type, 'postpaid');
  });
}
