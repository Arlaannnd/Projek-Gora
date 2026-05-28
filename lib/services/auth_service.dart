// ============================================================
//  FILE    : lib/services/auth_service.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Mengelola autentikasi pengguna menggunakan Supabase Auth.
//    Setelah migrasi dari sqflite, semua operasi auth
//    (register, login, logout, session) dilakukan via
//    Supabase Auth SDK — tidak lagi menggunakan SharedPreferences
//    atau tabel users manual.
//
//    Alur data:
//    - Register: supabase.auth.signUp() → insert ke tabel 'profiles'
//    - Login: supabase.auth.signInWithPassword()
//    - Logout: supabase.auth.signOut()
//    - Session: supabase.auth.currentSession (otomatis persisten)
// ============================================================

import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/supabase_client.dart';
import '../models/user_model.dart';

class AuthService {
  // ----------------------------------------------------------
  // SINGLETON
  // ----------------------------------------------------------
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  // ============================================================
  // REGISTER
  // Mendaftarkan akun baru via Supabase Auth, lalu menyimpan
  // data profil tambahan (nama, nomor telepon) ke tabel 'profiles'.
  // ============================================================
  Future<UserModel> register({
    required String namaLengkap,
    required String email,
    required String nomorTelepon,
    required String password,
  }) async {
    try {
      // 1. Daftarkan akun ke Supabase Auth
      //    Supabase otomatis hash password — tidak perlu bcrypt manual
      final AuthResponse response = await supabaseClient.auth.signUp(
        email: email,
        password: password,
      );

      final User? authUser = response.user;
      if (authUser == null) {
        throw Exception('Registrasi gagal. Silakan coba lagi.');
      }

      // 2. Simpan data profil tambahan ke tabel 'profiles'
      //    id di tabel profiles = UUID dari Supabase Auth
      final now = DateTime.now().toIso8601String();
      await supabaseClient.from(SupabaseTables.profiles).insert({
        'id': authUser.id,
        'nama_lengkap': namaLengkap,
        'nomor_telepon': nomorTelepon,
        'foto_profil': null,
        'created_at': now,
      });

      // 3. Kembalikan UserModel yang berisi semua data
      return UserModel(
        id: authUser.id,
        namaLengkap: namaLengkap,
        email: email,
        nomorTelepon: nomorTelepon,
        createdAt: now,
      );
    } on AuthException catch (e) {
      // Terjemahkan pesan error Supabase Auth ke bahasa Indonesia
      throw Exception(_terjemahkanErrorAuth(e.message));
    } catch (e) {
      rethrow;
    }
  }

  // ============================================================
  // LOGIN
  // Verifikasi email + password via Supabase Auth.
  // Session otomatis disimpan oleh Supabase SDK.
  // ============================================================
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    try {
      final AuthResponse response = await supabaseClient.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final User? authUser = response.user;
      if (authUser == null) {
        throw Exception('Login gagal. Periksa kembali email dan password.');
      }

      // Ambil data profil dari tabel 'profiles'
      final profileData = await supabaseClient
          .from(SupabaseTables.profiles)
          .select()
          .eq('id', authUser.id)
          .maybeSingle();

      return UserModel.fromSupabase(
        id: authUser.id,
        email: authUser.email ?? email,
        profileData: profileData != null
            ? Map<String, dynamic>.from(profileData as Map)
            : {},
      );
    } on AuthException catch (e) {
      throw Exception(_terjemahkanErrorAuth(e.message));
    } catch (e) {
      rethrow;
    }
  }

  // ============================================================
  // LOGOUT
  // Hapus session Supabase Auth (token dihapus dari storage lokal).
  // ============================================================
  Future<void> logout() async {
    try {
      await supabaseClient.auth.signOut();
    } on AuthException catch (e) {
      throw Exception('Gagal logout: ${e.message}');
    }
  }

  // ============================================================
  // SESSION MANAGEMENT
  // Supabase SDK secara otomatis mempertahankan session (token
  // disimpan di secure storage). Tidak perlu SharedPreferences.
  // ============================================================

  /// Cek apakah ada pengguna yang sedang login.
  /// Berguna di SplashScreen untuk routing awal.
  Future<bool> isLoggedIn() async {
    final session = supabaseClient.auth.currentSession;
    return session != null;
  }

  /// Ambil data sesi aktif dalam bentuk Map.
  /// Mengembalikan null jika belum login.
  Future<Map<String, dynamic>?> getSesiAktif() async {
    final user = supabaseClient.auth.currentUser;
    if (user == null) return null;

    return {
      'id': user.id,
      'email': user.email ?? '',
    };
  }

  /// Ambil user_id (UUID) dari sesi aktif.
  /// Mengembalikan null jika belum login.
  Future<String?> getUserIdAktif() async {
    return supabaseClient.auth.currentUser?.id;
  }

  /// Ambil data pengguna lengkap yang sedang login
  /// (gabungan dari Supabase Auth + tabel profiles).
  Future<UserModel?> getUserAktif() async {
    final authUser = supabaseClient.auth.currentUser;
    if (authUser == null) return null;

    final profileData = await supabaseClient
        .from(SupabaseTables.profiles)
        .select()
        .eq('id', authUser.id)
        .maybeSingle();

    if (profileData == null) return null;

    return UserModel.fromSupabase(
      id: authUser.id,
      email: authUser.email ?? '',
      profileData: Map<String, dynamic>.from(profileData as Map),
    );
  }

  // ----------------------------------------------------------
  // HELPER PRIBADI
  // ----------------------------------------------------------

  /// Terjemahkan pesan error Supabase Auth ke bahasa Indonesia
  /// agar lebih ramah pengguna.
  String _terjemahkanErrorAuth(String message) {
    final lower = message.toLowerCase();

    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid credentials')) {
      return 'Email atau password salah. Periksa kembali data Anda.';
    }
    if (lower.contains('email already registered') ||
        lower.contains('user already registered')) {
      return 'Email ini sudah terdaftar. Gunakan email lain atau login.';
    }
    if (lower.contains('password should be at least')) {
      return 'Password minimal 6 karakter.';
    }
    if (lower.contains('unable to validate email address')) {
      return 'Format email tidak valid.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Cek inbox email Anda.';
    }
    if (lower.contains('network') || lower.contains('connection')) {
      return 'Tidak ada koneksi internet. Periksa jaringan Anda.';
    }

    // Kembalikan pesan asli jika tidak ada terjemahan
    return message;
  }
}
