import 'package:bhao/models.dart';
import 'package:bhao/money.dart';
import 'package:bhao/scene/scene_state.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> sample() => {
  'price': 39000000,
  'low': 29600000,
  'high': 51300000,
  'start': 17700000,
  'area_rate_price': 40000000,
  'reasons': [
    {'key': 'location', 'label': 'F-11', 'amount': 12000000},
    {'key': 'size', 'label': '10 marla', 'amount': 3400000},
    {'key': 'type', 'label': 'House', 'amount': 1700000},
    {'key': 'bedrooms', 'label': '5 bedrooms', 'amount': 5000000},
    {'key': 'bathrooms', 'label': '5 bathrooms', 'amount': -800000},
  ],
  'similar': [
    {'marla': 10, 'bedrooms': null, 'bathrooms': 5, 'price': 40000000, 'listed': '2019-06'},
  ],
  'note': null,
  'prices_as_of': '2019-07',
};

void main() {
  test('money reads the way people say it', () {
    expect(money(99295798), '9.93 crore');
    expect(money(40000000), '4 crore');
    expect(money(6468901), '65 lakh');
    expect(money(250000), '2.5 lakh');
    expect(money(9970000), '1 crore');
    expect(money(-800000), '8 lakh');
    expect(money(45000), '45 thousand');
  });

  test('plots of 20 marla and more are given in kanal', () {
    expect(plotSize(10), '10 marla');
    expect(plotSize(20), '1 kanal');
    expect(plotSize(50), '2.5 kanal');
  });

  test('the price climbs from the typical home to the estimate', () {
    final estimate = Estimate(sample());
    expect(estimate.priceAfter(0), 17700000);
    expect(estimate.priceAfter(0.5), 23700000);
    expect(estimate.priceAfter(5), estimate.price);
    expect(estimate.similar.single.bedrooms, null);
  });

  test('construction counts every reason once and ends complete', () {
    expect(Build.steps(0), 0);
    expect(Build.steps(1), 5);
    expect(Build.current(0), -1);
    expect(Build.current(1), 4);
    var last = 0.0;
    for (var t = 0.0; t <= 1; t += 0.01) {
      final steps = Build.steps(t);
      expect(steps >= last, true);
      last = steps;
    }
    const home = Home(area: 'F-11', type: HomeType.house, marla: 10, bedrooms: 5, bathrooms: 5);
    final end = Build.at(1, home, 1, 0, 0.8);
    expect([
      end.walls,
      end.roof,
      end.upper,
      end.windows,
      end.tank,
      end.garden,
      end.car,
    ], List.filled(7, 1.0));
    expect(end.crane, 0);
  });

  test('more bedrooms mean more storeys', () {
    expect(storeysFor(HomeType.house, 2), 1);
    expect(storeysFor(HomeType.house, 5), 2);
    expect(storeysFor(HomeType.house, 7), 3);
  });
}
