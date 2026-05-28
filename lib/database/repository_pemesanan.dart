// ============================================================
//  FILE    : lib/database/repository_pemesanan.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Repository untuk tabel 'pemesanan' di Supabase.
//    Menggantikan DaoPemesanan yang sebelumnya menggunakan sqflite.
//
//    CATATAN PENTING tentang ATOMISITAS:
//    Di sqflite, kita bisa menggunakan db.transaction() untuk
//    membungkus beberapa operasi secara atomik. Di Supabase,
//    atomisitas untuk beberapa tabel dilakukan secara sequential
//    dengan pengecekan ketat. Supabase mendukung PostgreSQL RLS
//    yang mencegah race condition di server side.
//
//    Untuk production yang membutuhkan atomisitas penuh,
//    gunakan Supabase Edge Function atau PostgreSQL stored procedure.
// ============================================================

import '../models/pemesanan_model.dart';
import '../models/jadwal_model.dart';
import 'supabase_client.dart';
import 'repository_jadwal.dart';

class RepositoryPemesanan {

  // Singleton
  RepositoryPemesanan._internal();
  static final RepositoryPemesanan instance = RepositoryPemesanan._internal();

  final RepositoryJadwal _repoJadwal = RepositoryJadwal.instance;

  // ----------------------------------------------------------
  // CREATE – Membuat pemesanan baru
  // ----------------------------------------------------------

  /// Membuat pemesanan baru secara AMAN dengan double-check ketersediaan.
  ///
  /// Alur:
  ///   1. Cek ulang status slot (antisipasi race condition)
  ///   2. Insert pemesanan ke tabel pemesanan
  ///   3. Update status jadwal → 'Terpesan'
  ///
  /// Mengembalikan id pemesanan baru.
  Future<int> insertPemesanan(PemesananModel pemesanan) async {
    // LANGKAH 1: Cek ulang ketersediaan slot sebelum insert
    final slotTersedia = await _repoJadwal.isSlotTersedia(pemesanan.jadwalId);
    if (!slotTersedia) {
      throw Exception(
        'Slot jadwal sudah tidak tersedia. Silakan pilih tanggal lain.',
      );
    }

    // LANGKAH 2: Insert pemesanan
    final response = await supabaseClient
        .from(SupabaseTables.pemesanan)
        .insert(pemesanan.toMap())
        .select('id')
        .single();

    final pemesananId = (response as Map<String, dynamic>)['id'] as int;

    // LANGKAH 3: Update status slot jadwal → Terpesan
    await _repoJadwal.updateStatusJadwal(
      pemesanan.jadwalId,
      StatusJadwal.terpesan,
    );

    return pemesananId;
  }

  // ----------------------------------------------------------
  // READ – Mengambil data pemesanan
  // ----------------------------------------------------------

  /// Mengambil semua pemesanan milik user (untuk fitur Riwayat).
  /// Diurutkan dari yang terbaru.
  Future<List<PemesananModel>> getPemesananByUser(String userId) async {
    final response = await supabaseClient
        .from(SupabaseTables.pemesanan)
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return (response as List)
        .map((row) => PemesananModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Mengambil satu pemesanan berdasarkan id-nya.
  Future<PemesananModel?> getPemesananById(int id) async {
    final response = await supabaseClient
        .from(SupabaseTables.pemesanan)
        .select()
        .eq('id', id)
        .maybeSingle();

    if (response == null) return null;
    return PemesananModel.fromMap(response as Map<String, dynamic>);
  }

  /// Mencari pemesanan berdasarkan kode verifikasi.
  Future<PemesananModel?> getPemesananByKode(String kodeVerifikasi) async {
    final response = await supabaseClient
        .from(SupabaseTables.pemesanan)
        .select()
        .eq('kode_verifikasi', kodeVerifikasi)
        .maybeSingle();

    if (response == null) return null;
    return PemesananModel.fromMap(response as Map<String, dynamic>);
  }

  /// Mengambil pemesanan berdasarkan status.
  Future<List<PemesananModel>> getPemesananByStatus(StatusPemesanan status) async {
    final response = await supabaseClient
        .from(SupabaseTables.pemesanan)
        .select()
        .eq('status', status.toStringValue())
        .order('created_at', ascending: false);

    return (response as List)
        .map((row) => PemesananModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Mengambil pemesanan milik user dengan status tertentu.
  Future<List<PemesananModel>> getPemesananByUserAndStatus({
    required String userId,
    required StatusPemesanan status,
  }) async {
    final response = await supabaseClient
        .from(SupabaseTables.pemesanan)
        .select()
        .eq('user_id', userId)
        .eq('status', status.toStringValue())
        .order('created_at', ascending: false);

    return (response as List)
        .map((row) => PemesananModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  // ----------------------------------------------------------
  // UPDATE – Mengubah status pemesanan
  // ----------------------------------------------------------

  /// Mengonfirmasi pemesanan (Menunggu → Dikonfirmasi).
  Future<void> konfirmasiPemesanan(int pemesananId) async {
    final now = DateTime.now().toIso8601String();

    await supabaseClient
        .from(SupabaseTables.pemesanan)
        .update({
          'status': StatusPemesanan.dikonfirmasi.toStringValue(),
          'updated_at': now,
        })
        .eq('id', pemesananId);
  }

  /// Membatalkan pemesanan dan mengembalikan slot ke 'Tersedia'.
  Future<void> batalkanPemesanan(int pemesananId) async {
    // Ambil data pemesanan untuk mendapat jadwalId
    final pemesanan = await getPemesananById(pemesananId);
    if (pemesanan == null) {
      throw Exception('Pemesanan tidak ditemukan: id $pemesananId');
    }

    if (pemesanan.status == StatusPemesanan.dibatalkan) {
      throw Exception('Pemesanan ini sudah dibatalkan sebelumnya.');
    }

    final now = DateTime.now().toIso8601String();

    // LANGKAH 1: Update status pemesanan → Dibatalkan
    await supabaseClient
        .from(SupabaseTables.pemesanan)
        .update({
          'status': StatusPemesanan.dibatalkan.toStringValue(),
          'updated_at': now,
        })
        .eq('id', pemesananId);

    // LANGKAH 2: Kembalikan slot jadwal → Tersedia
    await _repoJadwal.updateStatusJadwal(
      pemesanan.jadwalId,
      StatusJadwal.tersedia,
    );
  }

  /// Membatalkan semua pesanan kedaluwarsa secara otomatis.
  /// Dipanggil saat app startup atau secara berkala.
  Future<void> batalkanPesananKedaluwarsaOtomatis() async {
    try {
      final now = DateTime.now().toIso8601String();

      // Ambil semua pesanan 'Menunggu' yang sudah melewati expired_at
      final response = await supabaseClient
          .from(SupabaseTables.pemesanan)
          .select()
          .eq('status', StatusPemesanan.menunggu.toStringValue())
          .lt('expired_at', now);

      for (final row in response as List) {
        final pemesanan = PemesananModel.fromMap(row as Map<String, dynamic>);
        if (pemesanan.id != null) {
          await batalkanPemesanan(pemesanan.id!);
        }
      }
    } catch (e) {
      print('[RepositoryPemesanan] Gagal membatalkan pesanan kedaluwarsa: $e');
    }
  }

  // ----------------------------------------------------------
  // UTILITY – Method pembantu
  // ----------------------------------------------------------

  /// Generate kode verifikasi unik untuk pemesanan baru.
  /// Format: 1 huruf (inisial olahraga) + 4 angka. Contoh: 'F1092'.
  Future<String> generateKodeVerifikasi(String jenisOlahraga) async {
    final prefix = jenisOlahraga[0].toUpperCase();

    while (true) {
      final angka = 1000 + (DateTime.now().millisecondsSinceEpoch % 9000);
      final kode  = '$prefix$angka';

      final existing = await supabaseClient
          .from(SupabaseTables.pemesanan)
          .select('id')
          .eq('kode_verifikasi', kode)
          .maybeSingle();

      if (existing == null) return kode;

      // Kode sudah ada, tunggu sebentar dan coba lagi
      await Future.delayed(const Duration(milliseconds: 1));
    }
  }

  /// Menghitung total pemesanan milik satu user.
  Future<int> countPemesananByUser(String userId) async {
    final response = await supabaseClient
        .from(SupabaseTables.pemesanan)
        .select('id')
        .eq('user_id', userId);

    return (response as List).length;
  }

  /// Mengecek apakah user pernah memesan jadwal tertentu.
  Future<bool> sudahPernahPesan({
    required String userId,
    required int jadwalId,
  }) async {
    final response = await supabaseClient
        .from(SupabaseTables.pemesanan)
        .select('id')
        .eq('user_id', userId)
        .eq('jadwal_id', jadwalId)
        .neq('status', StatusPemesanan.dibatalkan.toStringValue());

    return (response as List).isNotEmpty;
  }
}
