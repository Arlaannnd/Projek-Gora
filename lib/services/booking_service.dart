// ============================================================
//  FILE    : lib/services/booking_service.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Mengelola alur pemesanan dan pembayaran menggunakan Supabase.
//    Setelah migrasi dari sqflite, semua operasi dilakukan via
//    RepositoryPemesanan dan RepositoryPembayaran.
//
//    PERUBAHAN UTAMA:
//    - getUserIdAktif() mengembalikan String (UUID), bukan int
//    - Tidak lagi import DatabaseHelper
//    - Tidak lagi import DaoPemesanan / DaoPembayaran
// ============================================================

import '../models/pemesanan_model.dart';
import '../models/pembayaran_model.dart';
import '../database/repository_pemesanan.dart';
import '../database/repository_pembayaran.dart';
import '../database/supabase_client.dart';
import 'auth_service.dart';

class BookingService {
  BookingService._internal();
  static final BookingService instance = BookingService._internal();

  final RepositoryPemesanan _repoPemesanan   = RepositoryPemesanan.instance;
  final RepositoryPembayaran _repoPembayaran = RepositoryPembayaran.instance;

  // ============================================================
  // BUAT PESANAN
  // ============================================================
  Future<int> buatPesanan({
    required int jadwalId,
    required String namaPemesan,
    required String emailPemesan,
    required String nomorTeleponPemesan,
    required String jenisOlahraga,
    required double totalBiaya,
    required String kodeVerifikasi,
    String? catatan,
  }) async {
    try {
      // Ambil userId (UUID String) dari Supabase Auth
      final String? userId = await AuthService.instance.getUserIdAktif();
      if (userId == null) {
        throw Exception('Sesi tidak ditemukan. Silakan login ulang.');
      }

      final sekarang    = DateTime.now();
      final waktuDibuat = sekarang.toIso8601String();
      final waktuExpired = sekarang.add(const Duration(hours: 2)).toIso8601String();

      // userId sekarang bertipe String (UUID dari Supabase Auth)
      final pemesanan = PemesananModel(
        userId: userId,
        jadwalId: jadwalId,
        kodeVerifikasi: kodeVerifikasi,
        namaPemesan: namaPemesan,
        emailPemesan: emailPemesan,
        nomorTeleponPemesan: nomorTeleponPemesan,
        jenisOlahraga: jenisOlahraga,
        totalBiaya: totalBiaya,
        catatan: catatan,
        status: StatusPemesanan.menunggu,
        createdAt: waktuDibuat,
        expiredAt: waktuExpired,
      );

      return await _repoPemesanan.insertPemesanan(pemesanan);
    } catch (e) {
      rethrow;
    }
  }

  // ============================================================
  // PEMBATALAN OTOMATIS PESANAN KEDALUWARSA
  // ============================================================
  Future<void> batalkanPesananKedaluwarsaOtomatis() async {
    await _repoPemesanan.batalkanPesananKedaluwarsaOtomatis();
  }

  // ============================================================
  // RIWAYAT PESANAN
  // ============================================================
  Future<List<PemesananModel>> getRiwayatPesanan() async {
    try {
      final String? userId = await AuthService.instance.getUserIdAktif();
      if (userId == null) {
        throw Exception('Sesi tidak ditemukan. Silakan login ulang.');
      }

      return await _repoPemesanan.getPemesananByUser(userId);
    } catch (e) {
      rethrow;
    }
  }

  Future<PemesananModel?> getDetailPesanan(int pemesananId) async {
    try {
      return await _repoPemesanan.getPemesananById(pemesananId);
    } catch (e) {
      throw Exception('Gagal mengambil detail pesanan: $e');
    }
  }

  // ============================================================
  // BATALKAN PESANAN
  // ============================================================
  Future<void> batalkanPesanan(int pemesananId) async {
    try {
      await _repoPemesanan.batalkanPemesanan(pemesananId);
    } catch (e) {
      rethrow;
    }
  }

  // ============================================================
  // SIMPAN PEMBAYARAN
  // ============================================================
  Future<int> simpanPembayaran({
    required int pemesananId,
    required String idTransaksi,
    required String metodePembayaran,
    required double jumlahBayar,
    String? namaProvider,
    String? pathBuktiBayar,
  }) async {
    try {
      final metodeEnum = metodePembayaranFromString(metodePembayaran);

      final pembayaran = PembayaranModel(
        pemesananId: pemesananId,
        idTransaksi: idTransaksi,
        metodePembayaran: metodeEnum,
        namaProvider: namaProvider,
        jumlahBayar: jumlahBayar,
        pathBuktiBayar: pathBuktiBayar,
        tanggalBayar: DateTime.now().toIso8601String(),
        statusVerifikasi: StatusVerifikasi.menunggu,
      );

      return await _repoPembayaran.insertPembayaran(pembayaran);
    } catch (e) {
      rethrow;
    }
  }

  Future<PembayaranModel?> getPembayaranByPesanan(int pemesananId) async {
    try {
      return await _repoPembayaran.getPembayaranByPemesanan(pemesananId);
    } catch (e) {
      throw Exception('Gagal mengambil data pembayaran: $e');
    }
  }

  Future<int> simpanAtauUpdateNiatPembayaran({
    required int pemesananId,
    required String idTransaksi,
    required String metodePembayaran,
    required double jumlahBayar,
    required String namaProvider,
  }) async {
    try {
      final existing = await getPembayaranByPesanan(pemesananId);
      if (existing != null) {
        // Update metode dan provider jika record sudah ada
        await supabaseClient
            .from(SupabaseTables.pembayaran)
            .update({
              'metode_pembayaran': metodePembayaranFromString(metodePembayaran).toStringValue(),
              'nama_provider': namaProvider,
            })
            .eq('id', existing.id!);
        return existing.id!;
      } else {
        return await simpanPembayaran(
          pemesananId: pemesananId,
          idTransaksi: idTransaksi,
          metodePembayaran: metodePembayaran,
          jumlahBayar: jumlahBayar,
          namaProvider: namaProvider,
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  // ============================================================
  // SIMULASI PEMBAYARAN OTOMATIS (QRIS / VIRTUAL ACCOUNT)
  // ============================================================
  Future<int> prosesPembayaranOtomatis({
    required int pemesananId,
    required String idTransaksi,
    required String metodePembayaran,
    required double jumlahBayar,
    required String namaProvider,
  }) async {
    try {
      final metodeEnum = metodePembayaranFromString(metodePembayaran);

      PembayaranModel? existing = await _repoPembayaran.getPembayaranByPemesanan(pemesananId);
      int pembayaranId;

      if (existing != null) {
        pembayaranId = existing.id!;
      } else {
        // 1. Catat pembayaran dengan status awal 'Menunggu'
        final pembayaranBaru = PembayaranModel(
          pemesananId: pemesananId,
          idTransaksi: idTransaksi,
          metodePembayaran: metodeEnum,
          namaProvider: namaProvider,
          jumlahBayar: jumlahBayar,
          pathBuktiBayar: null,
          tanggalBayar: DateTime.now().toIso8601String(),
          statusVerifikasi: StatusVerifikasi.menunggu,
        );
        pembayaranId = await _repoPembayaran.insertPembayaran(pembayaranBaru);
      }

      // 2. Simulasi jeda waktu (seolah-olah menunggu konfirmasi payment gateway)
      await Future.delayed(const Duration(seconds: 3));

      // 3. Verifikasi otomatis oleh sistem
      final berhasil = await _repoPembayaran.verifikasiPembayaran(
        pembayaranId: pembayaranId,
        pemesananId: pemesananId,
        catatanAdmin: 'Diverifikasi otomatis oleh Sistem Payment Gateway',
      );

      if (!berhasil) {
        throw Exception('Terjadi kesalahan saat verifikasi otomatis sistem.');
      }

      return pembayaranId;
    } catch (e) {
      rethrow;
    }
  }
}