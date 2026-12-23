import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState;

import 'config.dart';
import 'data.dart';
import 'services/current_location.dart';
import 'services/supabase_service.dart';

const _kLastLocationKey = 'nebs_last_location_label';
const _kLastZoneKey = 'nebs_last_zone_name';
const _kLastLatKey = 'nebs_last_location_lat';
const _kLastLngKey = 'nebs_last_location_lng';
const _kMyOrdersKey = 'nebs_my_order_codes';

/// Old demo spots that must never come back as a saved location.
const _oldDemoLocations = <String>{
  'Mile 4 — Behind Presbyterian Church',
  'Mile 4, behind Presbyterian Church',
  'Down Beach — Near Lighthouse',
  'Bota — Near Hospital Junction',
  'Mile 2 — Near Total Station',
  'Half Mile — Near Market Junction',
};

/// The state controller for all six screens.
///
/// With a Supabase project configured it loads cities, zones, vendors,
/// menu items, riders and orders live, and streams order and rider changes.
/// Without one it falls back to the local demo data, so the app always runs.
class AppState extends ChangeNotifier {
  // ignore: prefer_initializing_formals
  AppState({SupabaseService? service}) : _service = service {
    _seed();
    _init();
  }

  final SupabaseService? _service;
  bool get liveMode => _service != null;

  bool _loading = true;
  bool get loading => _loading;

  String? _lastError;
  String? get lastError => _lastError;

  SharedPreferences? _prefs;
  StreamSubscription<List<Map<String, dynamic>>>? _ordersSub;
  StreamSubscription<List<Map<String, dynamic>>>? _trackSub;
  StreamSubscription<List<Map<String, dynamic>>>? _ridersSub;
  StreamSubscription<AuthState>? _authSub;

  Future<void> _init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }
    final savedLabel = _prefs?.getString(_kLastLocationKey);
    final savedZone = _prefs?.getString(_kLastZoneKey);
    final savedLat = _prefs?.getDouble(_kLastLatKey);
    final savedLng = _prefs?.getDouble(_kLastLngKey);
    if (savedLabel != null && savedLabel.isNotEmpty) {
      if (_oldDemoLocations.contains(savedLabel)) {
        // Drop old hardcoded demo spots from earlier versions.
        _clearSavedLocation();
      } else {
        _lastUsedLocationLabel = savedLabel;
        if (savedZone != null && savedZone.isNotEmpty) {
          _lastUsedZoneName = savedZone;
        }
        _lastUsedLat = savedLat;
        _lastUsedLng = savedLng;
      }
    }
    final savedOrders = _prefs?.getStringList(_kMyOrdersKey);
    if (savedOrders != null && savedOrders.isNotEmpty) {
      _myOrderCodes
        ..clear()
        ..addAll(savedOrders);
    }
    if (liveMode) {
      try {
        await _loadLive();
      } catch (_) {
        _lastError = 'Could not load live data. Showing the demo data.';
      }
      await _syncAuth();
    } else {
      _authChecked = true;
    }
    _loading = false;
    notifyListeners();
  }

  // ---- City -------------------------------------------------------------
  List<City> _cities = cities;
  String _selectedCity = 'Limbe';
  final Map<String, List<Zone>> _zonesByCity = {'Limbe': limbeZones};

  String get selectedCity => _selectedCity;
  String get cityLabel => 'NEBS T – $_selectedCity';
  City get city => _cities.firstWhere(
    (c) => c.name == _selectedCity,
    orElse: () => _cities.first,
  );
  List<City> get availableCities => _cities;
  List<Zone> get zones => _zonesByCity[_selectedCity] ?? city.zones;

  Zone _defaultZone() {
    final list = zones;
    if (list.isEmpty) return const Zone('mile-4', 'Mile 4', 1200);
    return list.firstWhere((z) => z.name == 'Mile 4', orElse: () => list.first);
  }

  String get defaultZoneId => _defaultZone().id;

  Zone? _findZone(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final list in _zonesByCity.values) {
      for (final z in list) {
        if (z.id == id) return z;
      }
    }
    for (final z in limbeZones) {
      if (z.id == id) return z;
    }
    return null;
  }

  Zone zoneForOrder(OrderModel order) =>
      _findZone(order.zoneId) ?? _defaultZone();

  String zoneName(OrderModel order) => zoneForOrder(order).name;

  Future<void> selectCity(String name) async {
    final next = _cities.firstWhere(
      (c) => c.name == name,
      orElse: () => _cities.first,
    );
    if (!next.active || next.name == _selectedCity) return;
    _selectedCity = next.name;
    notifyListeners();
    if (liveMode) {
      try {
        await _loadCityData(next);
      } catch (_) {
        _lastError = 'Could not load $_selectedCity.';
      }
      notifyListeners();
    }
  }

  // ---- Vendors ----------------------------------------------------------
  List<Vendor> _vendors = [
    ...vendors,
    ...fallbackExtraVendors,
    ...fallbackGasVendors,
  ];
  List<Vendor> get allVendors => _vendors;

  /// Spotlight cards show in this order when the shop is present.
  static const _spotlightOrder = [
    'Half Mile Kitchen & Grill',
    'Down Beach Grill',
    'Bota Bakery & Provisions',
  ];

  List<Vendor> get spotlightVendors {
    final list = _vendors.where((v) => v.isSpotlight).toList();
    if (list.isEmpty) return _vendors.take(3).toList();
    int rank(Vendor v) {
      final i = _spotlightOrder.indexOf(v.name);
      return i < 0 ? _spotlightOrder.length : i;
    }

    list.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.name.compareTo(b.name);
    });
    return list;
  }

  List<Vendor> get gasVendors =>
      _vendors.where((v) => v.category == 'gas').toList();

  String firstVendorId(String category) {
    for (final v in _vendors) {
      if (v.category == category) return v.id;
    }
    for (final v in _vendors) {
      if (v.category != 'gas' && v.category != 'pharmacy') return v.id;
    }
    return _vendors.isEmpty ? 'half-mile' : _vendors.first.id;
  }

  // ---- Riders and auth --------------------------------------------------
  List<Rider> _riders = fallbackRiders;
  List<Rider> get riders => _riders;

  Rider? _signedInRider;
  Rider? get signedInRider => _signedInRider;

  bool _authChecked = false;
  bool get authChecked => _authChecked;

  bool _authBusy = false;
  bool get authBusy => _authBusy;

  String? _authError;
  String? get authError => _authError;

  String? _authNotice;
  String? get authNotice => _authNotice;

  Future<void> _syncAuth() async {
    final svc = _service;
    if (svc == null) {
      _authChecked = true;
      return;
    }
    final user = svc.currentUser;
    if (user == null) {
      _signedInRider = null;
      _authError = null;
      _authChecked = true;
      notifyListeners();
      return;
    }
    try {
      final row = await svc.fetchRiderForUser(user.id);
      if (row == null) {
        _signedInRider = null;
        _authError = 'This account is not linked to a rider.';
      } else {
        _signedInRider = _riderFromRow(row);
        _authError = null;
      }
    } catch (_) {
      _signedInRider = null;
      _authError = 'Could not read the rider profile.';
    }
    _authChecked = true;
    notifyListeners();
  }

  /// Local demo stand-in for a network auth call: a short wait, then success.
  Future<String?> _finishLocalAuth() async {
    _authBusy = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    _authBusy = false;
    _authChecked = true;
    notifyListeners();
    return null;
  }

  /// Signs in with email and password. Returns an error message, or null on
  /// success. In local demo mode the sign-in always succeeds.
  Future<String?> signInAccount(String email, String password) async {
    if (_authBusy) return 'Please wait a moment.';
    _authError = null;
    _authNotice = null;
    final svc = _service;
    if (svc == null) return _finishLocalAuth();
    _authBusy = true;
    notifyListeners();
    try {
      await svc.signIn(email.trim(), password);
      _authBusy = false;
      await _syncAuth();
      return null;
    } catch (_) {
      _authBusy = false;
      _authError = 'Sign in failed. Check the email and password.';
      notifyListeners();
      return _authError;
    }
  }

  /// Creates a new account. Returns an error message, or null on success.
  /// When Supabase needs an email confirmation, [authNotice] asks the user to
  /// confirm first. In local demo mode the sign-up always succeeds.
  Future<String?> signUpAccount(
    String name,
    String email,
    String password,
  ) async {
    if (_authBusy) return 'Please wait a moment.';
    _authError = null;
    _authNotice = null;
    final svc = _service;
    if (svc == null) return _finishLocalAuth();
    _authBusy = true;
    notifyListeners();
    try {
      final res = await svc.signUp(email.trim(), password, name.trim());
      _authBusy = false;
      if (res.session == null) {
        _authNotice =
            'Account created. Check your email to confirm it, then log in.';
        notifyListeners();
        return null;
      }
      await _syncAuth();
      return null;
    } catch (_) {
      _authBusy = false;
      _authError = 'Sign up failed. Check the details and try again.';
      notifyListeners();
      return _authError;
    }
  }

  Future<void> signOutRider() async {
    final svc = _service;
    if (svc == null) return;
    try {
      await svc.signOut();
    } catch (_) {
      // Keep the local state in sync even when the network call fails.
    }
    _signedInRider = null;
    _authError = null;
    _authNotice = null;
    _authChecked = true;
    notifyListeners();
  }

  Future<void> setRiderOnline(bool online) async {
    final rider = _signedInRider;
    final svc = _service;
    if (rider == null || svc == null) return;
    _signedInRider = rider.copyWith(isOnline: online);
    _riders = [
      for (final r in _riders)
        r.id == rider.id ? r.copyWith(isOnline: online) : r,
    ];
    notifyListeners();
    try {
      await svc.setRiderOnline(rider.id, online);
    } catch (_) {
      _lastError = 'Could not change the online status.';
      notifyListeners();
    }
  }

  // ---- Location ---------------------------------------------------------
  String? _lastUsedLocationLabel;
  String? get lastUsedLocationLabel => _lastUsedLocationLabel;
  String? _lastUsedZoneName;
  String? get lastUsedZoneName => _lastUsedZoneName;
  double? _lastUsedLat;
  double? _lastUsedLng;

  /// Zone id for a saved zone name, or null when the name is unknown.
  String? zoneIdForName(String? name) {
    if (name == null) return null;
    for (final z in zones) {
      if (z.name == name) return z.id;
    }
    return null;
  }

  /// Reads the real device position, reverse-geocodes it and saves it as the
  /// user's last location. A failure is returned, never saved.
  Future<LocationLookup> locatePresent() async {
    final result = await lookupPresentLocation(
      cityName: selectedCity,
      zones: zones,
    );
    if (result is LocationFound) {
      final spot = result.location;
      _lastUsedLocationLabel = spot.label;
      _lastUsedZoneName = spot.zoneName;
      _lastUsedLat = spot.latitude;
      _lastUsedLng = spot.longitude;
      _persistLocation();
      notifyListeners();
    }
    return result;
  }

  void _persistLocation() {
    final p = _prefs;
    if (p == null) return;
    p.setString(_kLastLocationKey, _lastUsedLocationLabel ?? '');
    p.setString(_kLastZoneKey, _lastUsedZoneName ?? '');
    final lat = _lastUsedLat;
    final lng = _lastUsedLng;
    if (lat != null && lng != null) {
      p.setDouble(_kLastLatKey, lat);
      p.setDouble(_kLastLngKey, lng);
    } else {
      p.remove(_kLastLatKey);
      p.remove(_kLastLngKey);
    }
  }

  /// Clears the saved location and its persisted values.
  void _clearSavedLocation() {
    _lastUsedLocationLabel = null;
    _lastUsedZoneName = null;
    _lastUsedLat = null;
    _lastUsedLng = null;
    _prefs?.remove(_kLastLocationKey);
    _prefs?.remove(_kLastZoneKey);
    _prefs?.remove(_kLastLatKey);
    _prefs?.remove(_kLastLngKey);
  }

  /// Keeps the last typed landmark and zone, and drops stale coordinates when
  /// the landmark is now a different manual entry.
  void _rememberOrderLocation(String landmark, Zone zone) {
    if (landmark.isEmpty) return;
    final same = landmark == _lastUsedLocationLabel;
    _lastUsedLocationLabel = landmark;
    _lastUsedZoneName = zone.name;
    if (!same) {
      _lastUsedLat = null;
      _lastUsedLng = null;
    }
    _persistLocation();
  }

  // ---- Orders -----------------------------------------------------------
  final List<OrderModel> _localActive = [];
  final List<OrderModel> _localCompleted = [];
  final Map<String, OrderModel> _orders = {};
  final List<String> _myOrderCodes = [];

  OrderModel? _orderByCode(String code) {
    for (final o in _orders.values) {
      if (o.id == code) return o;
    }
    return _orders[code];
  }

  OrderModel? _orderById(String id) {
    final direct = _orders[id];
    if (direct != null) return direct;
    for (final o in _orders.values) {
      if (o.dbId == id) return o;
    }
    return null;
  }

  /// Keeps the map keyed by the database id when there is one.
  void _putOrder(OrderModel o) {
    _orders[o.dbId.isNotEmpty ? o.dbId : o.id] = o;
  }

  bool _isToday(int? ts) {
    if (ts == null) return false;
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    final now = DateTime.now();
    return d.year == now.year && d.month == now.month && d.day == now.day;
  }

  /// Live orders only. Cancelled and delivered orders never show here.
  List<OrderModel> get activeOrders {
    if (!liveMode) {
      return List.unmodifiable(_localActive.where((o) => o.isLive));
    }
    final list = _orders.values.where((o) => o.isLive).toList()
      ..sort((a, b) => b.placedAt.compareTo(a.placedAt));
    return List.unmodifiable(list);
  }

  /// Trips finished today, for the assistant console. In live mode this
  /// counts every order delivered today in the selected city, whichever
  /// rider it is assigned to.
  List<OrderModel> get completedOrders {
    if (!liveMode) return List.unmodifiable(_localCompleted);
    final list =
        _orders.values
            .where(
              (o) => o.isDelivered && _isToday(o.deliveredAt ?? o.placedAt),
            )
            .toList()
          ..sort(
            (a, b) => (b.deliveredAt ?? b.placedAt).compareTo(
              a.deliveredAt ?? a.placedAt,
            ),
          );
    return List.unmodifiable(list);
  }

  /// The customer's own orders (placed here or opened by tracking code).
  List<OrderModel> get allOrders {
    if (!liveMode) return [..._localActive, ..._localCompleted];
    final list = <OrderModel>[];
    final seen = <String>{};
    for (final code in _myOrderCodes) {
      final o = _orderByCode(code);
      if (o != null && seen.add(o.id)) list.add(o);
    }
    final tracked = _trackedId == null ? null : _orderByCode(_trackedId!);
    if (tracked != null && seen.add(tracked.id)) list.add(tracked);
    list.sort((a, b) => b.placedAt.compareTo(a.placedAt));
    return list;
  }

  /// Trips finished today. Each one adds its fee to the rider's earnings.
  int get tripsToday => completedOrders.length;
  int get earningsToday =>
      completedOrders.fold(0, (sum, o) => sum + o.totalFeeXaf);

  String? _trackedId;
  String? get trackedId => _trackedId;

  bool _trackedLoading = false;
  bool get trackedLoading => _trackedLoading;

  bool _trackedMissing = false;
  bool get trackedMissing => _trackedMissing;

  OrderModel? get trackedOrder {
    final id = _trackedId;
    if (id == null) return null;
    if (liveMode) return _orderByCode(id) ?? _orderById(id);
    return [
      ..._localActive,
      ..._localCompleted,
    ].where((o) => o.id == id).firstOrNull;
  }

  String? _lastDeliveredId;

  /// The order that just left the console, for the "See it as the customer"
  /// banner. Cleared when an order opens.
  OrderModel? get lastDelivered {
    final id = _lastDeliveredId;
    if (id == null) return null;
    if (liveMode) return _orderByCode(id) ?? _orderById(id);
    return [
      ..._localActive,
      ..._localCompleted,
    ].where((o) => o.id == id).firstOrNull;
  }

  // ---- Navigation and draft --------------------------------------------
  AppScreen _screen = AppScreen.home;
  AppScreen get screen => _screen;

  String _vendorId = 'half-mile';
  String get vendorId => _vendorId;
  Vendor get vendor {
    for (final v in _vendors) {
      if (v.id == _vendorId) return v;
    }
    if (_vendors.isNotEmpty) return _vendors.first;
    return vendorById(_vendorId);
  }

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
    _trackedLoading = false;
    _trackedMissing = false;
    _screen = AppScreen.order;
    notifyListeners();
    _subscribeTracked(id);
  }

  /// Opens the tracking screen for a public `/track/:code` link.
  Future<void> openTrackCode(String code) async {
    final clean = code.trim().toUpperCase();
    _trackedId = clean;
    _lastDeliveredId = null;
    _trackedMissing = false;
    _trackedLoading = true;
    _screen = AppScreen.order;
    notifyListeners();
    if (!liveMode) {
      _trackedLoading = false;
      _trackedMissing = trackedOrder == null;
      notifyListeners();
      return;
    }
    try {
      if (_orderByCode(clean) == null) {
        final row = await _service!.fetchOrderByCode(clean);
        if (row != null) {
          final o = _orderFromRow(row);
          _putOrder(o);
        }
      }
    } catch (_) {
      _lastError = 'Could not load order $clean.';
    }
    _trackedLoading = false;
    _trackedMissing = _orderByCode(clean) == null;
    _subscribeTracked(clean);
    notifyListeners();
  }

  void _subscribeTracked(String code) {
    final svc = _service;
    if (svc == null) return;
    final order = _orderByCode(code);
    if (order == null || order.dbId.isEmpty) return;
    _trackSub?.cancel();
    _trackSub = svc.streamOrder(order.dbId).listen((rows) {
      for (final row in rows) {
        final o = _orderFromRow(row);
        _putOrder(o);
      }
      notifyListeners();
    }, onError: (_) {});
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
    if (tab == AppScreen.vendor) _vendorId = firstVendorId('food');
    open(tab);
  }

  void addLines(
    OrderKind kind,
    String pickup,
    List<CartLine> newLines, {
    String? serviceType,
  }) {
    final merged = [for (final l in cartLines) l.copyWith()];
    for (final line in newLines) {
      final i = merged.indexWhere((l) => l.id == line.id);
      if (i >= 0) {
        merged[i] = merged[i].copyWith(qty: merged[i].qty + line.qty);
      } else {
        merged.add(line);
      }
    }
    _draft = Draft(
      kind: kind,
      pickup: pickup,
      lines: merged,
      serviceType: serviceType,
    );
    notifyListeners();
  }

  /// Changes the quantity of a cart line. A zero quantity removes the line.
  void setCartQty(String lineId, int qty) {
    final d = _draft;
    if (d == null) return;
    final merged = <CartLine>[];
    for (final l in d.lines) {
      if (l.id != lineId) {
        merged.add(l);
      } else if (qty > 0) {
        merged.add(l.copyWith(qty: qty));
      }
    }
    _draft = merged.isEmpty
        ? null
        : Draft(
            kind: d.kind,
            pickup: d.pickup,
            note: d.note,
            lines: merged,
            budgetXaf: d.budgetXaf,
            serviceType: d.serviceType,
            prescriptionUrl: d.prescriptionUrl,
          );
    notifyListeners();
  }

  /// Removes one cart line.
  void removeCartLine(String lineId) => setCartQty(lineId, 0);

  void addVendorLine(Vendor vendor, CartLine line) {
    final isShop =
        vendor.category == 'local_shop' || vendor.id == 'bota-market';
    addLines(
      isShop ? OrderKind.groceries : OrderKind.food,
      '${vendor.name}, ${vendor.zone}',
      [line],
      serviceType: isShop ? 'local_shop' : 'food',
    );
  }

  // ---- Order lifecycle --------------------------------------------------
  Future<bool> placeOrder(
    Draft draft, {
    required String zoneId,
    required Payment payment,
    required String landmark,
    required String phone,
  }) async {
    _lastError = null;
    final zone = _findZone(zoneId) ?? _defaultZone();
    // Keep the saved present-location point when this order delivers to that
    // same saved address. Any other landmark falls back to the zone centre.
    final useSavedPoint =
        landmark.isNotEmpty &&
        landmark == _lastUsedLocationLabel &&
        _lastUsedLat != null &&
        _lastUsedLng != null;
    final dropoffLat = useSavedPoint ? _lastUsedLat : null;
    final dropoffLng = useSavedPoint ? _lastUsedLng : null;
    final svc = _service;
    if (svc == null) {
      final vendor = draftAmount(draft);
      final order = OrderModel(
        id: 'NEBS-${_nextNumber()}',
        city: _selectedCity,
        kind: draft.kind,
        serviceType: draft.serviceType ?? '',
        pickup: draft.pickup,
        note: draft.note,
        zoneId: zone.id,
        lines: draft.lines,
        vendorAmountXaf: vendor,
        deliveryFeeXaf: zone.fee,
        payment: payment,
        placedAt: DateTime.now().millisecondsSinceEpoch,
        landmark: landmark,
        dropoffLat: dropoffLat,
        dropoffLng: dropoffLng,
        phone: phone,
        prescriptionUrl: draft.prescriptionUrl,
      );
      _localActive.insert(0, order);
      _trackedId = order.id;
      _draft = null;
      _screen = AppScreen.order;
      _rememberOrderLocation(landmark, zone);
      notifyListeners();
      return true;
    }

    final serviceType =
        draft.serviceType ??
        switch (draft.kind) {
          OrderKind.food => 'food',
          OrderKind.gas => 'gas',
          OrderKind.groceries => 'local_shop',
          OrderKind.parcel => 'parcel',
        };
    final row = <String, dynamic>{
      'city_id': city.id,
      'zone_id': zone.id,
      'service_type': serviceType,
      'customer_name': null,
      'customer_phone': phone.isEmpty ? null : phone,
      'pickup_landmark': draft.pickup,
      'dropoff_landmark': landmark.isEmpty ? null : landmark,
      'dropoff_lat': dropoffLat,
      'dropoff_lng': dropoffLng,
      'items_json': [for (final l in draft.lines) l.toJson()],
      'notes': draft.note,
      'prescription_url': draft.prescriptionUrl,
      'vendor_amount_xaf': draftAmount(draft),
      'delivery_fee_xaf': zone.fee,
      'errand_fee_xaf': 0,
      'payment_method': payment.dbValue,
      'payment_status': 'pending',
      'status': 'confirmed',
    };
    try {
      final inserted = await svc.insertOrder(row);
      final order = _orderFromRow(inserted);
      _putOrder(order);
      if (order.id.isNotEmpty) {
        _myOrderCodes
          ..remove(order.id)
          ..insert(0, order.id);
        if (_myOrderCodes.length > 50) {
          _myOrderCodes.removeRange(50, _myOrderCodes.length);
        }
        _prefs?.setStringList(_kMyOrdersKey, _myOrderCodes);
      }
      _trackedId = order.id;
      _lastDeliveredId = null;
      _draft = null;
      _screen = AppScreen.order;
      _rememberOrderLocation(landmark, zone);
      _subscribeTracked(order.id);
      notifyListeners();
      return true;
    } catch (_) {
      _lastError =
          'Could not place the order. Check the connection and try again.';
      notifyListeners();
      return false;
    }
  }

  /// The assistant console calls this. A delivered order moves to the
  /// completed list, so the trip count and earnings update at once.
  Future<void> advance(String id) async {
    if (!liveMode) {
      final i = _localActive.indexWhere((o) => o.id == id);
      if (i < 0) return;
      final order = _localActive[i];
      if (!order.isLive) return;
      final next = order.status.next;
      if (next.isDelivered) {
        _localActive.removeAt(i);
        _localCompleted.insert(0, order.copyWith(status: next));
        _lastDeliveredId = order.id;
      } else {
        _localActive[i] = order.copyWith(status: next);
      }
      notifyListeners();
      return;
    }

    final svc = _service!;
    final order = _orderByCode(id) ?? _orderById(id);
    if (order == null || !order.isLive || order.dbId.isEmpty) return;
    final next = order.status.next;
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final patch = <String, dynamic>{'status': next.dbValue};
    var updated = order.copyWith(status: next);

    if (next == OrderStatus.assigned) {
      patch['accepted_at'] = now.toUtc().toIso8601String();
      final riderId =
          order.riderId ??
          _signedInRider?.id ??
          _riders.where((r) => r.isLead).map((r) => r.id).firstOrNull;
      if (riderId != null) {
        patch['rider_id'] = riderId;
        String name = updated.rider;
        for (final r in _riders) {
          if (r.id == riderId) {
            name = r.name;
            break;
          }
        }
        updated = updated.copyWith(riderId: riderId, rider: name);
      }
      updated = updated.copyWith(acceptedAt: nowMs);
    } else if (next == OrderStatus.sourcing) {
      patch['picked_up_at'] = now.toUtc().toIso8601String();
      updated = updated.copyWith(pickedUpAt: nowMs);
    } else if (next == OrderStatus.delivered) {
      patch['delivered_at'] = now.toUtc().toIso8601String();
      updated = updated.copyWith(deliveredAt: nowMs);
    }

    try {
      await svc.updateOrder(order.dbId, patch);
      _orders[order.dbId] = updated;
      if (next.isDelivered) _lastDeliveredId = order.id;
      notifyListeners();
    } catch (_) {
      _lastError = 'Could not update the order. It may have changed.';
      notifyListeners();
    }
  }

  /// Changes one local demo order. Does nothing when the order is gone.
  void _updateLocal(String id, OrderModel Function(OrderModel) change) {
    final i = _localActive.indexWhere((o) => o.id == id);
    if (i < 0) return;
    _localActive[i] = change(_localActive[i]);
    notifyListeners();
  }

  Future<void> cancelOrder(String id) async {
    if (!liveMode) {
      _updateLocal(
        id,
        (o) => o.copyWith(cancelledAt: DateTime.now().millisecondsSinceEpoch),
      );
      return;
    }
    final svc = _service!;
    final order = _orderByCode(id) ?? _orderById(id);
    if (order == null || !order.isLive) return;
    try {
      final row = await svc.cancelByCode(order.id);
      final o = _orderFromRow(row);
      _putOrder(o);
      notifyListeners();
    } catch (_) {
      _lastError = 'Could not cancel the order.';
      notifyListeners();
    }
  }

  /// Sends the rider console's live GPS point for an order that is on the way.
  /// Returns true when the point was saved for the customer tracking screen.
  Future<bool> sendRiderLocation(String id, double lat, double lng) async {
    if (lat.isNaN || lng.isNaN || lat.abs() > 90 || lng.abs() > 180) {
      return false;
    }
    if (lat == 0 && lng == 0) return false;
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    if (!liveMode) {
      final i = _localActive.indexWhere((o) => o.id == id);
      if (i < 0) return false;
      final order = _localActive[i];
      if (!order.isLive || order.status != OrderStatus.enRoute) return false;
      _localActive[i] = order.copyWith(
        riderLat: lat,
        riderLng: lng,
        riderLocationAt: nowMs,
      );
      notifyListeners();
      return true;
    }
    final svc = _service!;
    final order = _orderByCode(id) ?? _orderById(id);
    if (order == null ||
        !order.isLive ||
        order.status != OrderStatus.enRoute ||
        order.dbId.isEmpty) {
      return false;
    }
    try {
      await svc.updateRiderLocation(order.dbId, lat, lng, now);
      _orders[order.dbId] = order.copyWith(
        riderLat: lat,
        riderLng: lng,
        riderLocationAt: nowMs,
      );
      notifyListeners();
      return true;
    } catch (_) {
      _lastError = 'Could not send the live location.';
      notifyListeners();
      return false;
    }
  }

  Future<void> assignRider(String id, String riderName) async {
    if (!liveMode) {
      _updateLocal(id, (o) => o.copyWith(rider: riderName));
      return;
    }
    final svc = _service!;
    final order = _orderByCode(id) ?? _orderById(id);
    if (order == null || !order.isLive || order.dbId.isEmpty) return;
    Rider? match;
    for (final r in _riders) {
      if (r.name == riderName) {
        match = r;
        break;
      }
    }
    if (match == null) return;
    try {
      await svc.updateOrder(order.dbId, {'rider_id': match.id});
      _orders[order.dbId] = order.copyWith(
        rider: match.name,
        riderId: match.id,
      );
      notifyListeners();
    } catch (_) {
      _lastError = 'Could not assign the rider.';
      notifyListeners();
    }
  }

  Future<void> toggleDelay(String id) async {
    if (!liveMode) {
      _updateLocal(id, (o) => o.copyWith(delayed: !o.delayed));
      return;
    }
    final svc = _service!;
    final order = _orderByCode(id) ?? _orderById(id);
    if (order == null || !order.isLive || order.dbId.isEmpty) return;
    final turnOn = !order.delayed;
    final note = turnOn ? delayNotice : null;
    try {
      await svc.updateOrder(order.dbId, {'delay_alert_note': note});
      _orders[order.dbId] = order.copyWith(
        delayed: turnOn,
        delayNote: note,
        clearDelayNote: !turnOn,
      );
      notifyListeners();
    } catch (_) {
      _lastError = 'Could not update the delay alert.';
      notifyListeners();
    }
  }

  Draft? draftFrom(String id) {
    final old =
        allOrders.where((o) => o.id == id).firstOrNull ??
        (liveMode ? _orderByCode(id) : null);
    if (old == null) return null;
    return Draft(
      kind: old.kind,
      pickup: old.pickup,
      note: old.note,
      lines: old.lines,
      serviceType: old.serviceType.isEmpty ? null : old.serviceType,
    );
  }

  String zoneFor(String id) {
    final old =
        allOrders.where((o) => o.id == id).firstOrNull ??
        (liveMode ? _orderByCode(id) : null);
    return old?.zoneId ?? defaultZoneId;
  }

  /// Shareable public tracking link for WhatsApp.
  String trackingLink(String code) {
    final origin = Uri.base.origin;
    final base = origin.startsWith('http') ? origin : kPublicDemoOrigin;
    return '$base/track/$code';
  }

  // ---- Presenter tools ---------------------------------------------------
  int _demoSeq = 0;

  /// Drops a fresh customer order into the console. Food, then gas, etc.
  Future<OrderModel?> simulateIncoming() async {
    final svc = _service;
    if (svc == null) {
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
      _localActive.insert(0, order);
      notifyListeners();
      return order;
    }

    final zoneList = zones;
    final zone = zoneList.firstWhere(
      (z) => z.name == 'Down Beach',
      orElse: () => _defaultZone(),
    );
    final row = <String, dynamic>{
      'city_id': city.id,
      'zone_id': zone.id,
      'service_type': _demoSeq++ % 2 == 0 ? 'food' : 'gas',
      'customer_phone': '+237 675 22 11 00',
      'pickup_landmark': _demoSeq % 2 == 1
          ? 'Down Beach Grill, Down Beach'
          : 'Tradex Depot, Half Mile',
      'dropoff_landmark': 'Down Beach, near lighthouse',
      'items_json': [
        {
          'id': 'demo-item',
          'name': 'Grilled Bar Fish',
          'price': 4500,
          'qty': 1,
        },
      ],
      'notes': 'Simulated incoming order',
      'vendor_amount_xaf': 4500,
      'delivery_fee_xaf': zone.fee,
      'errand_fee_xaf': 0,
      'payment_method': 'cash',
      'payment_status': 'pending',
      'status': 'confirmed',
    };
    try {
      final inserted = await svc.insertOrder(row);
      final order = _orderFromRow(inserted);
      _putOrder(order);
      notifyListeners();
      return order;
    } catch (_) {
      _lastError = 'Could not simulate an order.';
      notifyListeners();
      return null;
    }
  }

  /// Puts the app back on the seeded local demo state, or reloads live data.
  Future<void> resetDemo() async {
    _localActive.clear();
    _localCompleted.clear();
    _orders.clear();
    _myOrderCodes.clear();
    _prefs?.remove(_kMyOrdersKey);
    _draft = null;
    _errandTab = 0;
    _trackedId = null;
    _lastDeliveredId = null;
    _riderTab = 0;
    _demoSeq = 0;
    _clearSavedLocation();
    _vendorId = 'half-mile';
    _screen = AppScreen.home;
    if (liveMode) {
      _trackSub?.cancel();
      final active = _cities.where((c) => c.active).toList();
      _selectedCity = active.isNotEmpty ? active.first.name : _selectedCity;
      try {
        await _loadCityData(city);
      } catch (_) {
        _lastError = 'Could not reload live data.';
      }
    } else {
      _selectedCity = 'Limbe';
      _cities = cities;
      _zonesByCity
        ..clear()
        ..['Limbe'] = limbeZones;
      _vendors = [...vendors, ...fallbackExtraVendors, ...fallbackGasVendors];
      _seed();
    }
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

  // ---- Supabase loading and mapping -------------------------------------
  Future<void> _loadLive() async {
    final svc = _service!;
    final cityRows = await svc.fetchCities();
    final parsed = <City>[];
    for (final row in cityRows) {
      parsed.add(
        City(
          row['name'] as String,
          id: row['id'] as String,
          active: row['is_active'] == true,
        ),
      );
    }
    if (parsed.isNotEmpty) {
      _cities = parsed;
      final active = parsed.where((c) => c.active).toList();
      _selectedCity = active.isNotEmpty ? active.first.name : parsed.first.name;
    }
    await _loadCityData(city);
    _authSub?.cancel();
    _authSub = svc.authChanges.listen((_) => _syncAuth());
  }

  Future<void> _loadCityData(City target, {bool subscribe = true}) async {
    final svc = _service!;
    if (target.id.isEmpty) return;
    final zoneRows = await svc.fetchZones(target.id);
    final zoneList = [
      for (final z in zoneRows)
        Zone(
          z['id'] as String,
          z['name'] as String,
          (z['delivery_fee_xaf'] as num?)?.toInt() ?? 0,
        ),
    ];
    _zonesByCity[target.name] = zoneList;
    if (zoneList.isNotEmpty) {
      _cities = [
        for (final c in _cities)
          c.name == target.name
              ? City(c.name, id: c.id, active: c.active, zones: zoneList)
              : c,
      ];
    }

    final vendorRows = await svc.fetchVendors(target.id);
    final parsedVendors = [for (final r in vendorRows) _vendorFromRow(r)];
    _vendors = parsedVendors.isEmpty
        ? [...vendors, ...fallbackExtraVendors, ...fallbackGasVendors]
        : parsedVendors;
    _vendorId = firstVendorId('food');

    final riderRows = await svc.fetchRiders(target.id);
    if (riderRows.isNotEmpty) {
      _riders = [for (final r in riderRows) _riderFromRow(r)];
    }

    _orders.clear();
    final activeRows = await svc.fetchActiveOrders(target.id);
    for (final r in activeRows) {
      final o = _orderFromRow(r);
      _putOrder(o);
    }
    final doneRows = await svc.fetchDeliveredToday(target.id);
    for (final r in doneRows) {
      final o = _orderFromRow(r);
      _putOrder(o);
    }

    if (!subscribe) return;
    _ordersSub?.cancel();
    _ordersSub = svc.streamCityOrders(target.id).listen((rows) {
      for (final row in rows) {
        final o = _orderFromRow(row);
        _putOrder(o);
      }
      notifyListeners();
    }, onError: (_) {});
    _ridersSub?.cancel();
    _ridersSub = svc.streamRiders(target.id).listen((rows) {
      if (rows.isEmpty) return;
      _riders = [for (final r in rows) _riderFromRow(r)];
      final signed = _signedInRider;
      if (signed != null) {
        for (final r in _riders) {
          if (r.id == signed.id) _signedInRider = r;
        }
      }
      notifyListeners();
    }, onError: (_) {});
  }

  int? _ts(dynamic value) {
    if (value == null) return null;
    final parsed = DateTime.tryParse(value.toString());
    return parsed?.toLocal().millisecondsSinceEpoch;
  }

  String _cityNameForId(String? id) {
    for (final c in _cities) {
      if (c.id == id) return c.name;
    }
    return _selectedCity;
  }

  Rider _riderFromRow(Map<String, dynamic> row) => Rider(
    id: row['id'] as String,
    userId: row['user_id'] as String?,
    name: row['full_name'] as String? ?? '',
    phone: row['phone'] as String? ?? '',
    plate: row['bike_plate'] as String? ?? '',
    isOnline: row['is_online'] == true,
    role: row['role'] as String? ?? 'rider',
  );

  Dish _dishFromRow(Map<String, dynamic> row) {
    final name = row['name'] as String? ?? '';
    final meta = fallbackDishByName(name);
    return Dish(
      row['id'] as String? ?? '',
      name,
      (row['price_xaf'] as num?)?.toInt() ?? 0,
      meta?.category ?? 'Local Dishes',
      meta?.img ?? 'assets/img/dishes/roasted-fish.jpg',
      description: row['description'] as String?,
    );
  }

  Vendor _vendorFromRow(Map<String, dynamic> row) {
    final name = row['name'] as String? ?? '';
    final category = row['category'] as String? ?? 'food';
    final landmark = row['landmark'] as String? ?? '';
    final meta = fallbackVendorByName(name);
    final zone =
        meta?.zone ??
        (landmark.contains(',')
            ? landmark.split(',').first.trim()
            : landmark.trim());
    final rawItems = row['menu_items'];
    final items = <Dish>[];
    if (rawItems is List) {
      for (final item in rawItems) {
        if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          if (map['is_available'] != false) items.add(_dishFromRow(map));
        }
      }
    }
    return Vendor(
      row['id'] as String? ?? '',
      name,
      zone.isEmpty ? _selectedCity : zone,
      meta?.rating ?? 4.6,
      meta?.img ?? vendorImageForCategory(category),
      items,
      category: category,
      landmark: landmark,
      phone: row['phone'] as String? ?? '',
      isSpotlight: row['is_spotlight'] == true,
    );
  }

  OrderModel _orderFromRow(Map<String, dynamic> row) {
    final serviceType = row['service_type'] as String? ?? 'food';
    final zoneId = row['zone_id'] as String? ?? '';
    final riderId = row['rider_id'] as String?;
    var riderName = assistantName;
    if (riderId != null) {
      for (final r in _riders) {
        if (r.id == riderId) {
          riderName = r.name;
          break;
        }
      }
    }
    final rawStatus = row['status'] as String? ?? 'confirmed';
    final cancelledTs = _ts(row['cancelled_at']);
    final created =
        _ts(row['created_at']) ?? DateTime.now().millisecondsSinceEpoch;
    final delay = row['delay_alert_note'] as String?;
    final lines = <CartLine>[];
    final rawItems = row['items_json'];
    if (rawItems is List) {
      for (final item in rawItems) {
        if (item is Map) {
          lines.add(CartLine.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return OrderModel(
      id: row['tracking_code'] as String? ?? '',
      dbId: row['id'] as String? ?? '',
      city: _cityNameForId(row['city_id'] as String?),
      kind: orderKindFromServiceType(serviceType),
      serviceType: serviceType,
      pickup: row['pickup_landmark'] as String? ?? '',
      note: row['notes'] as String?,
      zoneId: zoneId,
      lines: lines,
      vendorAmountXaf: (row['vendor_amount_xaf'] as num?)?.toInt() ?? 0,
      deliveryFeeXaf: (row['delivery_fee_xaf'] as num?)?.toInt() ?? 0,
      errandFeeXaf: (row['errand_fee_xaf'] as num?)?.toInt() ?? 0,
      payment: paymentFromDb(row['payment_method'] as String?),
      placedAt: created,
      status: rawStatus == 'cancelled'
          ? OrderStatus.confirmed
          : orderStatusFromDb(rawStatus),
      rider: riderName,
      riderId: riderId,
      riderLat: (row['rider_lat'] as num?)?.toDouble(),
      riderLng: (row['rider_lng'] as num?)?.toDouble(),
      riderLocationAt: _ts(row['rider_location_at']),
      delayed: delay != null && delay.trim().isNotEmpty,
      delayNote: delay,
      landmark: row['dropoff_landmark'] as String?,
      dropoffLat: (row['dropoff_lat'] as num?)?.toDouble(),
      dropoffLng: (row['dropoff_lng'] as num?)?.toDouble(),
      phone: row['customer_phone'] as String?,
      cancelledAt: cancelledTs ?? (rawStatus == 'cancelled' ? created : null),
      acceptedAt: _ts(row['accepted_at']),
      pickedUpAt: _ts(row['picked_up_at']),
      deliveredAt: _ts(row['delivered_at']),
      prescriptionUrl: row['prescription_url'] as String?,
    );
  }

  // ---- Local fallback seed ---------------------------------------------
  void _seed() {
    final now = DateTime.now().millisecondsSinceEpoch;

    _localActive.add(
      OrderModel(
        id: 'NEBS-4820',
        city: 'Limbe',
        kind: OrderKind.gas,
        serviceType: 'gas',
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
      _localCompleted.add(
        OrderModel(
          id: 'NEBS-$id',
          city: 'Limbe',
          kind: kind,
          serviceType: switch (kind) {
            OrderKind.food => 'food',
            OrderKind.gas => 'gas',
            OrderKind.groceries => 'local_shop',
            OrderKind.parcel => 'parcel',
          },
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

  @override
  void dispose() {
    _ordersSub?.cancel();
    _trackSub?.cancel();
    _ridersSub?.cancel();
    _authSub?.cancel();
    super.dispose();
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
