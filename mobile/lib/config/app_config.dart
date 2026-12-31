/// Runtime configuration loaded strictly from `--dart-define` values.
/// Never embed secret keys (e.g. Razorpay secret or Supabase service role) here.
class AppConfig {
  const AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// Hosted Vercel URL of the `cinema-3d` Three.js auditorium app.
  static const String cinema3dBaseUrl = String.fromEnvironment(
    'CINEMA_3D_URL',
    defaultValue: 'http://10.0.2.2:5173',
  );

  /// Optional Razorpay public key ID (safe client key; order creation & HMAC verification stay server-side).
  static const String razorpayKeyId = String.fromEnvironment(
    'RAZORPAY_KEY_ID',
    defaultValue: '',
  );

  static const int maxTicketsPerBooking = 10;

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
