// Shared models, helpers and the local fallback data for the NEBS T app.

const appTagline = 'Your City Assistant';
const assistantName = 'Dr. Samuel Bike';
const subRiderName = 'Rider Emmanuel — Bike #2';
const delayNotice = '⚠️ Sourcing Delay: +15 mins at Vendor';

enum AppScreen { home, vendor, gas, parcel, order, orders, rider }

enum OrderKind {
  food('Food Vendors'),
  groceries('Market Shopping'),
  gas('Gas Assistance'),
  parcel('Send a Parcel');

  const OrderKind(this.label);
  final String label;
}

enum Payment {
  mtn('MTN MoMo', 'mtn_momo'),
  orange('Orange Money', 'orange_money'),
  cash('Cash on Delivery', 'cash');

  const Payment(this.label, this.dbValue);
  final String label;
  final String dbValue;
}

Payment paymentFromDb(String? value) => switch (value) {
  'mtn_momo' => Payment.mtn,
  'orange_money' => Payment.orange,
  _ => Payment.cash,
};

/// The order lifecycle: confirmed -> assigned -> sourcing -> enRoute -> delivered.
enum OrderStatus {
  confirmed('Order Confirmed'),
  assigned('Assigned to Rider'),
  sourcing('Sourcing at Depot'),
  enRoute('En Route'),
  delivered('Delivered');

  const OrderStatus(this.label);
  final String label;

  bool get isDelivered => this == OrderStatus.delivered;

  OrderStatus get next => isDelivered ? this : OrderStatus.values[index + 1];

  String get dbValue => switch (this) {
    OrderStatus.enRoute => 'en_route',
    _ => name,
  };
}

OrderStatus orderStatusFromDb(String? value) => switch (value) {
  'assigned' => OrderStatus.assigned,
  'sourcing' => OrderStatus.sourcing,
  'en_route' => OrderStatus.enRoute,
  'delivered' => OrderStatus.delivered,
  _ => OrderStatus.confirmed,
};

OrderKind orderKindFromServiceType(String? type) => switch (type) {
  'food' => OrderKind.food,
  'gas' => OrderKind.gas,
  'market' || 'local_shop' => OrderKind.groceries,
  _ => OrderKind.parcel,
};

class Dish {
  const Dish(
    this.id,
    this.name,
    this.price,
    this.category,
    this.img, {
    this.description,
  });
  final String id;
  final String name;
  final int price;
  final String category;
  final String img;
  final String? description;
}

class Vendor {
  const Vendor(
    this.id,
    this.name,
    this.zone,
    this.rating,
    this.img,
    this.dishes, {
    this.category = 'food',
    this.landmark = '',
    this.phone = '',
    this.isSpotlight = false,
  });
  final String id;
  final String name;
  final String zone;
  final double rating;
  final String img;
  final List<Dish> dishes;
  final String category;
  final String landmark;
  final String phone;
  final bool isSpotlight;
}

class Zone {
  const Zone(this.id, this.name, this.fee);
  final String id;
  final String name;
  final int fee;
}

class Rider {
  const Rider({
    required this.id,
    this.userId,
    required this.name,
    this.phone = '',
    this.plate = '',
    this.isOnline = false,
    this.role = 'rider',
  });
  final String id;
  final String? userId;
  final String name;
  final String phone;
  final String plate;
  final bool isOnline;
  final String role;

  bool get isLead => role == 'lead';

  Rider copyWith({bool? isOnline}) => Rider(
    id: id,
    userId: userId,
    name: name,
    phone: phone,
    plate: plate,
    isOnline: isOnline ?? this.isOnline,
    role: role,
  );
}

class City {
  const City(
    this.name, {
    this.id = '',
    this.active = false,
    this.zones = const [],
  });
  final String id;
  final String name;
  final bool active;
  final List<Zone> zones;

  bool get comingSoon => !active;
}

class CartLine {
  const CartLine({
    required this.id,
    required this.name,
    required this.price,
    required this.qty,
  });
  final String id;
  final String name;
  final int price;
  final int qty;

  CartLine copyWith({int? qty}) =>
      CartLine(id: id, name: name, price: price, qty: qty ?? this.qty);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'price': price,
    'qty': qty,
  };

  static CartLine fromJson(Map<String, dynamic> json) => CartLine(
    id: (json['id'] ?? '').toString(),
    name: (json['name'] ?? '').toString(),
    price: (json['price'] as num?)?.toInt() ?? 0,
    qty: (json['qty'] as num?)?.toInt() ?? 1,
  );
}

class Draft {
  const Draft({
    required this.kind,
    required this.pickup,
    this.note,
    required this.lines,
    this.budgetXaf,
    this.serviceType,
    this.prescriptionUrl,
  });
  final OrderKind kind;
  final String pickup;
  final String? note;
  final List<CartLine> lines;

  /// Errand budget cap, used when the draft has no priced lines.
  final int? budgetXaf;

  /// Supabase `orders.service_type` value for this draft.
  final String? serviceType;
  final String? prescriptionUrl;
}

class OrderModel {
  const OrderModel({
    required this.id,
    this.dbId = '',
    required this.city,
    required this.kind,
    this.serviceType = '',
    required this.pickup,
    this.note,
    required this.zoneId,
    required this.lines,
    required this.vendorAmountXaf,
    required this.deliveryFeeXaf,
    this.errandFeeXaf = 0,
    required this.payment,
    required this.placedAt,
    this.status = OrderStatus.confirmed,
    this.rider = assistantName,
    this.riderId,
    this.riderLat,
    this.riderLng,
    this.riderLocationAt,
    this.delayed = false,
    this.delayNote,
    this.landmark,
    this.dropoffLat,
    this.dropoffLng,
    this.phone,
    this.cancelledAt,
    this.acceptedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.prescriptionUrl,
  });

  final String id;
  final String dbId;
  final String city;
  final OrderKind kind;
  final String serviceType;
  final String pickup;
  final String? note;
  final String zoneId;
  final List<CartLine> lines;

  /// What the vendor or market charges for the goods.
  final int vendorAmountXaf;

  /// What the assistant earns for this trip.
  final int deliveryFeeXaf;
  final int errandFeeXaf;
  final Payment payment;
  final int placedAt;
  final OrderStatus status;
  final String rider;
  final String? riderId;

  /// Last GPS point sent by the rider console while the order is on the way.
  final double? riderLat;
  final double? riderLng;
  final int? riderLocationAt;
  final bool delayed;
  final String? delayNote;
  final String? landmark;

  /// Saved present-location point for this drop-off, when the customer used
  /// Use Present Location. Null means fall back to the zone centre.
  final double? dropoffLat;
  final double? dropoffLng;
  final String? phone;
  final int? cancelledAt;
  final int? acceptedAt;
  final int? pickedUpAt;
  final int? deliveredAt;
  final String? prescriptionUrl;

  int get totalXaf => vendorAmountXaf + deliveryFeeXaf + errandFeeXaf;
  int get totalFeeXaf => deliveryFeeXaf + errandFeeXaf;
  bool get isDelivered => status.isDelivered;
  bool get isCancelled => cancelledAt != null;
  bool get isLive => !isDelivered && !isCancelled;

  /// True when the rider console has sent a GPS point for this order.
  bool get hasRiderGps => riderLat != null && riderLng != null;

  /// Readable service name. Falls back to the local kind label.
  String get kindLabel => switch (serviceType) {
    'market' => 'Market Shopping',
    'pharmacy' => 'Pharmacy',
    'local_shop' => 'Local Shops',
    'parcel' => 'Send a Parcel',
    _ => kind.label,
  };

  OrderModel copyWith({
    OrderStatus? status,
    int? cancelledAt,
    String? rider,
    String? riderId,
    double? riderLat,
    double? riderLng,
    int? riderLocationAt,
    bool? delayed,
    String? delayNote,
    bool clearDelayNote = false,
    int? acceptedAt,
    int? pickedUpAt,
    int? deliveredAt,
  }) => OrderModel(
    id: id,
    dbId: dbId,
    city: city,
    kind: kind,
    serviceType: serviceType,
    pickup: pickup,
    note: note,
    zoneId: zoneId,
    lines: lines,
    vendorAmountXaf: vendorAmountXaf,
    deliveryFeeXaf: deliveryFeeXaf,
    errandFeeXaf: errandFeeXaf,
    payment: payment,
    placedAt: placedAt,
    status: status ?? this.status,
    rider: rider ?? this.rider,
    riderId: riderId ?? this.riderId,
    riderLat: riderLat ?? this.riderLat,
    riderLng: riderLng ?? this.riderLng,
    riderLocationAt: riderLocationAt ?? this.riderLocationAt,
    delayed: delayed ?? this.delayed,
    delayNote: clearDelayNote ? null : (delayNote ?? this.delayNote),
    landmark: landmark,
    dropoffLat: dropoffLat,
    dropoffLng: dropoffLng,
    phone: phone,
    cancelledAt: cancelledAt ?? this.cancelledAt,
    acceptedAt: acceptedAt ?? this.acceptedAt,
    pickedUpAt: pickedUpAt ?? this.pickedUpAt,
    deliveredAt: deliveredAt ?? this.deliveredAt,
    prescriptionUrl: prescriptionUrl,
  );
}

const limbeZones = <Zone>[
  Zone('half-mile', 'Half Mile', 500),
  Zone('down-beach', 'Down Beach', 800),
  Zone('mile-1', 'Mile 1', 800),
  Zone('mile-2', 'Mile 2', 1000),
  Zone('mile-4', 'Mile 4', 1200),
  Zone('bota', 'Bota / Middle Farms', 1500),
  Zone('ngeme', 'Ngeme', 1500),
];

const cities = <City>[
  City('Limbe', id: 'c-limbe', active: true, zones: limbeZones),
  City('Buea', id: 'c-buea'),
  City('Tiko', id: 'c-tiko'),
  City('Mutengene', id: 'c-mutengene'),
  City('Kumba', id: 'c-kumba'),
];

/// A real Limbe landmark or quarter that Checkout can suggest.
class LimbeLandmark {
  const LimbeLandmark(this.name, this.address, this.zoneName);

  /// Short title shown in the suggestion list.
  final String name;

  /// Full text placed in the DELIVER TO field.
  final String address;

  /// Name of the delivery zone that covers this landmark.
  final String zoneName;
}

// Names and places checked against OpenStreetMap in Limbe. Common places come
// first so an empty field shows a useful mix of areas.
const limbeLandmarks = <LimbeLandmark>[
  LimbeLandmark(
    'Limbe Main Market',
    'Limbe Main Market, Half Mile',
    'Half Mile',
  ),
  LimbeLandmark(
    'Limbe Botanical Gardens',
    'Limbe Botanical Gardens, Botanic Garden Road',
    'Half Mile',
  ),
  LimbeLandmark('Down Beach', 'Down Beach, Limbe', 'Down Beach'),
  LimbeLandmark('Mile 4', 'Mile 4, Bonadikombo', 'Mile 4'),
  LimbeLandmark('Bota', 'Bota, Limbe', 'Bota / Middle Farms'),
  LimbeLandmark('Mile 1', 'Mile 1, Limbe', 'Mile 1'),
  LimbeLandmark('Mile 2', 'Mile 2, Limbe', 'Mile 2'),
  LimbeLandmark('Ngeme', 'Ngeme, Limbe', 'Ngeme'),
  LimbeLandmark('Half Mile', 'Half Mile, Limbe', 'Half Mile'),
  LimbeLandmark(
    'Limbe City Council',
    'Limbe City Council, Foncha Street',
    'Half Mile',
  ),
  LimbeLandmark(
    'Limbe Centenary Stadium',
    'Limbe Centenary Stadium, Foncha Street',
    'Half Mile',
  ),
  LimbeLandmark('Church Street', 'Church Street, Half Mile', 'Half Mile'),
  LimbeLandmark(
    'Limbe Regional Hospital',
    'Limbe Regional Hospital, Mile 1',
    'Mile 1',
  ),
  LimbeLandmark('Nambeke Street', 'Nambeke Street, Mile 1', 'Mile 1'),
  LimbeLandmark(
    'Government High School Limbe',
    'Government High School Limbe, Mile 2',
    'Mile 2',
  ),
  LimbeLandmark(
    'Government Bilingual High School Limbe',
    'Government Bilingual High School Limbe, Mile 2',
    'Mile 2',
  ),
  LimbeLandmark('Bocom Mile 2', 'Bocom Mile 2, Mile 2', 'Mile 2'),
  LimbeLandmark('Mile 4 Bus Station', 'Mile 4 Bus Station, Mile 4', 'Mile 4'),
  LimbeLandmark('Moliwe Health Area', 'Moliwe Health Area, Mile 4', 'Mile 4'),
  LimbeLandmark('Middle Farms', 'Middle Farms, Limbe', 'Bota / Middle Farms'),
  LimbeLandmark(
    'Limbe Wildlife Centre',
    'Limbe Wildlife Centre, Bota',
    'Bota / Middle Farms',
  ),
  LimbeLandmark('CDC Hospital', 'CDC Hospital, Bota', 'Bota / Middle Farms'),
  LimbeLandmark(
    'Limbe Omnisport Stadium',
    'Limbe Omnisport Stadium, Ngeme',
    'Ngeme',
  ),
  LimbeLandmark('Ngeme Village', 'Ngeme Village, Limbe', 'Ngeme'),
  LimbeLandmark(
    'Down Beach Market',
    'Down Beach Market, Down Beach',
    'Down Beach',
  ),
  LimbeLandmark(
    'Limbe Fresh Market',
    'Limbe Fresh Market, Down Beach',
    'Down Beach',
  ),
  LimbeLandmark(
    'Limbe District Health Service',
    'Limbe District Health Service, Manga Williams Avenue',
    'Down Beach',
  ),
];

/// Landmarks that match what the user typed into DELIVER TO. An empty query
/// returns the first common places so the list is useful on first focus.
List<LimbeLandmark> limbeLandmarkSuggestions(String query, {int limit = 5}) {
  final tokens = _landmarkText(query)
      .split(' ')
      .where((t) => t.isNotEmpty)
      .toList();
  final starts = <LimbeLandmark>[];
  final rest = <LimbeLandmark>[];
  for (final place in limbeLandmarks) {
    final name = _landmarkText(place.name);
    final haystack =
        '$name ${_landmarkText(place.address)} ${_landmarkText(place.zoneName)}';
    if (!tokens.every(haystack.contains)) continue;
    if (tokens.isNotEmpty && name.startsWith(tokens.first)) {
      starts.add(place);
    } else {
      rest.add(place);
    }
  }
  return [...starts, ...rest].take(limit).toList();
}

String _landmarkText(String value) => value
    .toLowerCase()
    .replaceAll('é', 'e')
    .replaceAll('è', 'e')
    .replaceAll('ê', 'e')
    .replaceAll('à', 'a')
    .replaceAll('á', 'a')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .trim();

const vendors = <Vendor>[
  Vendor(
    'half-mile',
    'Half Mile Kitchen & Grill',
    'Half Mile',
    4.8,
    'assets/img/vendors/half-mile.jpg',
    [
      Dish(
        'roasted-fish',
        'Roasted Fish & Plantains',
        4000,
        'Grills',
        'assets/img/dishes/roasted-fish.jpg',
      ),
      Dish(
        'ndole',
        'Ndolé with Miondo & Beef',
        3500,
        'Local Dishes',
        'assets/img/dishes/ndole.jpg',
      ),
      Dish(
        'eru',
        'Eru & Water Fufu',
        3000,
        'Local Dishes',
        'assets/img/dishes/eru.jpg',
      ),
      Dish(
        'malta',
        'Malta Guinness',
        1000,
        'Drinks',
        'assets/img/dishes/malta.jpg',
      ),
      Dish(
        'water',
        'Bottled Water 50cl',
        500,
        'Drinks',
        'assets/img/dishes/water.jpg',
      ),
    ],
    isSpotlight: true,
  ),
  Vendor(
    'down-beach',
    'Down Beach Grill',
    'Down Beach',
    4.6,
    'assets/img/vendors/down-beach.jpg',
    [
      Dish(
        'bar-fish',
        'Grilled Bar Fish',
        4500,
        'Grills',
        'assets/img/dishes/bar-fish.jpg',
      ),
      Dish(
        'grill-chicken',
        'Grilled Chicken & Plantain',
        3500,
        'Grills',
        'assets/img/dishes/grill-chicken.jpg',
      ),
      Dish(
        'prawns',
        'Prawns & Chips',
        4000,
        'Grills',
        'assets/img/dishes/prawns.jpg',
      ),
      Dish(
        'bissap',
        'Bissap Juice',
        800,
        'Drinks',
        'assets/img/dishes/bissap.jpg',
      ),
    ],
    isSpotlight: true,
  ),
  Vendor(
    'nama',
    'Mama Ngeme Chop House',
    'Ngeme',
    4.7,
    'assets/img/vendors/nama.jpg',
    [
      Dish(
        'koki',
        'Koki Beans & Plantain',
        2000,
        'Local Dishes',
        'assets/img/dishes/koki.jpg',
      ),
      Dish(
        'kati-kati',
        'Kati Kati with Beef',
        3000,
        'Local Dishes',
        'assets/img/dishes/kati-kati.jpg',
      ),
      Dish(
        'puff-2',
        'Puff-Puff (6 pcs)',
        1000,
        'Local Dishes',
        'assets/img/dishes/puff.jpg',
      ),
    ],
  ),
  Vendor(
    'bota-market',
    'Bota Fresh Market',
    'Bota / Middle Farms',
    4.5,
    'assets/img/vendors/bota-market.jpg',
    [
      Dish(
        'tomatoes',
        'Fresh Tomatoes (basket)',
        1500,
        'Provisions',
        'assets/img/dishes/tomatoes.jpg',
      ),
      Dish(
        'rice',
        'Rice 5 kg',
        6000,
        'Provisions',
        'assets/img/dishes/rice.jpg',
      ),
      Dish(
        'oil',
        'Cooking Oil 1 L',
        1800,
        'Provisions',
        'assets/img/dishes/oil.jpg',
      ),
      Dish(
        'water-pack',
        'Bottled Water (12 pack)',
        2400,
        'Drinks',
        'assets/img/dishes/water-pack.jpg',
      ),
      Dish(
        'detergent',
        'Detergent 1 kg',
        1200,
        'Household',
        'assets/img/dishes/detergent.jpg',
      ),
      Dish(
        'onions',
        'Onions (basket)',
        1300,
        'Provisions',
        'assets/img/dishes/onions.jpg',
      ),
    ],
    category: 'local_shop',
  ),
  Vendor(
    'bota-bakery',
    'Bota Bakery & Provisions',
    'Half Mile',
    4.7,
    'assets/img/dishes/puff.jpg',
    [
      Dish(
        'fresh-bread',
        'Fresh Bread Loaf',
        800,
        'Bakery',
        'assets/img/dishes/puff.jpg',
      ),
      Dish(
        'puff-bakery',
        'Puff-Puff (6 pcs)',
        1000,
        'Bakery',
        'assets/img/dishes/puff.jpg',
      ),
      Dish(
        'malta-bakery',
        'Malta Guinness',
        1000,
        'Drinks',
        'assets/img/dishes/malta.jpg',
      ),
    ],
    isSpotlight: true,
  ),
];

/// Sample local shops and pharmacies when the backend is not configured.
const fallbackExtraVendors = <Vendor>[
  Vendor(
    'limbe-fresh-mart',
    'Limbe Fresh Mart',
    'Mile 1',
    4.4,
    'assets/img/vendors/bota-market.jpg',
    [
      Dish(
        'rice-5',
        'Rice 5 kg',
        6000,
        'Provisions',
        'assets/img/dishes/rice.jpg',
      ),
      Dish(
        'oil-1l',
        'Cooking Oil 1 L',
        1800,
        'Provisions',
        'assets/img/dishes/oil.jpg',
      ),
      Dish(
        'detergent-1kg',
        'Detergent 1 kg',
        1200,
        'Household',
        'assets/img/dishes/detergent.jpg',
      ),
    ],
    category: 'local_shop',
  ),
  Vendor(
    'bota-care-pharmacy',
    'Bota Care Pharmacy',
    'Bota / Middle Farms',
    4.6,
    'assets/img/parcel.jpg',
    [
      Dish(
        'malaria-kit',
        'Malaria Test Kit',
        1500,
        'Health',
        'assets/img/parcel.jpg',
      ),
      Dish(
        'paracetamol',
        'Paracetamol 500 mg',
        500,
        'Health',
        'assets/img/parcel.jpg',
      ),
    ],
    category: 'pharmacy',
  ),
];

/// Gas vendors for the local fallback when the backend is not configured.
const fallbackGasVendors = <Vendor>[
  Vendor(
    'gas-total',
    'TotalEnergies',
    'Mile 2',
    4.7,
    'assets/img/gas/total.jpg',
    fallbackGasOptions,
    category: 'gas',
    landmark: 'Mile 2, near Total Station',
  ),
  Vendor(
    'gas-bocom',
    'BOCOM',
    'Half Mile',
    4.6,
    'assets/img/gas/bocom.jpg',
    fallbackGasOptions,
    category: 'gas',
    landmark: 'Half Mile, BOCOM depot',
  ),
  Vendor(
    'gas-sctm',
    'SCTM',
    'Down Beach',
    4.5,
    'assets/img/gas/sctm.jpg',
    fallbackGasOptions,
    category: 'gas',
    landmark: 'Down Beach, SCTM depot',
  ),
  Vendor(
    'gas-tradex',
    'Tradex',
    'Half Mile',
    4.6,
    'assets/img/gas/tradex.jpg',
    fallbackGasOptions,
    category: 'gas',
    landmark: 'Half Mile, Tradex depot',
  ),
];

/// Cylinder options for the local fallback when no gas vendors are loaded.
const fallbackGasOptions = <Dish>[
  Dish(
    'gas-6-swap',
    '6 kg Gas Swap',
    3200,
    'Cylinders',
    'assets/img/gas/tradex.jpg',
  ),
  Dish(
    'gas-12.5-swap',
    '12.5 kg Gas Swap',
    6500,
    'Cylinders',
    'assets/img/gas/tradex.jpg',
  ),
  Dish(
    'gas-6-new',
    '6 kg New Cylinder + Gas',
    25200,
    'Cylinders',
    'assets/img/gas/tradex.jpg',
  ),
  Dish(
    'gas-12.5-new',
    '12.5 kg New Cylinder + Gas',
    28500,
    'Cylinders',
    'assets/img/gas/tradex.jpg',
  ),
];

const errandTypes = ['Market Shopping', 'Pharmacy', 'Send Parcel'];

const fallbackRiders = <Rider>[
  Rider(
    id: 'lead',
    name: assistantName,
    phone: '+237 675 22 11 00',
    plate: 'Bike #1',
    isOnline: true,
    role: 'lead',
  ),
  Rider(
    id: 'emmanuel',
    name: 'Rider Emmanuel',
    phone: '+237 675 22 11 22',
    plate: 'Bike #2',
    isOnline: true,
    role: 'rider',
  ),
];

Vendor vendorById(String id) =>
    vendors.firstWhere((v) => v.id == id, orElse: () => vendors.first);

Vendor? fallbackVendorByName(String name) {
  for (final v in [...vendors, ...fallbackExtraVendors]) {
    if (v.name == name) return v;
  }
  return null;
}

Dish? fallbackDishByName(String name) {
  for (final v in [...vendors, ...fallbackExtraVendors]) {
    for (final d in v.dishes) {
      if (d.name == name) return d;
    }
  }
  return null;
}

String vendorImageForCategory(String category) => switch (category) {
  'local_shop' => 'assets/img/vendors/bota-market.jpg',
  'pharmacy' => 'assets/img/parcel.jpg',
  _ => 'assets/img/vendors/half-mile.jpg',
};

int linesTotal(List<CartLine> lines) =>
    lines.fold(0, (sum, l) => sum + l.price * l.qty);

int draftAmount(Draft draft) =>
    draft.lines.isEmpty ? (draft.budgetXaf ?? 0) : linesTotal(draft.lines);

String xaf(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${b.toString()} XAF';
}

String clock(int ts) {
  final d = DateTime.fromMillisecondsSinceEpoch(ts);
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String whenLabel(int ts) {
  final d = DateTime.fromMillisecondsSinceEpoch(ts);
  return '${d.day} ${_months[d.month - 1]}, ${clock(ts)}';
}
