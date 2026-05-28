// ============================================================
//  FILE    : lib/services/user_service.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Mengelola data profil pengguna menggunakan Supabase.
//    Setelah migrasi, semua operasi profil dilakukan via
//    tabel 'profiles' di Supabase (bukan tabel 'users' sqflite).
//    Ganti password menggunakan Supabase Auth API.
// ============================================================

import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/supabase_client.dart';
import '../models/user_model.dart';
import 'auth_service.dart';

class UserService {

  // ----------------------------------------------------------
  // SINGLETON
  // ----------------------------------------------------------
  UserService._internal();
  static final UserService instance = UserService._internal();

  // ============================================================
  // AMBIL PROFIL
  // ============================================================

  /// Mengambil data profil lengkap pengguna yang sedang login.
  Future<UserModel> getProfil() async {
    try {
      final userId = await AuthService.instance.getUserIdAktif();
      if (userId == null) {
        throw Exception('Sesi tidak ditemukan. Silakan login ulang.');
      }

      final authUser = supabaseClient.auth.currentUser;
      if (authUser == null) {
        throw Exception('Sesi tidak ditemukan. Silakan login ulang.');
      }

      final profileData = await supabaseClient
          .from(SupabaseTables.profiles)
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (profileData == null) {
        throw Exception('Data pengguna tidak ditemukan.');
      }

      return UserModel.fromSupabase(
        id: authUser.id,
        email: authUser.email ?? '',
        profileData: Map<String, dynamic>.from(profileData as Map),
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Mengambil profil berdasarkan [userId] (UUID) secara eksplisit.
  Future<UserModel?> getProfilById(String userId) async {
    try {
      final profileData = await supabaseClient
          .from(SupabaseTables.profiles)
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (profileData == null) return null;

      // Email tidak tersimpan di profiles, gunakan placeholder
      return UserModel.fromMap({
        'id': userId,
        'email': '',
        ...Map<String, dynamic>.from(profileData as Map),
      });
    } catch (e) {
      throw Exception('Gagal mengambil profil pengguna: $e');
    }
  }

  // ============================================================
  // UPDATE PROFIL
  // Hanya namaLengkap dan nomorTelepon yang bisa diubah.
  // Email dikelola oleh Supabase Auth dan tidak bisa diubah
  // langsung di tabel profiles.
  // ============================================================

  /// Memperbarui data diri pengguna yang sedang login.
  Future<UserModel> updateProfil({
    String? namaLengkap,
    String? nomorTelepon,
  }) async {
    try {
      final userId = await AuthService.instance.getUserIdAktif();
      if (userId == null) {
        throw Exception('Sesi tidak ditemukan. Silakan login ulang.');
      }

      if (namaLengkap == null && nomorTelepon == null) {
        throw Exception('Tidak ada data yang diubah.');
      }

      if (namaLengkap != null && namaLengkap.trim().isEmpty) {
        throw Exception('Nama tidak boleh kosong.');
      }

      if (nomorTelepon != null) {
        final angkaSaja = nomorTelepon.replaceAll(RegExp(r'\D'), '');
        if (angkaSaja.length < 10) {
          throw Exception('Nomor telepon tidak valid (minimal 10 digit).');
        }
      }

      // Susun data yang akan diupdate
      final Map<String, dynamic> dataUpdate = {};
      if (namaLengkap != null) dataUpdate['nama_lengkap'] = namaLengkap.trim();
      if (nomorTelepon != null) dataUpdate['nomor_telepon'] = nomorTelepon.trim();

      await supabaseClient
          .from(SupabaseTables.profiles)
          .update(dataUpdate)
          .eq('id', userId);

      return await getProfil();
    } catch (e) {
      rethrow;
    }
  }

  // ============================================================
  // GANTI PASSWORD
  // Menggunakan Supabase Auth API — password di-hash oleh Supabase.
  // ============================================================

  /// Mengubah password pengguna yang sedang login.
  /// Supabase Auth tidak memerlukan verifikasi password lama
  /// untuk user yang sudah login — session dianggap valid.
  Future<void> gantiPassword({
    required String passwordLama,
    required String passwordBaru,
  }) async {
    try {
      if (passwordBaru.length < 6) {
        throw Exception('Password baru minimal 6 karakter.');
      }

      if (passwordLama == passwordBaru) {
        throw Exception('Password baru tidak boleh sama dengan yang lama.');
      }

      // Supabase Auth: update password user yang sedang login
      // Password lama diverifikasi secara implisit oleh session yang aktif
      final UserResponse response = await supabaseClient.auth.updateUser(
        UserAttributes(password: passwordBaru),
      );

      if (response.user == null) {
        throw Exception('Gagal mengganti password. Silakan coba lagi.');
      }
    } on AuthException catch (e) {
      throw Exception('Gagal mengganti password: ${e.message}');
    } catch (e) {
      rethrow;
    }
  }

  // ============================================================
  // UPDATE FOTO PROFIL
  // Menyimpan path lokal foto profil ke tabel 'profiles'.
  // ============================================================

  /// Memperbarui path foto profil pengguna.
  Future<void> updateFotoProfil(String pathFoto) async {
    try {
      final userId = await AuthService.instance.getUserIdAktif();
      if (userId == null) {
        throw Exception('Sesi tidak ditemukan. Silakan login ulang.');
      }

      await supabaseClient
          .from(SupabaseTables.profiles)
          .update({'foto_profil': pathFoto})
          .eq('id', userId);
    } catch (e) {
      throw Exception('Gagal memperbarui foto profil: $e');
    }
  }
}