// lib/ui/detail_pemesanan_page.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Impor model dan service yang diperlukan
import '../models/pemesanan_model.dart';
import '../models/jadwal_model.dart';
import '../models/lapangan_model.dart';
import '../models/pembayaran_model.dart';
import '../services/booking_service.dart';
import '../services/schedule_service.dart';
import '../services/user_service.dart';
import '../models/user_model.dart';
import 'home_page.dart';
import 'riwayat_pesanan_page.dart';

class DetailPemesananPage extends StatefulWidget {
  final int pesananId;

  const DetailPemesananPage({
    super.key,
    required this.pesananId,
  });

  @override
  State<DetailPemesananPage> createState() => _DetailPemesananPageState();
}

class _DetailPemesananPageState extends State<DetailPemesananPage> {
  bool _isLoading = true;
  
  PemesananModel? _pesanan;
  JadwalModel? _jadwal;
  LapanganModel? _lapangan;
  PembayaranModel? _pembayaran;
  UserModel? _user;

  @override
  void initState() {
    super.initState();
    _loadSeluruhDetailPemesanan();
  }

  // ============================================================
  // LOGIKA QUERY DATA RELASIONAL DARI SQLITE
  // ============================================================
  Future<void> _loadSeluruhDetailPemesanan() async {
    try {
      // 1. Ambil data inti pemesanan
      final pemesanan = await BookingService.instance.getDetailPesanan(widget.pesananId);
      if (pemesanan == null) throw Exception('Data pemesanan tidak ditemukan.');

      // 2. Ambil data jadwal untuk tahu tanggal dan id lapangan
      final jadwal = await ScheduleService.instance.getJadwalById(pemesanan.jadwalId);
      
      // 3. Ambil data spesifik lapangan (Nama GOR, Lokasi, Harga)
      LapanganModel? lapangan;
      if (jadwal != null) {
        lapangan = await ScheduleService.instance.getLapanganById(jadwal.lapanganId);
      }

      // 4. Ambil data transaksi pembayaran (jika sudah bayar)
      final pembayaran = await BookingService.instance.getPembayaranByPesanan(widget.pesananId);

      // 5. Ambil data user (akun)
      final user = await UserService.instance.getProfil();

      if (mounted) {
        setState(() {
          _pesanan = pemesanan;
          _jadwal = jadwal;
          _lapangan = lapangan;
          _pembayaran = pembayaran;
          _user = user;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat detail: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // ============================================================
  // UTILITY FORMATTER
  // ============================================================
  String _formatCurrency(double amount) {
    final str = amount.toInt().toString();
    var result = '';
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && i % 3 == 0) result = '.$result';
      result = str[str.length - 1 - i] + result;
    }
    return 'Rp $result';
  }

  String _formatTanggal(String? tanggalStr) {
    if (tanggalStr == null) return 'Sabtu, 24 Agustus 2024';
    try {
      final date = DateTime.parse(tanggalStr);
      const namaHari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
      const bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
      return '${namaHari[date.weekday - 1]}, ${date.day} ${bulan[date.month - 1]} ${date.year}';
    } catch (e) {
      return tanggalStr;
    }
  }

  String _formatWaktuPembayaran(String? waktuStr) {
    if (waktuStr == null) return '-';
    try {
      final date = DateTime.parse(waktuStr);
      const bulan = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
      final hour = date.hour.toString().padLeft(2, '0');
      final minute = date.minute.toString().padLeft(2, '0');
      return '${date.day} ${bulan[date.month - 1]} ${date.year}, $hour:$minute WIB';
    } catch (e) {
      return waktuStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFFF7F8FA),
        body: Center(child: CircularProgressIndicator(color: Color(0xFFFF6600))),
      );
    }

    if (_pesanan == null) {
      return Scaffold(
        appBar: AppBar(backgroundColor: Colors.white, elevation: 0),
        body: const Center(child: Text('Data pesanan kosong.')),
      );
    }

    // Ekstraksi nilai aman dari database
    final isLunas = _pesanan!.status == StatusPemesanan.dikonfirmasi;
    final statusString = isLunas ? 'LUNAS' : 'BELUM BAYAR';
    
    final total = _pesanan!.totalBiaya;
    final double biayaLayanan = 20000;
    
    // Cek apakah jadwal adalah akhir pekan
    bool isWeekend = false;
    if (_jadwal != null) {
      try {
        final date = DateTime.parse(_jadwal!.tanggal);
        isWeekend = (date.weekday == DateTime.saturday || date.weekday == DateTime.sunday);
      } catch (e) {}
    }

    double subtotal = total - biayaLayanan;
    if (_lapangan != null) {
      subtotal = isWeekend ? _lapangan!.hargaWeekend : _lapangan!.hargaPerHari;
    }
    if (subtotal < 0) subtotal = total;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F8FA),
        elevation: 0,
        shape: const Border(bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF14141E)),
          onPressed: () {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (context) => const RiwayatPesananPage()),
              (route) => route.isFirst,
            );
          },
        ),
        centerTitle: false,
        title: Text(
          'Detail Pemesanan',
          style: GoogleFonts.montserrat(
            color: const Color(0xFF14141E),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // =======================================================
            // HEADER SUCCESS
            // =======================================================
            if (isLunas) ...[
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6600),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF6600).withOpacity(0.2),
                      spreadRadius: 2,
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, color: Color(0xFFFF6600), size: 20, weight: 800),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Pembayaran Berhasil',
                style: GoogleFonts.montserrat(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF14141E),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Lapangan Anda siap digunakan',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 24),
            ],

            // =======================================================
            // CARD 1: ID PEMESANAN & STATUS
            // =======================================================
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD3B6), width: 1), // Light orange border
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ID PEMESANAN',
                        style: TextStyle(fontSize: 10, color: Colors.grey.shade600, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _pesanan!.kodeVerifikasi,
                        style: GoogleFonts.montserrat(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFFB54504)),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'STATUS',
                        style: TextStyle(fontSize: 10, color: Colors.grey.shade600, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: isLunas ? const Color(0xFFD1FAE5) : const Color(0xFFFFEDD5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          statusString,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isLunas ? const Color(0xFF059669) : const Color(0xFFD97706),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // =======================================================
            // CARD 2: GOR IMAGE
            // =======================================================
            Container(
              height: 140,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                image: const DecorationImage(
                  image: AssetImage('assets/image2.png'),
                  fit: BoxFit.cover,
                ),
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.8),
                    ],
                  ),
                ),
                padding: const EdgeInsets.all(16),
                alignment: Alignment.bottomLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _lapangan?.namaLapangan.split(' - ').first.toUpperCase() ?? 'GOR GONDRONG',
                      style: GoogleFonts.montserrat(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _lapangan?.lokasi ?? 'Green Lake City, Cipondoh, Kota Tangerang',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // =======================================================
            // JADWAL & AKTIVITAS
            // =======================================================
            _buildSectionTitle('JADWAL & AKTIVITAS'),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD3B6), width: 1),
              ),
              child: Column(
                children: [
                  _buildIconDetailRow(
                    icon: Icons.calendar_today_outlined,
                    title: 'Tanggal & Waktu',
                    value: _formatTanggal(_jadwal?.tanggal),
                  ),
                  const SizedBox(height: 16),
                  _buildIconDetailRow(
                    icon: Icons.sports_tennis,
                    title: 'Jenis Kegiatan',
                    value: _pesanan!.jenisOlahraga,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // =======================================================
            // INFORMASI PRIBADI
            // =======================================================
            _buildSectionTitle('INFORMASI PRIBADI'),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD3B6), width: 1),
              ),
              child: Column(
                children: [
                  _buildTextRow('Nama Pemesan', _user?.namaLengkap ?? _pesanan!.namaPemesan),
                  const SizedBox(height: 16),
                  _buildTextRow('Email', _user?.email ?? _pesanan!.emailPemesan),
                  const SizedBox(height: 16),
                  _buildTextRow('No Telepon', _user?.nomorTelepon ?? _pesanan!.nomorTeleponPemesan),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // =======================================================
            // INFORMASI PEMBAYARAN
            // =======================================================
            _buildSectionTitle('INFORMASI PEMBAYARAN'),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD3B6), width: 1),
              ),
              child: Column(
                children: [
                  _buildIconDetailRow(
                    icon: Icons.qr_code_scanner,
                    title: 'Metode Pembayaran',
                    value: _pembayaran != null ? (_pembayaran!.namaProvider ?? _pembayaran!.metodePembayaran.name) : 'QRIS / Transfer',
                    iconColor: const Color(0xFFE53935), // Reddish icon
                  ),
                  const SizedBox(height: 16),
                  _buildIconDetailRow(
                    icon: Icons.access_time,
                    title: 'Waktu Pembayaran',
                    value: _formatWaktuPembayaran(_pembayaran?.tanggalBayar),
                    iconColor: const Color(0xFFB54504),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // =======================================================
            // RINGKASAN PESANAN
            // =======================================================
            _buildSectionTitle('RINGKASAN PESANAN'),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFD3B6), width: 1),
              ),
              child: Column(
                children: [
                  _buildTextRow('Sewa Harian', _formatCurrency(subtotal)),
                  const SizedBox(height: 12),
                  _buildTextRow('Biaya Layanan', _formatCurrency(biayaLayanan)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Divider(color: Colors.grey.shade200, height: 1),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Bayar',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF14141E)),
                      ),
                      Text(
                        _formatCurrency(total).replaceFirst('Rp ', 'Rp '), // Mockup format Rp 1.270.000
                        style: GoogleFonts.montserrat(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFFFF6600)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),

            // =======================================================
            // BUTTON KEMBALI
            // =======================================================
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (context) => const HomePage()),
                    (route) => false,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6600),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: const Text(
                  'Kembali Ke Beranda',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade600,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildIconDetailRow({required IconData icon, required String title, required String value, Color iconColor = const Color(0xFFB54504)}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: iconColor, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.montserrat(
                  fontSize: 12,
                  color: const Color(0xFF14141E),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade500,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTextRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF14141E),
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}