// ============================================================
//  FILE    : lib/database/repository_pembayaran.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Repository untuk tabel 'pembayaran' di Supabase.
//    Menggantikan DaoPembayaran yang sebelumnya menggunakan sqflite.
//    Mengelola data transaksi keuangan dan verifikasi pembayaran.
// ============================================================

import '../models/pembayaran_model.dart';
import '../models/pemesanan_model.dart';
import 'supabase_client.dart';
import 'repository_pemesanan.dart';

class RepositoryPembayaran {

  // Singleton
  RepositoryPembayaran._internal();
  static final RepositoryPembayaran instance = RepositoryPembayaran._internal();

  final RepositoryPemesanan _repoPemesanan = RepositoryPemesanan.instance;

  // ----------------------------------------------------------
  // CREATE – Membuat record pembayaran baru
  // ----------------------------------------------------------

  /// Menyimpan data pembayaran baru setelah pemesanan berhasil dibuat.
  /// Mengembalikan id pembayaran yang baru dibuat.
  Future<int> insertPembayaran(PembayaranModel pembayaran) async {
    final response = await supabaseClient
        .from(SupabaseTables.pembayaran)
        .insert(pembayaran.toMap())
        .select('id')
        .single();

    return (response as Map<String, dynamic>)['id'] as int;
  }

  // ----------------------------------------------------------
  // READ – Mengambil data pembayaran
  // ----------------------------------------------------------

  /// Mengambil pembayaran berdasarkan id pembayaran.
  Future<PembayaranModel?> getPembayaranById(int id) async {
    final response = await supabaseClient
        .from(SupabaseTables.pembayaran)
        .select()
        .eq('id', id)
        .maybeSingle();

    if (response == null) return null;
    return PembayaranModel.fromMap(response as Map<String, dynamic>);
  }

  /// Mengambil pembayaran berdasarkan id pemesanan.
  /// Query paling sering dipakai karena kita biasanya tahu pemesananId.
  Future<PembayaranModel?> getPembayaranByPemesanan(int pemesananId) async {
    final response = await supabaseClient
        .from(SupabaseTables.pembayaran)
        .select()
        .eq('pemesanan_id', pemesananId)
        .maybeSingle();

    if (response == null) return null;
    return PembayaranModel.fromMap(response as Map<String, dynamic>);
  }

  /// Mengambil pembayaran berdasarkan ID transaksi.
  Future<PembayaranModel?> getPembayaranByIdTransaksi(String idTransaksi) async {
    final response = await supabaseClient
        .from(SupabaseTables.pembayaran)
        .select()
        .eq('id_transaksi', idTransaksi.toUpperCase())
        .maybeSingle();

    if (response == null) return null;
    return PembayaranModel.fromMap(response as Map<String, dynamic>);
  }

  /// Mengambil semua pembayaran yang menunggu verifikasi admin.
  Future<List<PembayaranModel>> getPembayaranMenunggu() async {
    final response = await supabaseClient
        .from(SupabaseTables.pembayaran)
        .select()
        .eq('status_verifikasi', StatusVerifikasi.menunggu.toStringValue())
        .order('tanggal_bayar', ascending: true);

    return (response as List)
        .map((row) => PembayaranModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Mengambil riwayat pembayaran seorang pengguna.
  /// Menggunakan join dengan tabel pemesanan untuk filter by user_id.
  Future<List<PembayaranModel>> getPembayaranByUser(String userId) async {
    // Di Supabase, foreign table join menggunakan sintaks embedded select
    final response = await supabaseClient
        .from(SupabaseTables.pembayaran)
        .select('*, pemesanan!inner(user_id)')
        .eq('pemesanan.user_id', userId)
        .order('tanggal_bayar', ascending: false);

    return (response as List).map((row) {
      // Buat salinan map tanpa field join (pemesanan) agar fromMap tidak error
      final Map<String, dynamic> cleanRow = Map.from(row as Map<String, dynamic>)
        ..remove('pemesanan');
      return PembayaranModel.fromMap(cleanRow);
    }).toList();
  }

  // ----------------------------------------------------------
  // UPDATE – Memperbarui data pembayaran
  // ----------------------------------------------------------

  /// Menyimpan atau memperbarui path file bukti pembayaran.
  Future<void> updateBuktiBayar({
    required int pembayaranId,
    required String pathBukti,
  }) async {
    await supabaseClient
        .from(SupabaseTables.pembayaran)
        .update({'path_bukti_bayar': pathBukti})
        .eq('id', pembayaranId);
  }

  /// Admin memverifikasi pembayaran DAN mengubah status pemesanan.
  ///
  /// Mengembalikan [true] jika berhasil.
  Future<bool> verifikasiPembayaran({
    required int pembayaranId,
    required int pemesananId,
    String? catatanAdmin,
  }) async {
    final now = DateTime.now().toIso8601String();

    // LANGKAH 1: Update status verifikasi pembayaran
    await supabaseClient
        .from(SupabaseTables.pembayaran)
        .update({
          'status_verifikasi': StatusVerifikasi.terverifikasi.toStringValue(),
          'tanggal_verifikasi': now,
          'catatan_admin': catatanAdmin,
        })
        .eq('id', pembayaranId);

    // LANGKAH 2: Update status pemesanan → Dikonfirmasi
    await _repoPemesanan.konfirmasiPemesanan(pemesananId);

    return true;
  }

  /// Admin menolak pembayaran.
  Future<bool> tolakPembayaran({
    required int pembayaranId,
    required String alasanPenolakan,
  }) async {
    final now = DateTime.now().toIso8601String();

    await supabaseClient
        .from(SupabaseTables.pembayaran)
        .update({
          'status_verifikasi': StatusVerifikasi.ditolak.toStringValue(),
          'tanggal_verifikasi': now,
          'catatan_admin': alasanPenolakan,
        })
        .eq('id', pembayaranId);

    return true;
  }

  // ----------------------------------------------------------
  // UTILITY – Method pembantu
  // ----------------------------------------------------------

  /// Mengecek apakah pemesanan sudah memiliki record pembayaran.
  Future<bool> sudahAdaPembayaran(int pemesananId) async {
    final pembayaran = await getPembayaranByPemesanan(pemesananId);
    return pembayaran != null;
  }

  /// Menghasilkan ID transaksi unik.
  /// Format: huruf pertama jenis olahraga + 4 angka. Contoh: 'T4420'.
  Future<String> generateIdTransaksi(String jenisOlahraga) async {
    final prefix = jenisOlahraga.substring(0, 1).toUpperCase();

    String idTransaksi;
    bool sudahAda;

    do {
      final angka = 1000 + (DateTime.now().microsecond % 9000);
      idTransaksi = '$prefix$angka';

      final existing = await supabaseClient
          .from(SupabaseTables.pembayaran)
          .select('id')
          .eq('id_transaksi', idTransaksi)
          .maybeSingle();

      sudahAda = existing != null;
    } while (sudahAda);

    return idTransaksi;
  }

  /// Menghitung total pendapatan dari pembayaran terverifikasi
  /// dalam rentang tanggal tertentu.
  Future<double> totalPendapatan({
    required String dari,   // format: 'YYYY-MM-DD'
    required String sampai, // format: 'YYYY-MM-DD'
  }) async {
    final response = await supabaseClient
        .from(SupabaseTables.pembayaran)
        .select('jumlah_bayar')
        .eq('status_verifikasi', StatusVerifikasi.terverifikasi.toStringValue())
        .gte('tanggal_bayar', dari)
        .lte('tanggal_bayar', sampai);

    double total = 0.0;
    for (final row in response as List) {
      total += (row['jumlah_bayar'] as num).toDouble();
    }
    return total;
  }
}
