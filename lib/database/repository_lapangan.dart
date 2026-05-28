// ============================================================
//  FILE    : lib/database/repository_lapangan.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Repository untuk tabel 'lapangan' di Supabase.
//    Menggantikan DaoLapangan yang sebelumnya menggunakan sqflite.
//    Semua operasi CRUD ke tabel lapangan dilakukan di sini.
// ============================================================

import '../models/lapangan_model.dart';
import 'supabase_client.dart';

class RepositoryLapangan {

  // Singleton pattern
  RepositoryLapangan._internal();
  static final RepositoryLapangan instance = RepositoryLapangan._internal();

  // ----------------------------------------------------------
  // READ – Mengambil data lapangan
  // ----------------------------------------------------------

  /// Mengambil semua lapangan yang AKTIF, diurutkan A–Z.
  /// Ini yang ditampilkan ke pengguna di halaman utama.
  Future<List<LapanganModel>> getActiveLapangan() async {
    final response = await supabaseClient
        .from(SupabaseTables.lapangan)
        .select()
        .eq('is_aktif', true)
        .order('nama_lapangan', ascending: true);

    return (response as List)
        .map((row) => LapanganModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Mengambil SEMUA lapangan (aktif maupun tidak).
  /// Untuk keperluan admin.
  Future<List<LapanganModel>> getAllLapangan() async {
    final response = await supabaseClient
        .from(SupabaseTables.lapangan)
        .select()
        .order('nama_lapangan', ascending: true);

    return (response as List)
        .map((row) => LapanganModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Mencari satu lapangan berdasarkan id-nya.
  Future<LapanganModel?> getLapanganById(int id) async {
    final response = await supabaseClient
        .from(SupabaseTables.lapangan)
        .select()
        .eq('id', id)
        .maybeSingle();

    if (response == null) return null;
    return LapanganModel.fromMap(response as Map<String, dynamic>);
  }

  /// Mengambil semua lapangan aktif berdasarkan jenis olahraga.
  Future<List<LapanganModel>> getLapanganByJenis(JenisOlahraga jenisOlahraga) async {
    final response = await supabaseClient
        .from(SupabaseTables.lapangan)
        .select()
        .eq('jenis_olahraga', jenisOlahraga.toStringValue())
        .eq('is_aktif', true);

    return (response as List)
        .map((row) => LapanganModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Mencari lapangan berdasarkan kata kunci nama (case-insensitive).
  Future<List<LapanganModel>> searchLapangan(String keyword) async {
    final response = await supabaseClient
        .from(SupabaseTables.lapangan)
        .select()
        .ilike('nama_lapangan', '%$keyword%');

    return (response as List)
        .map((row) => LapanganModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Mengambil daftar jenis olahraga unik yang tersedia.
  Future<List<String>> getAvailableJenisOlahraga() async {
    final response = await supabaseClient
        .from(SupabaseTables.lapangan)
        .select('jenis_olahraga')
        .eq('is_aktif', true)
        .order('jenis_olahraga', ascending: true);

    // Deduplikasi manual karena Supabase tidak punya DISTINCT di client
    final Set<String> seen = {};
    final List<String> result = [];
    for (final row in response as List) {
      final jenis = row['jenis_olahraga'] as String;
      if (seen.add(jenis)) {
        result.add(jenis);
      }
    }
    return result;
  }

  /// Mengecek apakah lapangan masih aktif.
  Future<bool> isLapanganAktif(int lapanganId) async {
    final lapangan = await getLapanganById(lapanganId);
    return lapangan?.isAktif ?? false;
  }

  // ----------------------------------------------------------
  // CREATE – Menambah lapangan baru
  // ----------------------------------------------------------

  /// Menambahkan data lapangan baru ke Supabase.
  /// Mengembalikan id lapangan yang baru dibuat.
  Future<int> insertLapangan(LapanganModel lapangan) async {
    final response = await supabaseClient
        .from(SupabaseTables.lapangan)
        .insert(lapangan.toMap())
        .select('id')
        .single();

    return (response as Map<String, dynamic>)['id'] as int;
  }

  // ----------------------------------------------------------
  // UPDATE – Memperbarui data lapangan
  // ----------------------------------------------------------

  /// Memperbarui seluruh data lapangan.
  Future<void> updateLapangan(LapanganModel lapangan) async {
    await supabaseClient
        .from(SupabaseTables.lapangan)
        .update(lapangan.toMap())
        .eq('id', lapangan.id!);
  }

  /// Mengubah status aktif/nonaktif lapangan.
  Future<void> setStatusAktif(int lapanganId, bool isAktif) async {
    await supabaseClient
        .from(SupabaseTables.lapangan)
        .update({'is_aktif': isAktif})
        .eq('id', lapanganId);
  }

  /// Memperbarui harga sewa dan biaya layanan.
  Future<void> updateHarga({
    required int lapanganId,
    required double hargaPerHariBaru,
    required double biayaLayananBaru,
  }) async {
    await supabaseClient
        .from(SupabaseTables.lapangan)
        .update({
          'harga_per_hari': hargaPerHariBaru,
          'biaya_layanan': biayaLayananBaru,
        })
        .eq('id', lapanganId);
  }

  // ----------------------------------------------------------
  // DELETE – Menghapus lapangan
  // ----------------------------------------------------------

  /// Menghapus lapangan berdasarkan id.
  /// ⚠️ Lebih aman gunakan setStatusAktif(id, false) untuk
  /// menonaktifkan tanpa menghapus data jadwal terkait.
  Future<void> deleteLapangan(int id) async {
    await supabaseClient
        .from(SupabaseTables.lapangan)
        .delete()
        .eq('id', id);
  }
}
