// Mock data and shared helpers for the NEBS T prototype.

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
  mtn('MTN MoMo'),
  orange('Orange Money'),
  cash('Cash on Delivery');

  const Payment(this.label);
  final String label;
}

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
}

class Dish {
  const Dish(this.id, this.name, this.price, this.category, this.img);
  final String id;
  final String name;
  final int price;
  final String category;
  final String img;
}

class Vendor {
  const Vendor(
    this.id,
    this.name,
    this.zone,
    this.rating,
    this.img,
    this.dishes,
  );
  final String id;
  final String name;
  final String zone;
  final double rating;
  final String img;
  final List<Dish> dishes;
}

class Zone {
  const Zone(this.id, this.name, this.fee);
  final String id;
  final String name;
  final int fee;
}

/// A spot that "Use Present Location" can detect in Limbe.
class PresentSpot {
  const PresentSpot(this.label, this.zoneName);
  final String label;
  final String zoneName;
}

const defaultLastUsedLocationLabel = 'Half Mile — Near Market Junction';
const defaultLastUsedZoneName = 'Half Mile';

const presentSpots = <PresentSpot>[
  PresentSpot('Mile 4 — Behind Presbyterian Church', 'Mile 4'),
  PresentSpot('Down Beach — Near Lighthouse', 'Down Beach'),
  PresentSpot('Bota — Near Hospital Junction', 'Bota / Middle Farms'),
  PresentSpot('Mile 2 — Near Total Station', 'Mile 2'),
];

class City {
  const City(this.name, {this.active = false, this.zones = const []});
  final String name;
  final bool active;
  final List<Zone> zones;

  bool get comingSoon => !active;
}

class GasBrand {
  const GasBrand(this.id, this.name);
  final String id;
  final String name;
}

class GasSize {
  const GasSize(this.id, this.label, this.price);
  final String id;
  final String label;
  final int price;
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
}

class Draft {
  const Draft({
    required this.kind,
    required this.pickup,
    this.note,
    required this.lines,
    this.budgetXaf,
  });
  final OrderKind kind;
  final String pickup;
  final String? note;
  final List<CartLine> lines;

  /// Errand budget cap, used when the draft has no priced lines.
  final int? budgetXaf;
}

class OrderModel {
  const OrderModel({
    required this.id,
    required this.city,
    required this.kind,
    required this.pickup,
    this.note,
    required this.zoneId,
    required this.lines,
    required this.vendorAmountXaf,
    required this.deliveryFeeXaf,
    required this.payment,
    required this.placedAt,
    this.status = OrderStatus.confirmed,
    this.rider = assistantName,
    this.delayed = false,
    this.landmark,
    this.phone,
    this.cancelledAt,
  });

  final String id;
  final String city;
  final OrderKind kind;
  final String pickup;
  final String? note;
  final String zoneId;
  final List<CartLine> lines;

  /// What the vendor or market charges for the goods.
  final int vendorAmountXaf;

  /// What the assistant earns for this trip.
  final int deliveryFeeXaf;
  final Payment payment;
  final int placedAt;
  final OrderStatus status;
  final String rider;
  final bool delayed;
  final String? landmark;
  final String? phone;
  final int? cancelledAt;

  int get totalXaf => vendorAmountXaf + deliveryFeeXaf;
  bool get isDelivered => status.isDelivered;
  bool get isCancelled => cancelledAt != null;
  bool get isLive => !isDelivered && !isCancelled;

  OrderModel copyWith({
    OrderStatus? status,
    int? cancelledAt,
    String? rider,
    bool? delayed,
  }) => OrderModel(
    id: id,
    city: city,
    kind: kind,
    pickup: pickup,
    note: note,
    zoneId: zoneId,
    lines: lines,
    vendorAmountXaf: vendorAmountXaf,
    deliveryFeeXaf: deliveryFeeXaf,
    payment: payment,
    placedAt: placedAt,
    status: status ?? this.status,
    rider: rider ?? this.rider,
    delayed: delayed ?? this.delayed,
    landmark: landmark,
    phone: phone,
    cancelledAt: cancelledAt ?? this.cancelledAt,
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
  City('Limbe', active: true, zones: limbeZones),
  City('Buea'),
  City('Tiko'),
  City('Mutengene'),
  City('Kumba'),
];

City cityByName(String name) =>
    cities.firstWhere((c) => c.name == name, orElse: () => cities.first);

List<Zone> zonesFor(String city) => cityByName(city).zones;

Zone zoneById(String id, [String city = 'Limbe']) {
  final list = zonesFor(city);
  return list.firstWhere((z) => z.id == id, orElse: () => list.first);
}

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
  ),
];

const gasBrands = <GasBrand>[
  GasBrand('tradex', 'Tradex'),
  GasBrand('total', 'TotalEnergies'),
  GasBrand('bocom', 'BOCOM'),
  GasBrand('sctm', 'SCTM'),
];

const gasSizes = <GasSize>[
  GasSize('6', '6 kg', 3200),
  GasSize('12.5', '12.5 kg', 6500),
];

const newCylinderExtra = 22000;

const errandTypes = ['Market Shopping', 'Pharmacy', 'Send Parcel'];

Vendor vendorById(String id) =>
    vendors.firstWhere((v) => v.id == id, orElse: () => vendors.first);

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
