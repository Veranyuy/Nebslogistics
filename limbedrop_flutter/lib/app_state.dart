import 'package:flutter/widgets.dart';

import 'data.dart';

/// The one in-memory state controller for all six screens.
///
/// It holds the selected city, the order lists, the cart draft and the
/// current screen. Nothing is saved and nothing calls a backend.
class AppState extends ChangeNotifier {
  AppState() {
    _seed();
  }

  // ---- City -------------------------------------------------------------
  String _selectedCity = 'Limbe';
  String get selectedCity => _selectedCity;
  String get cityLabel => 'NEBS T – $_selectedCity';
  City get city => cityByName(_selectedCity);
  List<City> get availableCities => cities;
  List<Zone> get zones => city.zones;

  void selectCity(String name) {
    final next = cityByName(name);
    if (!next.active || next.name == _selectedCity) return;
    _selectedCity = next.name;
    notifyListeners();
  }

  // ---- Location ---------------------------------------------------------
  String? _lastUsedLocationLabel = defaultLastUsedLocationLabel;
  String? get lastUsedLocationLabel => _lastUsedLocationLabel;
  String? _lastUsedZoneName = defaultLastUsedZoneName;
  String? get lastUsedZoneName => _lastUsedZoneName;

  void rememberLocation(String label, String zoneName) {
    _lastUsedLocationLabel = label;
    _lastUsedZoneName = zoneName;
    notifyListeners();
  }

  int _presentSpotSeq = 0;

  /// Picks the next realistic Limbe spot, saves it as the last used location
  /// and returns it.
  PresentSpot detectPresentLocation() {
    final spot = presentSpots[_presentSpotSeq++ % presentSpots.length];
    rememberLocation(spot.label, spot.zoneName);
    return spot;
  }

  // ---- Orders -----------------------------------------------------------
  final List<OrderModel> _activeOrders = [];
  final List<OrderModel> _completedOrders = [];

  /// Live orders only. Cancelled and delivered orders never show here.
  List<OrderModel> get activeOrders =>
      List.unmodifiable(_activeOrders.where((o) => o.isLive));
  List<OrderModel> get completedOrders => List.unmodifiable(_completedOrders);
  List<OrderModel> get allOrders => [..._activeOrders, ..._completedOrders];

  /// Trips finished today. Each one adds its fee to the rider's earnings.
  int get tripsToday => _completedOrders.length;
  int get earningsToday =>
      _completedOrders.fold(0, (sum, o) => sum + o.deliveryFeeXaf);

  String? _trackedId;
  String? get trackedId => _trackedId;
  OrderModel? get trackedOrder =>
      allOrders.where((o) => o.id == _trackedId).firstOrNull;

  String? _lastDeliveredId;

  /// The order that just left the console, for the "See it as the customer"
  /// banner. Cleared when an order opens.
  OrderModel? get lastDelivered =>
      allOrders.where((o) => o.id == _lastDeliveredId).firstOrNull;

  // ---- Navigation and draft --------------------------------------------
  AppScreen _screen = AppScreen.home;
  AppScreen get screen => _screen;

  String _vendorId = 'half-mile';
  String get vendorId => _vendorId;
  Vendor get vendor => vendorById(_vendorId);

  Draft? _draft;
  Draft? get draft => _draft;
  List<CartLine> get cartLines => _draft?.lines ?? const [];
  int get cartCount => cartLines.fold(0, (sum, l) => sum + l.qty);
  int get cartTotal => linesTotal(cartLines);

  void open(AppScreen screen) {
    _screen = screen;
    notifyListeners();
  }

  int _errandTab = 0;
  int get errandTab => _errandTab;

  void setErrandTab(int index) {
    if (index == _errandTab) return;
    _errandTab = index;
    notifyListeners();
  }

  /// Opens the errand screen on the given tab: 0 Market, 1 Pharmacy, 2 Parcel.
  void openParcel(int tab) {
    _errandTab = tab;
    open(AppScreen.parcel);
  }

  void openVendor(String id) {
    _vendorId = id;
    _screen = AppScreen.vendor;
    notifyListeners();
  }

  void openOrder(String id) {
    _trackedId = id;
    _lastDeliveredId = null;
    _screen = AppScreen.order;
    notifyListeners();
  }

  void backHome() => open(AppScreen.home);

  int _riderTab = 0;
  int get riderTab => _riderTab;

  void setRiderTab(int index) {
    if (index == _riderTab) return;
    _riderTab = index;
    notifyListeners();
  }

  /// Opens the Assistant Console on its Tasks tab.
  void openConsole() {
    _riderTab = 0;
    open(AppScreen.rider);
  }

  void selectTab(AppScreen tab) {
    if (tab == AppScreen.vendor) _vendorId = 'half-mile';
    open(tab);
  }

  void addLines(OrderKind kind, String pickup, List<CartLine> newLines) {
    final merged = [for (final l in cartLines) l.copyWith()];
    for (final line in newLines) {
      final i = merged.indexWhere((l) => l.id == line.id);
      if (i >= 0) {
        merged[i] = merged[i].copyWith(qty: merged[i].qty + line.qty);
      } else {
        merged.add(line);
      }
    }
    _draft = Draft(kind: kind, pickup: pickup, lines: merged);
    notifyListeners();
  }

  void addVendorLine(Vendor vendor, CartLine line) => addLines(
    vendor.id == 'bota-market' ? OrderKind.groceries : OrderKind.food,
    '${vendor.name}, ${vendor.zone}',
    [line],
  );

  // ---- Order lifecycle --------------------------------------------------
  void placeOrder(
    Draft draft, {
    required String zoneId,
    required Payment payment,
    required String landmark,
    required String phone,
  }) {
    final zone = zoneById(zoneId, _selectedCity);
    final vendor = draftAmount(draft);
    final order = OrderModel(
      id: 'NEBS-${_nextNumber()}',
      city: _selectedCity,
      kind: draft.kind,
      pickup: draft.pickup,
      note: draft.note,
      zoneId: zoneId,
      lines: draft.lines,
      vendorAmountXaf: vendor,
      deliveryFeeXaf: zone.fee,
      payment: payment,
      landmark: landmark,
      phone: phone,
      placedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _activeOrders.insert(0, order);
    _trackedId = order.id;
    _draft = null;
    _screen = AppScreen.order;
    if (landmark.isNotEmpty) {
      _lastUsedLocationLabel = landmark;
      _lastUsedZoneName = zone.name;
    }
    notifyListeners();
  }

  /// The assistant console calls this. A delivered order moves to the
  /// completed list, so the trip count and earnings update at once.
  void advance(String id) {
    final i = _activeOrders.indexWhere((o) => o.id == id);
    if (i < 0) return;
    final order = _activeOrders[i];
    if (!order.isLive) return;
    final next = order.status.next;
    if (next.isDelivered) {
      _activeOrders.removeAt(i);
      _completedOrders.insert(0, order.copyWith(status: next));
      _lastDeliveredId = order.id;
    } else {
      _activeOrders[i] = order.copyWith(status: next);
    }
    notifyListeners();
  }

  /// Changes one live order. Does nothing when the order is gone.
  void _update(String id, OrderModel Function(OrderModel) change) {
    final i = _activeOrders.indexWhere((o) => o.id == id);
    if (i < 0) return;
    _activeOrders[i] = change(_activeOrders[i]);
    notifyListeners();
  }

  void cancelOrder(String id) => _update(
    id,
    (o) => o.copyWith(cancelledAt: DateTime.now().millisecondsSinceEpoch),
  );

  void assignRider(String id, String rider) =>
      _update(id, (o) => o.copyWith(rider: rider));

  void toggleDelay(String id) =>
      _update(id, (o) => o.copyWith(delayed: !o.delayed));

  Draft? draftFrom(String id) {
    final old = allOrders.where((o) => o.id == id).firstOrNull;
    if (old == null) return null;
    return Draft(
      kind: old.kind,
      pickup: old.pickup,
      note: old.note,
      lines: old.lines,
    );
  }

  String zoneFor(String id) =>
      allOrders.where((o) => o.id == id).firstOrNull?.zoneId ?? 'mile-4';

  // ---- Presenter tools ---------------------------------------------------
  int _demoSeq = 0;

  /// Drops a fresh customer order into the console. Food, then gas, etc.
  OrderModel simulateIncoming() {
    const demos = <(OrderKind, String, String, String, String, int, int)>[
      (
        OrderKind.food,
        'Down Beach Grill, Down Beach',
        'down-beach',
        'down-beach-bar-fish',
        'Grilled Bar Fish',
        4500,
        800,
      ),
      (
        OrderKind.gas,
        'Tradex Depot, Half Mile',
        'mile-2',
        'gas-total-6-swap',
        '6 kg TotalEnergies Gas Swap',
        3200,
        1000,
      ),
    ];
    final (kind, pickup, zoneId, lineId, lineName, price, fee) =
        demos[_demoSeq++ % demos.length];

    final order = OrderModel(
      id: 'NEBS-${_nextNumber()}',
      city: _selectedCity,
      kind: kind,
      pickup: pickup,
      zoneId: zoneId,
      lines: [CartLine(id: lineId, name: lineName, price: price, qty: 1)],
      vendorAmountXaf: price,
      deliveryFeeXaf: fee,
      payment: Payment.cash,
      placedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _activeOrders.insert(0, order);
    notifyListeners();
    return order;
  }

  /// Puts the app back on the seeded #NEBS-4820 state.
  void resetDemo() {
    _activeOrders.clear();
    _completedOrders.clear();
    _draft = null;
    _errandTab = 0;
    _trackedId = null;
    _lastDeliveredId = null;
    _riderTab = 0;
    _selectedCity = 'Limbe';
    _screen = AppScreen.home;
    _demoSeq = 0;
    _presentSpotSeq = 0;
    _lastUsedLocationLabel = defaultLastUsedLocationLabel;
    _lastUsedZoneName = defaultLastUsedZoneName;
    _seed();
    notifyListeners();
  }

  int _nextNumber() {
    var max = 4820;
    for (final o in allOrders) {
      final n = int.tryParse(o.id.replaceFirst('NEBS-', ''));
      if (n != null && n > max) max = n;
    }
    return max + 1;
  }

  // ---- Seed data --------------------------------------------------------
  void _seed() {
    final now = DateTime.now().millisecondsSinceEpoch;

    _activeOrders.add(
      OrderModel(
        id: 'NEBS-4820',
        city: 'Limbe',
        kind: OrderKind.gas,
        pickup: 'Tradex Depot, Half Mile',
        zoneId: 'mile-4',
        lines: const [
          CartLine(
            id: 'gas-tradex-12.5-swap',
            name: '12.5 kg Tradex Gas Swap',
            price: 6500,
            qty: 1,
          ),
        ],
        vendorAmountXaf: 6500,
        deliveryFeeXaf: 1000,
        payment: Payment.mtn,
        placedAt: now - 8 * 60000,
        status: OrderStatus.sourcing,
      ),
    );

    // Nine trips finished earlier today, 14,500 XAF of fees in total.
    // Each order keeps the lines it was placed with, so the order detail and
    // "Reorder" show real items and a real vendor amount.
    const done =
        <(String, OrderKind, String, String, int, Payment, List<CartLine>)>[
          (
            '4819',
            OrderKind.food,
            'Half Mile Kitchen & Grill, Half Mile',
            'half-mile',
            1800,
            Payment.cash,
            [
              CartLine(
                id: 'roasted-fish',
                name: 'Roasted Fish & Plantains',
                price: 4000,
                qty: 1,
              ),
              CartLine(
                id: 'malta',
                name: 'Malta Guinness',
                price: 1000,
                qty: 1,
              ),
            ],
          ),
          (
            '4818',
            OrderKind.groceries,
            'Limbe Main Market',
            'bota',
            1500,
            Payment.orange,
            [
              CartLine(
                id: 'tomatoes',
                name: 'Fresh Tomatoes (basket)',
                price: 1500,
                qty: 1,
              ),
              CartLine(
                id: 'onions',
                name: 'Onions (basket)',
                price: 1300,
                qty: 1,
              ),
            ],
          ),
          (
            '4817',
            OrderKind.food,
            'Down Beach Grill, Down Beach',
            'down-beach',
            1600,
            Payment.mtn,
            [
              CartLine(
                id: 'grill-chicken',
                name: 'Grilled Chicken & Plantain',
                price: 3500,
                qty: 1,
              ),
              CartLine(id: 'bissap', name: 'Bissap Juice', price: 800, qty: 2),
            ],
          ),
          (
            '4816',
            OrderKind.gas,
            'TotalEnergies Depot, Mile 2',
            'mile-2',
            1700,
            Payment.cash,
            [
              CartLine(
                id: 'gas-total-6-swap',
                name: '6 kg TotalEnergies Gas Swap',
                price: 3200,
                qty: 1,
              ),
            ],
          ),
          (
            '4815',
            OrderKind.parcel,
            'Mile 1 Post Office',
            'mile-1',
            1400,
            Payment.orange,
            [
              CartLine(
                id: 'postage-envelope',
                name: 'Postage & document envelope',
                price: 1500,
                qty: 1,
              ),
            ],
          ),
          (
            '4814',
            OrderKind.food,
            'Mama Ngeme Chop House, Ngeme',
            'ngeme',
            1500,
            Payment.cash,
            [
              CartLine(
                id: 'kati-kati',
                name: 'Kati Kati with Beef',
                price: 3000,
                qty: 1,
              ),
              CartLine(
                id: 'koki',
                name: 'Koki Beans & Plantain',
                price: 2000,
                qty: 1,
              ),
            ],
          ),
          (
            '4813',
            OrderKind.groceries,
            'Bota Fresh Market',
            'bota',
            1800,
            Payment.mtn,
            [
              CartLine(id: 'rice', name: 'Rice 5 kg', price: 6000, qty: 1),
              CartLine(id: 'oil', name: 'Cooking Oil 1 L', price: 1800, qty: 1),
              CartLine(
                id: 'detergent',
                name: 'Detergent 1 kg',
                price: 1200,
                qty: 1,
              ),
            ],
          ),
          (
            '4812',
            OrderKind.food,
            'Half Mile Kitchen & Grill, Half Mile',
            'half-mile',
            1600,
            Payment.cash,
            [
              CartLine(
                id: 'ndole',
                name: 'Ndolé with Miondo & Beef',
                price: 3500,
                qty: 1,
              ),
              CartLine(
                id: 'eru',
                name: 'Eru & Water Fufu',
                price: 3000,
                qty: 1,
              ),
              CartLine(
                id: 'water',
                name: 'Bottled Water 50cl',
                price: 500,
                qty: 2,
              ),
            ],
          ),
          (
            '4811',
            OrderKind.gas,
            'Tradex Depot, Half Mile',
            'mile-4',
            1600,
            Payment.orange,
            [
              CartLine(
                id: 'gas-tradex-12.5-swap',
                name: '12.5 kg Tradex Gas Swap',
                price: 6500,
                qty: 1,
              ),
            ],
          ),
        ];

    for (var i = 0; i < done.length; i++) {
      final (id, kind, pickup, zoneId, fee, pay, lines) = done[i];
      _completedOrders.add(
        OrderModel(
          id: 'NEBS-$id',
          city: 'Limbe',
          kind: kind,
          pickup: pickup,
          zoneId: zoneId,
          lines: lines,
          vendorAmountXaf: linesTotal(lines),
          deliveryFeeXaf: fee,
          payment: pay,
          placedAt: now - (60 + i * 25) * 60000,
          status: OrderStatus.delivered,
        ),
      );
    }
  }
}

/// Gives every screen the same [AppState] and rebuilds on each change.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget.');
    return scope!.notifier!;
  }
}
