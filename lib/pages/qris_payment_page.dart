// lib/ui/qris_payment_page.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Sesuaikan path import ini jika berbeda dengan struktur folder Anda
import '../services/booking_service.dart';
import '../services/user_service.dart';
import '../models/user_model.dart';
import 'detail_pemesanan_page.dart';
import 'home_page.dart';
import 'riwayat_pesanan_page.dart';

class QrisPaymentPage extends StatefulWidget {
  final int pesananId;
  final String transactionId;
  final double totalAmount;
  final String expiredAt;

  const QrisPaymentPage({
    super.key,
    required this.pesananId,
    required this.transactionId,
    required this.totalAmount,
    required this.expiredAt,
  });

  @override
  State<QrisPaymentPage> createState() => _QrisPaymentPageState();
}

class _QrisPaymentPageState extends State<QrisPaymentPage> {
  // Telah diinisialisasi ke 0 untuk mencegah LateInitializationError
  int _secondsRemaining = 0;
  Timer? _timer;
  bool _isSimulatingPayment = false;

  UserModel? _currentUser;
  bool _isLoadingUser = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _hitungSisaWaktuAsli();
  }

  // ============================================================
  // FETCH DATA USER (Aman dari dispose error)
  // ============================================================
  Future<void> _loadUserData() async {
    try {
      final user = await UserService.instance.getProfil();
      if (mounted) {
        setState(() {
          _currentUser = user;
          _isLoadingUser = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingUser = false);
      }
    }
  }

  // ============================================================
  // LOGIKA TIMER TERINTEGRASI DATABASE
  // ============================================================
  void _hitungSisaWaktuAsli() {
    try {
      final expiredDate = DateTime.parse(widget.expiredAt);
      final now = DateTime.now();

      final difference = expiredDate.difference(now);
      _secondsRemaining = difference.inSeconds > 0 ? difference.inSeconds : 0;

      if (_secondsRemaining > 0) {
        _startTimer();
      } else {
        // PERBAIKAN: Gunakan PostFrameCallback agar tidak memanggil dialog
        // saat widget tree masih dalam proses build.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _handleExpired();
        });
      }
    } catch (e) {
      _secondsRemaining = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleExpired();
      });
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;

      if (_secondsRemaining > 0) {
        setState(() {
          _secondsRemaining--;
        });
      } else {
        timer.cancel();
        _handleExpired();
      }
    });
  }

  void _handleExpired() {
    if (!mounted) return;

    BookingService.instance
        .batalkanPesananKedaluwarsaOtomatis()
        .then((_) {
          if (!mounted) return;
          showDialog(
            context: context,
            barrierDismissible:
                false, // User tidak bisa menutup dialog dengan klik di luar
            builder: (context) => AlertDialog(
              title: const Text('Waktu Habis'),
              content: const Text(
                'Batas waktu pembayaran telah habis. Pesanan dibatalkan otomatis dan slot jadwal dilepaskan.',
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => const HomePage()),
                      (route) => false,
                    );
                  },
                  child: const Text('Kembali ke Beranda'),
                ),
              ],
            ),
          );
        })
        .catchError((e) {
          // Menangkap error diam-diam jika query batal gagal
          debugPrint('Error saat membatalkan pesanan kedaluwarsa: $e');
        });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // ============================================================
  // SIMULASI PEMBAYARAN OTOMATIS
  // ============================================================
  Future<void> _simulasiBayarLunas() async {
    if (!mounted) return;
    setState(() => _isSimulatingPayment = true);

    try {
      await BookingService.instance.prosesPembayaranOtomatis(
        pemesananId: widget.pesananId,
        idTransaksi: widget.transactionId,
        metodePembayaran: 'E-Wallet',
        jumlahBayar: widget.totalAmount,
        namaProvider: 'QRIS',
      );

      if (!mounted) return;
      _timer?.cancel(); // Matikan timer saat sukses

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) =>
              DetailPemesananPage(pesananId: widget.pesananId),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSimulatingPayment = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal simulasi pembayaran: $e')));
    }
  }

  // ============================================================
  // FORMATTING TEXT
  // ============================================================
  String _formatTime(int totalSeconds) {
    int hours = totalSeconds ~/ 3600;
    int minutes = (totalSeconds % 3600) ~/ 60;
    int seconds = totalSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatCurrency(double amount) {
    final str = amount.toInt().toString();
    var result = '';
    for (int i = 0; i < str.length; i++) {
      if (i > 0 && i % 3 == 0) result = '.$result';
      result = str[str.length - 1 - i] + result;
    }
    return 'Rp $result';
  }

  // ============================================================
  // BUILD UI UTAMA (Sesuai Desain Mockup Gambar)
  // ============================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        shadowColor: Colors.black.withOpacity(0.1),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF14141E)),
          onPressed: () {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (context) => const HomePage()),
              (route) => false,
            );
          },
        ),
        title: Text(
          'Detail Pembayaran',
          style: GoogleFonts.montserrat(
            color: const Color(0xFF14141E),
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // KARTU 1: QR CODE & TRANSAKSI INFO
            Container(
              padding: const EdgeInsets.all(24),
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
                children: [
                  Text(
                    'ID Transaksi',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '#${widget.transactionId}',
                    style: GoogleFonts.montserrat(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFFF6600),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Row Metode Pembayaran
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.qr_code_scanner,
                          color: Colors.grey.shade600,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'METODE PEMBAYARAN',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade500,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            'QRIS',
                            style: GoogleFonts.montserrat(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF14141E),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'E-Wallet',
                          style: TextStyle(
                            color: Colors.blue.shade700,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    child: Divider(color: Colors.grey.shade100, thickness: 1),
                  ),

                  Text(
                    'Scan QR ini',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Simulasi Tampilan Barcode Besar
                  Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.grey.shade200, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Icon(
                        Icons.qr_code_2,
                        size: 200,
                        color: Colors.grey.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // KARTU 2: INFORMASI PRIBADI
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
                  Text(
                    'INFORMASI PRIBADI',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade600,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (_isLoadingUser)
                    const Center(child: CircularProgressIndicator())
                  else ...[
                    _buildInfoRow(
                      'Nama Lengkap',
                      _currentUser?.namaLengkap ?? '-',
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow('Email', _currentUser?.email ?? '-'),
                    const SizedBox(height: 12),
                    _buildInfoRow(
                      'Nomor Telepon',
                      _currentUser?.nomorTelepon ?? '-',
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            // KARTU 3: RINGKASAN TRANSAKSI
            Text(
              'Ringkasan Transaksi',
              style: GoogleFonts.montserrat(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF14141E),
              ),
            ),
            const SizedBox(height: 12),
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
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Pembayaran',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Text(
                        _formatCurrency(widget.totalAmount),
                        style: GoogleFonts.montserrat(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFF6600),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                    child: Divider(color: Colors.grey.shade100, thickness: 1),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Bayar Dalam',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            color: Color(0xFFD32F2F),
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formatTime(_secondsRemaining),
                            style: GoogleFonts.montserrat(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFD32F2F),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // CARA PEMBAYARAN
            Text(
              'CARA PEMBAYARAN',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade700,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 16),
            _buildStep(
              '1',
              'Buka aplikasi m-banking atau e-wallet pilihan Anda (Gopay, OVO, Dana, dll).',
            ),
            _buildStep(
              '2',
              'Pilih menu Scan QRIS dan arahkan kamera ke kode di atas.',
            ),
            _buildStep(
              '3',
              'Periksa jumlah pembayaran dan konfirmasi transaksi.',
            ),

            const SizedBox(height: 32),

            // TOMBOL AKSI BAWAH
            SizedBox(
              width: double.infinity,
              height: 50,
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
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Beranda',
                  style: GoogleFonts.montserrat(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const RiwayatPesananPage(),
                    ),
                    (route) => route.isFirst,
                  );
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFFF6600)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  'Riwayat Pemesanan',
                  style: GoogleFonts.montserrat(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF6600),
                    fontSize: 15,
                  ),
                ),
              ),
            ),

            // TOMBOL DEBUG / SIMULASI PEMBAYARAN
            const SizedBox(height: 24),
            Center(
              child: TextButton(
                onPressed: _isSimulatingPayment || _secondsRemaining <= 0
                    ? null
                    : _simulasiBayarLunas,
                child: _isSimulatingPayment
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Simulasikan Pembayaran Berhasil (Dev Only)',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                          decoration: TextDecoration.underline,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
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
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStep(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: const BoxDecoration(
              color: Color(0xFFFFE5D6),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Color(0xFFB54504),
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.grey.shade800,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
