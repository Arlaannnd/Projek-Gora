import 'package:supabase_flutter/supabase_flutter.dart';

/// Shortcut global untuk mengakses Supabase client.
/// Penggunaan: `supabaseClient.from('lapangan').select()`
SupabaseClient get supabaseClient => Supabase.instance.client;

// Nama-nama tabel Supabase — konstanta agar tidak typo
class SupabaseTables {
  static const String profiles = 'profiles';
  static const String lapangan = 'lapangan';
  static const String jadwal = 'jadwal';
  static const String pemesanan = 'pemesanan';
  static const String pembayaran = 'pembayaran';
}
