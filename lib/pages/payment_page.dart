// lib/ui/payment_page.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/jadwal_model.dart';
import '../models/pemesanan_model.dart';
import '../services/booking_service.dart';
import 'qris_payment_page.dart';
import 'bca_payment_page.dart';
import 'booking_page.dart';

class PaymentPage extends StatefulWidget {
  final int? pesananId;
  final double totalHarga;
  final String jenisOlahraga;
  final JadwalModel? jadwal;

  final int? validJadwalId;
  final String? namaPemesan;
  final String? emailPemesan;
  final String? nomorTeleponPemesan;
  final String? kodeVerifikasi;
  final String? catatan;

  const PaymentPage({
    super.key,
    this.pesananId,
    required this.totalHarga,
    required this.jenisOlahraga,
    this.jadwal,
    this.validJadwalId,
    this.namaPemesan,
    this.emailPemesan,
    this.nomorTeleponPemesan,
    this.kodeVerifikasi,
    this.catatan,
  });

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  String _selectedMethod = 'QRIS'; // Default pilihan metode pembayaran
  bool _isLoading = true;
  PemesananModel? _pesanan;

  @override
  void initState() {
    super.initState();
    if (widget.pesananId != null) {
      _loadPesanan();
    } else {
      _isLoading = false;
    }
  }

  Future<void> _loadPesanan() async {
    try {
      final p = await BookingService.instance.getDetailPesanan(
        widget.pesananId!,
      );
      if (mounted) {
        setState(() {
          _pesanan = p;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // HELPER FORMAT MATA UANG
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

  String _formatTanggalIndo(String? tanggal) {
    if (tanggal == null)
      return 'Sabtu, 28 November 2026'; // Fallback sesuai gambar
    try {
      final date = DateTime.parse(tanggal);
      const namaHari = [
        'Senin',
        'Selasa',
        'Rabu',
        'Kamis',
        'Jumat',
        'Sabtu',
        'Minggu',
      ];
      const namaBulan = [
        'Januari',
        'Februari',
        'Maret',
        'April',
        'Mei',
        'Juni',
        'Juli',
        'Agustus',
        'September',
        'Oktober',
        'November',
        'Desember',
      ];
      return '${namaHari[date.weekday - 1]}, ${date.day} ${namaBulan[date.month - 1]} ${date.year}';
    } catch (e) {
      return tanggal;
    }
  }

  // ============================================================
  // BUILD UI UTAMA
  // ============================================================
  @override
  Widget build(BuildContext context) {
    // Breakdown harga sesuai mockup (contoh perhitungan)
    double totalKeseluruhan = _pesanan?.totalBiaya ?? widget.totalHarga;
    double biayaLayanan = 50000;
    double biayaLapangan = totalKeseluruhan - biayaLayanan;
    if (biayaLapangan < 0) {
      biayaLapangan = totalKeseluruhan;
      biayaLayanan = 0;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F8FA),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF14141E)),
          onPressed: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => BookingPage(jadwal: widget.jadwal),
              ),
            );
          },
        ),
        title: Text(
          'Pembayaran',
          style: GoogleFonts.montserrat(
            color: const Color(0xFF14141E),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF6600)),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 10.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // =======================================================
                  // KARTU RINGKASAN PEMESANAN LAPANGAN (Sesuai Mockup)
                  // =======================================================
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Gambar Lapangan
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.asset(
                                'assets/image2.png',
                                width: 70,
                                height: 70,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    Container(
                                      width: 70,
                                      height: 70,
                                      color: Colors.grey.shade300,
                                      child: const Icon(
                                        Icons.sports_basketball,
                                        color: Colors.grey,
                                      ),
                                    ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            // Info GOR
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.jenisOlahraga,
                                    style: const TextStyle(
                                      color: Color(0xFFB54504),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'GOR GONDRONG',
                                    style: GoogleFonts.montserrat(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF14141E),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.calendar_today_outlined,
                                        size: 12,
                                        color: Colors.grey,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          _formatTanggalIndo(
                                            widget.jadwal?.tanggal,
                                          ),
                                          style: const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Divider(color: Colors.grey.shade100, thickness: 1),
                        const SizedBox(height: 16),

                        // Breakdown Biaya
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Biaya Lapangan',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            Text(
                              _formatCurrency(biayaLapangan),
                              style: GoogleFonts.montserrat(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF14141E),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Biaya Layanan',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            Text(
                              _formatCurrency(biayaLayanan),
                              style: GoogleFonts.montserrat(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF14141E),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Dashed divider
                        Row(
                          children: List.generate(
                            40,
                            (index) => Expanded(
                              child: Container(
                                color: index % 2 == 0
                                    ? Colors.transparent
                                    : Colors.grey.shade300,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Total Keseluruhan
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total Keseluruhan',
                              style: GoogleFonts.montserrat(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF14141E),
                              ),
                            ),
                            Text(
                              _formatCurrency(
                                totalKeseluruhan,
                              ).replaceFirst('Rp ', 'Rp. '),
                              style: GoogleFonts.montserrat(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFB54504),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // =======================================================
                  // PILIHAN METODE PEMBAYARAN
                  // =======================================================
                  Text(
                    'PILIH METODE PEMBAYARAN',
                    style: GoogleFonts.montserrat(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Opsi 1: QRIS
                  _buildPaymentMethodCard(
                    title: 'QRIS',
                    subtitle: null,
                    iconWidget: const Icon(
                      Icons.qr_code,
                      color: Colors.black,
                      size: 24,
                    ),
                    iconBgColor: Colors.grey.shade200,
                    isSelected: _selectedMethod == 'QRIS',
                    onTap: () => setState(() => _selectedMethod = 'QRIS'),
                  ),
                  const SizedBox(height: 12),

                  // Opsi 2: BCA Virtual Account
                  _buildPaymentMethodCard(
                    title: 'Bank Transfer BCA',
                    subtitle: 'Virtual Account',
                    iconWidget: const Icon(
                      Icons.account_balance,
                      color: Colors.black54,
                      size: 24,
                    ),
                    iconBgColor: Colors.grey.shade200,
                    isSelected: _selectedMethod == 'Bank Transfer BCA',
                    onTap: () =>
                        setState(() => _selectedMethod = 'Bank Transfer BCA'),
                  ),

                  const SizedBox(height: 40),

                  // =======================================================
                  // TOMBOL AKSI UTAMA: BUAT PESANAN
                  // =======================================================
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () async {
                        setState(() => _isLoading = true);
                        try {
                          int currentPesananId;
                          String currentKodeVerifikasi;
                          
                          if (widget.pesananId != null) {
                             currentPesananId = widget.pesananId!;
                             currentKodeVerifikasi = _pesanan?.kodeVerifikasi ?? 'TX$currentPesananId';
                          } else {
                            currentPesananId = await BookingService.instance.buatPesanan(
                              jadwalId: widget.validJadwalId!,
                              namaPemesan: widget.namaPemesan!,
                              emailPemesan: widget.emailPemesan!,
                              nomorTeleponPemesan: widget.nomorTeleponPemesan!,
                              jenisOlahraga: widget.jenisOlahraga,
                              totalBiaya: widget.totalHarga,
                              kodeVerifikasi: widget.kodeVerifikasi!,
                              catatan: widget.catatan!,
                            );
                            currentKodeVerifikasi = widget.kodeVerifikasi!;
                          }

                          final String expiredAtStr = _pesanan?.expiredAt ?? DateTime.now().add(const Duration(hours: 2)).toIso8601String();

                          await BookingService.instance
                              .simpanAtauUpdateNiatPembayaran(
                                pemesananId: currentPesananId,
                                idTransaksi: currentKodeVerifikasi,
                                metodePembayaran:
                                    _selectedMethod == 'Bank Transfer BCA'
                                    ? 'Bank Transfer'
                                    : 'E-Wallet',
                                namaProvider: _selectedMethod,
                                jumlahBayar: widget.totalHarga,
                              );

                          if (!mounted) return;

                          if (_selectedMethod == 'QRIS') {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => QrisPaymentPage(
                                  pesananId: currentPesananId,
                                  transactionId: currentKodeVerifikasi,
                                  totalAmount: widget.totalHarga,
                                  expiredAt: expiredAtStr,
                                ),
                              ),
                            );
                          } else if (_selectedMethod == 'Bank Transfer BCA') {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => BcaPaymentPage(
                                  pesananId: currentPesananId,
                                  transactionId: currentKodeVerifikasi,
                                  totalAmount: widget.totalHarga,
                                  expiredAt: expiredAtStr,
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            setState(() => _isLoading = false);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memproses pesanan: $e')));
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6600),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: _isLoading ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : Text(
                        widget.pesananId != null ? 'Lanjutkan Pembayaran' : 'Buat Pesanan',
                        style: GoogleFonts.montserrat(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  // ============================================================
  // WIDGET KUSTOM KARTU METODE PEMBAYARAN SEMIRIP GAMBAR
  // ============================================================
  Widget _buildPaymentMethodCard({
    required String title,
    String? subtitle,
    required Widget iconWidget,
    required Color iconBgColor,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFFFF6600) : Colors.grey.shade200,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(8),
              ),
              child: iconWidget,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.montserrat(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: const Color(0xFF14141E),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _buildCustomRadio(isSelected),
          ],
        ),
      ),
    );
  }

  // RADIO BUTTON BULAT KUSTOM SESUAI SNIPPET KODE ASLI
  Widget _buildCustomRadio(bool isSelected) {
    if (isSelected) {
      return Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFF6600), width: 2),
          color: Colors.white,
        ),
        child: Center(
          child: Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFFF6600),
            ),
          ),
        ),
      );
    } else {
      return Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFD9D9D9), width: 1.5),
          color: Colors.white,
        ),
      );
    }
  }
}
