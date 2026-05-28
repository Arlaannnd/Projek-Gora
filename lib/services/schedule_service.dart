// ============================================================
//  FILE    : lib/services/schedule_service.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Mengelola pengambilan data ketersediaan jadwal lapangan
//    untuk di-render di UI Kalender pada Halaman Jadwal.
//    Setelah migrasi, semua query dilakukan via Repository
//    yang menggunakan Supabase (bukan sqflite langsung).
// ============================================================

import '../database/repository_jadwal.dart';
import '../database/repository_lapangan.dart';
import '../models/jadwal_model.dart';
import '../models/lapangan_model.dart';

class ScheduleService {

  // ----------------------------------------------------------
  // SINGLETON
  // ----------------------------------------------------------
  ScheduleService._internal();
  static final ScheduleService instance = ScheduleService._internal();

  final RepositoryJadwal _repoJadwal     = RepositoryJadwal.instance;
  final RepositoryLapangan _repoLapangan = RepositoryLapangan.instance;

  // ============================================================
  // KETERSEDIAAN KALENDER BULANAN
  // ============================================================

  /// Mengambil status ketersediaan setiap hari dalam satu bulan.
  ///
  /// Mengembalikan Map<'YYYY-MM-DD', 'Tersedia'|'Terpesan'|'Tutup'>
  Future<Map<String, String>> getKetersediaanBulanan({
    required int lapanganId,
    required int tahun,
    required int bulan,
  }) async {
    try {
      final bulanStr = bulan.toString().padLeft(2, '0');
      final tahunBulan = '$tahun-$bulanStr';

      return await _repoJadwal.getRingkasanBulanan(
        lapanganId: lapanganId,
        tahunBulan: tahunBulan,
      );
    } catch (e) {
      throw Exception('Gagal memuat jadwal bulanan: $e');
    }
  }

  // ============================================================
  // JADWAL PER TANGGAL
  // ============================================================

  /// Mengambil semua slot jadwal pada tanggal tertentu.
  Future<List<JadwalModel>> getSlotByTanggal({
    required int lapanganId,
    required String tanggal, // format: 'YYYY-MM-DD'
  }) async {
    try {
      return await _repoJadwal.getJadwalByLapanganAndTanggal(
        lapanganId: lapanganId,
        tanggal: tanggal,
      );
    } catch (e) {
      throw Exception('Gagal memuat slot jadwal tanggal $tanggal: $e');
    }
  }

  /// Mengambil detail satu slot jadwal berdasarkan [jadwalId].
  Future<JadwalModel?> getJadwalById(int jadwalId) async {
    try {
      return await _repoJadwal.getJadwalById(jadwalId);
    } catch (e) {
      throw Exception('Gagal memuat detail jadwal: $e');
    }
  }

  /// Mengambil semua slot berstatus 'Tersedia' mulai hari ini.
  Future<List<JadwalModel>> getSlotTersedia(int lapanganId) async {
    try {
      return await _repoJadwal.getAllSlotTersedia(lapanganId);
    } catch (e) {
      throw Exception('Gagal memuat daftar slot tersedia: $e');
    }
  }

  // ============================================================
  // DATA LAPANGAN
  // ============================================================

  /// Mengambil semua lapangan aktif.
  Future<List<LapanganModel>> getAllLapangan() async {
    try {
      return await _repoLapangan.getActiveLapangan();
    } catch (e) {
      throw Exception('Gagal memuat daftar lapangan: $e');
    }
  }

  /// Mengambil detail satu lapangan berdasarkan [lapanganId].
  Future<LapanganModel?> getLapanganById(int lapanganId) async {
    try {
      return await _repoLapangan.getLapanganById(lapanganId);
    } catch (e) {
      throw Exception('Gagal memuat detail lapangan: $e');
    }
  }

  // ============================================================
  // UTILITAS KALENDER
  // ============================================================

  /// Menghitung ringkasan hari Tersedia / Penuh / Tutup dalam satu bulan.
  Future<Map<String, int>> getRingkasanBulanan({
    required int lapanganId,
    required int tahun,
    required int bulan,
  }) async {
    try {
      final ketersediaan = await getKetersediaanBulanan(
        lapanganId: lapanganId,
        tahun: tahun,
        bulan: bulan,
      );

      int tersedia = 0, penuh = 0, tutup = 0;
      for (final status in ketersediaan.values) {
        switch (status) {
          case 'Tersedia': tersedia++; break;
          case 'Terpesan':
          case 'Penuh':    penuh++;    break;
          default:         tutup++;
        }
      }

      return {'tersedia': tersedia, 'penuh': penuh, 'tutup': tutup};
    } catch (e) {
      throw Exception('Gagal menghitung ringkasan jadwal: $e');
    }
  }
}