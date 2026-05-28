// lib/ui/bca_payment_page.dart

import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/booking_service.dart';
import '../services/user_service.dart';
import '../models/user_model.dart';
import 'detail_pemesanan_page.dart';
import 'home_page.dart';
import 'riwayat_pesanan_page.dart';

class BcaPaymentPage extends StatefulWidget {
  final int pesananId;
  final String transactionId;
  final double totalAmount;
  final String expiredAt;

  const BcaPaymentPage({
    super.key,
    required this.pesananId,
    required this.transactionId,
    required this.totalAmount,
    required this.expiredAt,
  });

  @override
  State<BcaPaymentPage> createState() => _BcaPaymentPageState();
}

class _BcaPaymentPageState extends State<BcaPaymentPage> {
  int _secondsRemaining = 0; 
  Timer? _timer;
  bool _isSimulatingPayment = false;

  UserModel? _currentUser;
  bool _isLoadingUser = true;

  late String _virtualAccountNo;

  @override
  void initState() {
    super.initState();
    _virtualAccountNo = _generateRandomVA();
    _loadUserData();
    _hitungSisaWaktuAsli();
  }

  String _generateRandomVA() {
    final random = Random();
    String va = '8801'; // Kode perusahaan GORA
    for (int i = 0; i < 12; i++) {
      va += random.nextInt(10).toString();
    }
    // Format sebagai XXXX XXXX XXXX XXXX
    return '${va.substring(0,4)} ${va.substring(4,8)} ${va.substring(8,12)} ${va.substring(12,16)}';
  }

  // ============================================================
  // FETCH DATA USER DARI DATABASE (SQLite via UserService)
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
    
    BookingService.instance.batalkanPesananKedaluwarsaOtomatis().then((_) {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Waktu Habis'),
          content: const Text('Batas waktu pembayaran telah habis. Pesanan dibatalkan otomatis dan slot jadwal dilepaskan.'),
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
            )
          ],
        ),
      );
    }).catchError((e) {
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
        metodePembayaran: 'Bank Transfer',
        jumlahBayar: widget.totalAmount,
        namaProvider: 'BCA Virtual Account',
      );

      if (!mounted) return;
      _timer?.cancel(); 
      
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => DetailPemesananPage(pesananId: widget.pesananId)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSimulatingPayment = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal simulasi pembayaran: $e')),
      );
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
  // BUILD UI UTAMA
  // ============================================================
  @override
  Widget build(BuildContext context) {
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
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            
            // =======================================================
            // KARTU 1: ID TRANSAKSI & NOMOR VA
            // =======================================================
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
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.account_balance, color: Colors.black54, size: 24),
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
                            'Bank BCA',
                            style: GoogleFonts.montserrat(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF14141E),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE3EFFF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Virtual Account',
                          style: TextStyle(
                            color: Color(0xFF3B82F6),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20.0),
                    child: Divider(color: Colors.grey.shade100, thickness: 1),
                  ),
                  
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Nomor Virtual Account',
                      style: GoogleFonts.montserrat(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  
                  // Kotak Nomor VA + Tombol Salin (Copy ClipBoard)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _virtualAccountNo,
                          style: GoogleFonts.montserrat(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                            color: const Color(0xFF14141E),
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: _virtualAccountNo.replaceAll(' ', '')));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Nomor Virtual Account berhasil disalin!'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                          child: Row(
                            children: const [
                              Icon(Icons.copy, color: Color(0xFFFF6600), size: 14),
                              SizedBox(width: 4),
                              Text(
                                'Salin',
                                style: TextStyle(
                                  color: Color(0xFFFF6600),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // =======================================================
            // KARTU 2: INFORMASI PRIBADI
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
                  Text(
                    'INFORMASI PRIBADI',
                    style: GoogleFonts.montserrat(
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
                    _buildInfoRow('Nama Lengkap', _currentUser?.namaLengkap ?? '-'),
                    const SizedBox(height: 12),
                    _buildInfoRow('Email', _currentUser?.email ?? '-'),
                    const SizedBox(height: 12),
                    _buildInfoRow('Nomor Telepon', _currentUser?.nomorTelepon ?? '-'),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            // =======================================================
            // KARTU 3: RINGKASAN TRANSAKSI
            // =======================================================
            Text(
              'Ringkasan Transaksi',
              style: GoogleFonts.montserrat(
                fontSize: 16,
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
                        style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                      ),
                      Text(
                        _formatCurrency(widget.totalAmount),
                        style: GoogleFonts.montserrat(
                          fontSize: 20,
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
                        style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.timer, color: Color(0xFFD32F2F), size: 16),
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

            // =======================================================
            // INSTRUKSI PEMBAYARAN (Sesuai Mockup)
            // =======================================================
            Text(
              'Instruksi Pembayaran',
              style: GoogleFonts.montserrat(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF14141E),
              ),
            ),
            const SizedBox(height: 16),
            
            _buildInstructionStep('1', 'Masukkan kartu ATM BCA & PIN.'),
            _buildInstructionStep('2', 'Pilih menu Transaksi Lainnya > Transfer > Ke Rek BCA Virtual Account.'),
            _buildInstructionStep('3', 'Masukkan Kode Perusahaan 8801 (GORA Sports).'),
            _buildInstructionStep('4', 'Masukkan Nomor Virtual Account yang tertera di atas.'),
            _buildInstructionStep('5', 'Konfirmasi detail transaksi dan pilih Ya.'),
            
            const SizedBox(height: 32),

            // =======================================================
            // TOMBOL AKSI BAWAH
            // =======================================================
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
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
                    MaterialPageRoute(builder: (context) => const RiwayatPesananPage()),
                    (route) => route.isFirst,
                  );
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFFF6600)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text(
                  'Riwayat Pemesanan',
                  style: GoogleFonts.montserrat(
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFF6600),
                    fontSize: 15,
                  ),
                ),
              ),
            ),

            // TOMBOL DEBUG / SIMULASI PEMBAYARAN VIA VA BANK
            const SizedBox(height: 24),
            Center(
              child: TextButton(
                onPressed: _isSimulatingPayment || _secondsRemaining <= 0 ? null : _simulasiBayarLunas,
                child: _isSimulatingPayment 
                  ? const SizedBox(
                      width: 20, height: 20, 
                      child: CircularProgressIndicator(strokeWidth: 2)
                    )
                  : const Text(
                      'Simulasikan Pembayaran Berhasil (Dev Only)',
                      style: TextStyle(color: Colors.grey, fontSize: 12, decoration: TextDecoration.underline),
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

  Widget _buildInstructionStep(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFFFE5D6),
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Color(0xFFB54504),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.grey.shade700,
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