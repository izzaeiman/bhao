/// The three kinds of home the data has enough of. [label] is the name the API uses.
enum HomeType {
  house('House'),
  flat('Flat'),
  farm('Farm house');

  const HomeType(this.label);
  final String label;
}

class Home {
  const Home({
    required this.area,
    required this.type,
    required this.marla,
    required this.bedrooms,
    required this.bathrooms,
  });

  final String area;
  final HomeType type;
  final double marla;
  final int bedrooms;
  final int bathrooms;

  Home copyWith({String? area, HomeType? type, double? marla, int? bedrooms, int? bathrooms}) =>
      Home(
        area: area ?? this.area,
        type: type ?? this.type,
        marla: marla ?? this.marla,
        bedrooms: bedrooms ?? this.bedrooms,
        bathrooms: bathrooms ?? this.bathrooms,
      );

  Map<String, Object> toJson() => {
    'area': area,
    'type': type.label,
    'marla': marla,
    'bedrooms': bedrooms,
    'bathrooms': bathrooms,
  };
}

class Area {
  Area(this.name, Map<String, dynamic> json)
    : latitude = (json['latitude'] as num).toDouble(),
      listings = (json['listings'] as Map).values.fold(0, (sum, n) => sum + (n as int));

  final String name;
  final double latitude;
  final int listings;
}

class Limits {
  Limits(Map<String, dynamic> json)
    : marla = _pair(json['marla']),
      bedrooms = _pair(json['bedrooms']),
      bathrooms = _pair(json['bathrooms']),
      typicalMarla = (json['typical']['marla'] as num).toDouble(),
      typicalBedrooms = (json['typical']['bedrooms'] as num).round(),
      typicalBathrooms = (json['typical']['bathrooms'] as num).round();

  final (int, int) marla, bedrooms, bathrooms;
  final double typicalMarla;
  final int typicalBedrooms, typicalBathrooms;

  static (int, int) _pair(dynamic json) => (json[0] as int, json[1] as int);
}

class Info {
  Info(Map<String, dynamic> json)
    : areas = [
        for (final MapEntry(:key, :value) in (json['areas'] as Map<String, dynamic>).entries)
          Area(key, value as Map<String, dynamic>),
      ],
      limits = {
        for (final type in HomeType.values)
          type: Limits(json['limits'][type.label] as Map<String, dynamic>),
      },
      testedHomes = json['test']['homes'] as int,
      averageError = json['test']['average_error'] as int,
      baselineError = json['test']['baseline_error'] as int,
      rangePercent = ((json['test']['range_coverage'] as num) * 100).round(),
      listings = json['listings'] as int,
      pricesAsOf = json['prices_as_of'] as String;

  final List<Area> areas;
  final Map<HomeType, Limits> limits;
  final int testedHomes, averageError, baselineError, rangePercent, listings;
  final String pricesAsOf;

  Area area(String name) => areas.firstWhere((a) => a.name == name);
}

class Reason {
  Reason(Map<String, dynamic> json)
    : key = json['key'] as String,
      label = json['label'] as String,
      amount = json['amount'] as int;

  final String key, label;
  final int amount;
}

class SimilarHome {
  SimilarHome(Map<String, dynamic> json)
    : marla = (json['marla'] as num).toDouble(),
      bedrooms = json['bedrooms'] as int?,
      price = json['price'] as int,
      listed = json['listed'] as String;

  final double marla;
  final int? bedrooms;
  final int price;
  final String listed;
}

class Estimate {
  Estimate(Map<String, dynamic> json)
    : price = json['price'] as int,
      low = json['low'] as int,
      high = json['high'] as int,
      start = json['start'] as int,
      areaRatePrice = json['area_rate_price'] as int,
      reasons = [for (final r in json['reasons'] as List) Reason(r as Map<String, dynamic>)],
      similar = [for (final h in json['similar'] as List) SimilarHome(h as Map<String, dynamic>)],
      note = json['note'] as String?,
      pricesAsOf = json['prices_as_of'] as String;

  final int price, low, high, start, areaRatePrice;
  final List<Reason> reasons;
  final List<SimilarHome> similar;
  final String? note;
  final String pricesAsOf;

  /// The price once the first [steps] reasons have been counted. Steps can be a fraction.
  double priceAfter(double steps) {
    var total = start.toDouble();
    for (var i = 0; i < reasons.length; i++) {
      total += reasons[i].amount * (steps - i).clamp(0.0, 1.0);
    }
    return total;
  }
}
