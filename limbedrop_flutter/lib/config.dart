/// Supabase connection values, passed at build time:
///
///   flutter build web --release \
///     --dart-define=SUPABASE_URL=`https://<project-ref>.supabase.co` \
///     --dart-define=SUPABASE_ANON_KEY=`<anon-or-publishable-key>`
///
/// When both are empty, the app runs on its local demo data.
const kSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
const kSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

/// Public web origin used for shareable tracking links when the app is not
/// served from the public demo domain.
const kPublicDemoOrigin = 'https://nebs-t-demo-9dviq1.freebuff.site';
