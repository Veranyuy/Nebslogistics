import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';

/// Thin wrapper around the Supabase client. All table names and queries live
/// here so the screens only talk to [AppState].
class SupabaseService {
  SupabaseService(this.client);

  final SupabaseClient client;

  static bool _initialized = false;

  static bool get isConfigured =>
      kSupabaseUrl.trim().isNotEmpty && kSupabaseAnonKey.trim().isNotEmpty;

  static Future<void> init() async {
    if (!isConfigured || _initialized) return;
    await Supabase.initialize(
      url: kSupabaseUrl,
      publishableKey: kSupabaseAnonKey,
    );
    _initialized = true;
  }

  static SupabaseService? get instance =>
      _initialized ? SupabaseService(Supabase.instance.client) : null;

  // ---- Reference data ----------------------------------------------------
  Future<List<Map<String, dynamic>>> fetchCities() async {
    final rows = await client.from('cities').select().order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> fetchZones(String cityId) async {
    final rows = await client
        .from('zones')
        .select()
        .eq('city_id', cityId)
        .order('delivery_fee_xaf');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> fetchVendors(String cityId) async {
    final rows = await client
        .from('vendors')
        .select('*, menu_items(*)')
        .eq('city_id', cityId)
        .eq('is_active', true)
        .order('name');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> fetchRiders(String cityId) async {
    final rows = await client
        .from('riders')
        .select()
        .eq('city_id', cityId)
        .order('role');
    return List<Map<String, dynamic>>.from(rows);
  }

  // ---- Orders ------------------------------------------------------------
  Future<Map<String, dynamic>> insertOrder(Map<String, dynamic> row) async {
    final inserted = await client.from('orders').insert(row).select().single();
    return Map<String, dynamic>.from(inserted);
  }

  Future<Map<String, dynamic>?> fetchOrderByCode(String code) async {
    final rows = await client.rpc(
      'get_order_by_tracking_code',
      params: {'p_code': code},
    );
    if (rows is List && rows.isNotEmpty) {
      return Map<String, dynamic>.from(rows.first as Map);
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> fetchActiveOrders(String cityId) async {
    final rows = await client
        .from('orders')
        .select()
        .eq('city_id', cityId)
        .not('status', 'in', '("cancelled","delivered")')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> fetchDeliveredToday(String cityId) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toUtc();
    final rows = await client
        .from('orders')
        .select()
        .eq('city_id', cityId)
        .eq('status', 'delivered')
        .gte('delivered_at', start.toIso8601String())
        .order('delivered_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>> cancelByCode(String code) async {
    final result = await client.rpc(
      'cancel_order_by_code',
      params: {'p_code': code},
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> updateOrder(String id, Map<String, dynamic> patch) async {
    await client.from('orders').update(patch).eq('id', id);
  }

  /// Writes the rider's live GPS point onto an order while it is on the way.
  Future<void> updateRiderLocation(
    String id,
    double lat,
    double lng,
    DateTime at,
  ) async {
    await client
        .from('orders')
        .update({
          'rider_lat': lat,
          'rider_lng': lng,
          'rider_location_at': at.toUtc().toIso8601String(),
        })
        .eq('id', id);
  }

  Stream<List<Map<String, dynamic>>> streamOrder(String id) => client
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('id', id)
      .map((rows) => List<Map<String, dynamic>>.from(rows));

  Stream<List<Map<String, dynamic>>> streamCityOrders(String cityId) => client
      .from('orders')
      .stream(primaryKey: ['id'])
      .eq('city_id', cityId)
      .map((rows) => List<Map<String, dynamic>>.from(rows));

  Stream<List<Map<String, dynamic>>> streamRiders(String cityId) => client
      .from('riders')
      .stream(primaryKey: ['id'])
      .eq('city_id', cityId)
      .map((rows) => List<Map<String, dynamic>>.from(rows));

  // ---- Auth --------------------------------------------------------------
  User? get currentUser => client.auth.currentUser;

  Stream<AuthState> get authChanges => client.auth.onAuthStateChange;

  Future<AuthResponse> signIn(String email, String password) =>
      client.auth.signInWithPassword(email: email, password: password);

  Future<AuthResponse> signUp(
    String email,
    String password,
    String fullName,
  ) => client.auth.signUp(
    email: email,
    password: password,
    data: {'full_name': fullName},
  );

  Future<void> signOut() => client.auth.signOut();

  Future<Map<String, dynamic>?> fetchRiderForUser(String userId) async {
    final row = await client
        .from('riders')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  Future<void> setRiderOnline(String riderId, bool online) async {
    await client.from('riders').update({'is_online': online}).eq('id', riderId);
  }
}
