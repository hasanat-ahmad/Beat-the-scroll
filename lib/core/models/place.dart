enum PlaceCategory {
  library('Libraries', 'Library'),
  studyCentre('Study centres', 'Study centre'),
  cafe('Cafés', 'Café');

  const PlaceCategory(this.filterLabel, this.label);

  final String filterLabel;
  final String label;
}

class Place {
  const Place({
    required this.id,
    required this.name,
    required this.category,
    this.address,
    this.latitude,
    this.longitude,
    this.openingHours,
  });

  final String id;
  final String name;
  final PlaceCategory category;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? openingHours;
}
