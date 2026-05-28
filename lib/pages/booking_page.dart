// lib/pages/booking_page.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math';

// Impor model & service asli (tanpa mengubah arsitektur)
import '../models/jadwal_model.dart';
import '../models/user_model.dart';
import '../models/lapangan_model.dart';
import '../services/user_service.dart';
import '../services/schedule_service.dart';
import '../services/booking_service.dart';
import '../database/repository_jadwal.dart';
import 'payment_page.dart';

class BookingPage extends StatefulWidget {
  final JadwalModel? jadwal;
  const BookingPage({super.key, this.jadwal});

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  final int _selectedIndex = 2;

  String _selectedSport = 'Basketball';
  bool _isLoading = true;

  UserModel? _user;
  LapanganModel? _lapangan;

  // Controllers untuk input text (Informasi Pribadi & Voucher)
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _voucherController = TextEditingController();
  bool _isVoucherApplied = false;

  final Color _goraOrange = const Color(0xFFFF6600);

  // State untuk kalender dinamis
  late DateTime _currentMonth;
  DateTime? _selectedDate;
  Map<String, String> _ketersediaanData = {};

  @override
  void initState() {
    super.initState();
    _loadDataAwal();

    // Set inisialisasi kalender
    if (widget.jadwal != null) {
      try {
        _selectedDate = DateTime.parse(widget.jadwal!.tanggal);
      } catch (e) {
        _selectedDate = null;
      }
    } else {
      _selectedDate = null;
    }
    // Set current month ke tanggal 1 pada bulan yang dipilih
    DateTime baseDate = _selectedDate ?? DateTime.now();
    _currentMonth = DateTime(baseDate.year, baseDate.month, 1);
    _loadKetersediaan();
  }

  Future<void> _loadKetersediaan() async {
    try {
      final res1 = await ScheduleService.instance.getKetersediaanBulanan(
        lapanganId: widget.jadwal?.lapanganId ?? 1,
        tahun: _currentMonth.year,
        bulan: _currentMonth.month,
      );
      if (mounted) {
        setState(() {
          _ketersediaanData = res1;
        });
      }
    } catch (e) {
      // Abaikan error loading ketersediaan
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _voucherController.dispose();
    super.dispose();
  }

  Future<void> _loadDataAwal() async {
    try {
      final user = await UserService.instance.getProfil();

      if (widget.jadwal != null) {
        final lap = await ScheduleService.instance.getLapanganById(
          widget.jadwal!.lapanganId,
        );
        _lapangan = lap;
      }

      if (mounted) {
        setState(() {
          _user = user;
          _isLoading = false;
          // Set initial values untuk text fields dari data user
          if (_user != null) {
            _nameController.text = _user!.namaLengkap;
            _emailController.text = _user!.email;
            _phoneController.text = _user!.nomorTelepon;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _previousMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1, 1);
    });
    _loadKetersediaan();
  }

  void _nextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 1);
    });
    _loadKetersediaan();
  }

  Future<void> _kirimFormBooking() async {
    if (_user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data pengguna belum dimuat.')),
      );
      return;
    }

    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Silakan pilih tanggal pemesanan terlebih dahulu.',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Cari jadwal id yang tersedia untuk tanggal _selectedDate
      final String dateString =
          '${_selectedDate!.year}-${_selectedDate!.month.toString().padLeft(2, '0')}-${_selectedDate!.day.toString().padLeft(2, '0')}';

      final availableSlots = await ScheduleService.instance.getSlotByTanggal(
        lapanganId: _lapangan?.id ?? 1,
        tanggal: dateString,
      );

      int validJadwalId;
      if (availableSlots.isEmpty) {
        // Jika belum ada slot untuk tanggal ini, generate slot baru via Supabase
        await RepositoryJadwal.instance.generateJadwalHarian(
          lapanganId: _lapangan?.id ?? 1,
          tanggal: dateString,
        );
        // Ambil kembali slot yang baru saja dibuat
        final newSlots = await ScheduleService.instance.getSlotByTanggal(
          lapanganId: _lapangan?.id ?? 1,
          tanggal: dateString,
        );
        if (newSlots.isEmpty) {
          throw Exception('Gagal membuat slot jadwal. Silakan coba lagi.');
        }
        validJadwalId = newSlots.first.id!;
      } else {
        // Jika data jadwal sudah ada, filter yang masih tersedia
        final slotTersedia = availableSlots.where((slot) => slot.status == StatusJadwal.tersedia).toList();
        if (slotTersedia.isEmpty) {
          throw Exception('tanggal yang anda pilih sudah penuh.');
        }
        validJadwalId = slotTersedia.first.id!;
      }

      // Perhitungan biaya harian + layanan. Terdapat penambahan harga untuk Weekend (Sabtu/Minggu)
      final double baseHarga = _lapangan?.hargaPerHari ?? 1250000;
      final bool isWeekend =
          _selectedDate!.weekday == DateTime.saturday ||
          _selectedDate!.weekday == DateTime.sunday;
      final double hargaSewa = isWeekend ? baseHarga + 250000 : baseHarga;

      final double diskon = _isVoucherApplied ? (hargaSewa * 0.2) : 0.0;
      final double biayaLayanan = _lapangan?.biayaLayanan ?? 20000;
      final double totalBiaya = (hargaSewa - diskon) + biayaLayanan;

      final String kodeUnik = 'GR-${10000 + Random().nextInt(90000)}';

      // Ambil data dari input field jika diubah oleh user, jika kosong pakai dari DB
      final nama = _nameController.text.isNotEmpty
          ? _nameController.text
          : _user!.namaLengkap;
      final email = _emailController.text.isNotEmpty
          ? _emailController.text
          : _user!.email;
      final phone = _phoneController.text.isNotEmpty
          ? _phoneController.text
          : _user!.nomorTelepon;

      // Tidak lagi membuat pesanan di sini (dipindah ke PaymentPage)
      // agar status jadwal baru berubah saat user benar-benar klik "Buat Pesanan".
      final String catatanBooking = 'Dipesan untuk tanggal ${_formatTanggalIndo(_selectedDate!)}';

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => PaymentPage(
            totalHarga: totalBiaya,
            jenisOlahraga: _selectedSport,
            jadwal: widget.jadwal,
            validJadwalId: validJadwalId,
            namaPemesan: nama,
            emailPemesan: email,
            nomorTeleponPemesan: phone,
            kodeVerifikasi: kodeUnik,
            catatan: catatanBooking,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memproses booking: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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

  String _formatTanggalIndo(DateTime date) {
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
  }

  String _getMonthYearIndo(DateTime date) {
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
    return '${namaBulan[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF9F9F9),
        body: Center(child: CircularProgressIndicator(color: _goraOrange)),
      );
    }

    final double baseHarga = _lapangan?.hargaPerHari ?? 1250000;
    final bool isWeekend =
        _selectedDate != null &&
        (_selectedDate!.weekday == DateTime.saturday ||
            _selectedDate!.weekday == DateTime.sunday);
    final double hargaSewa = isWeekend ? baseHarga + 250000 : baseHarga;

    final double diskon = _isVoucherApplied ? (hargaSewa * 0.2) : 0.0;
    final double biayaLayanan = _lapangan?.biayaLayanan ?? 20000;
    final double totalTagihan = (hargaSewa - diskon) + biayaLayanan;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFFF9F9F9),
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        title: Text(
          'Pemesanan',
          style: GoogleFonts.montserrat(
            color: const Color(0xFF913B02),
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 20.0),
            child: Image.asset('assets/Logo.png', height: 35),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.grey.shade300, height: 1.0),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner Image
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'assets/image2.png',
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    height: 180,
                    width: double.infinity,
                    color: Colors.grey.shade300,
                    child: const Icon(
                      Icons.sports_basketball,
                      size: 60,
                      color: Colors.grey,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // KALENDER BULANAN
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'KALENDER BULANAN',
                    style: GoogleFonts.montserrat(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF6B4226),
                    ),
                  ),
                  Row(
                    children: [
                      Text(
                        _getMonthYearIndo(_currentMonth),
                        style: GoogleFonts.montserrat(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: _goraOrange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: _previousMonth,
                        child: const Icon(
                          Icons.chevron_left,
                          size: 24,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _nextMonth,
                        child: const Icon(
                          Icons.chevron_right,
                          size: 24,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Calendar Grid Box
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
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
                    // Days Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children:
                          ['MIN', 'SEN', 'SEL', 'RAB', 'KAM', 'JUM', 'SAB'].map(
                            (day) {
                              return Expanded(
                                child: Center(
                                  child: Text(
                                    day,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey.shade400,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ).toList(),
                    ),
                    const SizedBox(height: 16),
                    // Grid of dates
                    _buildDynamicCalendarGrid(),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // JENIS KEGIATAN
              Text(
                'JENIS KEGIATAN',
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF6B4226),
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.1,
                children: [
                  _buildSportOption('Basketball', Icons.sports_basketball),
                  _buildSportOption('Badminton', Icons.sports_tennis),
                  _buildSportOption('Futsal', Icons.sports_soccer),
                  _buildSportOption('Tennis', Icons.sports_baseball),
                  _buildSportOption('Voli', Icons.sports_volleyball),
                  _buildSportOption('Yoga', Icons.self_improvement),
                ],
              ),
              const SizedBox(height: 28),

              // INFORMASI PRIBADI
              Text(
                'INFORMASI PRIBADI',
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF6B4226),
                ),
              ),
              const SizedBox(height: 16),
              _buildTextField('Nama Lengkap', _nameController),
              const SizedBox(height: 16),
              _buildTextField('Email', _emailController),
              const SizedBox(height: 16),
              _buildTextField('Nomor Telepon', _phoneController),
              const SizedBox(height: 28),

              // RINGKASAN PESANAN
              Text(
                'RINGKASAN PESANAN',
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF6B4226),
                ),
              ),
              const SizedBox(height: 16),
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
                      _lapangan != null
                          ? _lapangan!.namaLapangan
                                .split(' - ')
                                .first
                                .toUpperCase()
                          : 'GOR GONDRONG',
                      style: GoogleFonts.montserrat(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF222222),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_selectedSport • ${_selectedDate != null ? _formatTanggalIndo(_selectedDate!) : "Pilih Tanggal"}',
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    const SizedBox(height: 24),
                    _buildSummaryRow(
                      isWeekend
                          ? 'Sewa Harian (Akhir Pekan)'
                          : 'Sewa Harian (Hari Biasa)',
                      _formatCurrency(hargaSewa),
                    ),
                    if (_isVoucherApplied) ...[
                      const SizedBox(height: 12),
                      _buildSummaryRow(
                        'Diskon Voucher (20%)',
                        '-${_formatCurrency(diskon)}',
                      ),
                    ],
                    const SizedBox(height: 12),
                    _buildSummaryRow(
                      'Biaya Layanan',
                      _formatCurrency(biayaLayanan),
                    ),
                    const SizedBox(height: 16),
                    // Dashed divider visual representation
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
                    // Voucher Input
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'KODE VOUCHER',
                          style: TextStyle(
                            fontSize: 9,
                            color: Colors.grey,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 40,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12.0,
                                  ),
                                  child: TextField(
                                    controller: _voucherController,
                                    decoration: const InputDecoration(
                                      border: InputBorder.none,
                                      hintText: 'Masukkan kode voucher',
                                      hintStyle: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                    ),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                              Container(
                                height: 40,
                                decoration: BoxDecoration(
                                  color: _goraOrange,
                                  borderRadius: const BorderRadius.only(
                                    topRight: Radius.circular(8),
                                    bottomRight: Radius.circular(8),
                                  ),
                                ),
                                child: TextButton(
                                  onPressed: () {
                                    if (_voucherController.text
                                            .trim()
                                            .toUpperCase() ==
                                        'GORAFIRST') {
                                      setState(() {
                                        _isVoucherApplied = true;
                                      });
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Voucher GORAFIRST berhasil digunakan! Diskon 20% diterapkan.',
                                          ),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    } else {
                                      setState(() {
                                        _isVoucherApplied = false;
                                      });
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Kode voucher tidak valid.',
                                          ),
                                          backgroundColor: Colors.red,
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text(
                                    'Terapkan',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total Harga',
                          style: GoogleFonts.montserrat(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF222222),
                          ),
                        ),
                        Text(
                          _formatCurrency(totalTagihan),
                          style: GoogleFonts.montserrat(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: _goraOrange,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Button Lanjut Pembayaran
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _kirimFormBooking,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _goraOrange,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'Lanjut ke Pembayaran',
                    style: GoogleFonts.montserrat(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          if (index == 0) Navigator.pushReplacementNamed(context, '/home');
          if (index == 1) Navigator.pushReplacementNamed(context, '/jadwal');
          if (index == 3) Navigator.pushReplacementNamed(context, '/profile');
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFFB54504),
        unselectedItemColor: Colors.grey.shade500,
        showUnselectedLabels: true,
        selectedLabelStyle: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
        unselectedLabelStyle: const TextStyle(fontSize: 10),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Jadwal',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.confirmation_number),
            label: 'Booking',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  // --- Helpers UI ---

  Widget _buildDynamicCalendarGrid() {
    List<Widget> rows = [];
    Color fadedColor = const Color(0xFFFFEAE8);

    DateTime firstDayOfMonth = DateTime(
      _currentMonth.year,
      _currentMonth.month,
      1,
    );
    int daysInMonth = DateTime(
      _currentMonth.year,
      _currentMonth.month + 1,
      0,
    ).day;

    // weekday returns 1 (Senin) to 7 (Minggu)
    // Di desain kita, index ke-0 adalah MIN (Minggu)
    int firstWeekday = firstDayOfMonth.weekday;
    int startingIndex = firstWeekday == 7 ? 0 : firstWeekday;

    int daysInPrevMonth = DateTime(
      _currentMonth.year,
      _currentMonth.month,
      0,
    ).day;

    int currentDay = 1;
    int nextMonthDay = 1;

    for (int week = 0; week < 6; week++) {
      List<Widget> daysRow = [];
      for (int i = 0; i < 7; i++) {
        if (week == 0 && i < startingIndex) {
          // Tanggal dari bulan sebelumnya
          int prevDay = daysInPrevMonth - startingIndex + i + 1;
          daysRow.add(_buildCalendarDayText('$prevDay', color: fadedColor));
        } else if (currentDay <= daysInMonth) {
          // Tanggal di bulan ini
          DateTime cellDate = DateTime(
            _currentMonth.year,
            _currentMonth.month,
            currentDay,
          );
          bool isSelected =
              _selectedDate?.year == cellDate.year &&
              _selectedDate?.month == cellDate.month &&
              _selectedDate?.day == cellDate.day;

          daysRow.add(_buildCalendarDay(cellDate, isSelected));
          currentDay++;
        } else {
          // Tanggal di bulan berikutnya
          daysRow.add(
            _buildCalendarDayText('$nextMonthDay', color: fadedColor),
          );
          nextMonthDay++;
        }
      }
      rows.add(
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: daysRow,
        ),
      );

      if (currentDay > daysInMonth && week >= 4) {
        break; // Tidak perlu render baris ke-6 jika bulan sudah habis
      }
      if (week < 5) rows.add(const SizedBox(height: 12));
    }

    return Column(children: rows);
  }

  Widget _buildCalendarDay(DateTime date, bool isSelected) {
    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);
    bool isPast = date.isBefore(today);

    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final status = _ketersediaanData[dateStr]?.toLowerCase();
    bool isBooked =
        (status == 'penuh' || status == 'terpesan' || status == 'tutup');

    bool isDisabled = isPast || isBooked;

    return Expanded(
      child: GestureDetector(
        onTap: isDisabled
            ? null
            : () {
                setState(() {
                  _selectedDate = date;
                });
              },
        child: Center(
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isSelected ? _goraOrange : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (isDisabled
                            ? Colors.grey.shade300
                            : const Color(0xFF444444)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarDayText(
    String text, {
    Color color = const Color(0xFF444444),
  }) {
    return Expanded(
      child: Center(
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSportOption(String name, IconData icon) {
    bool isSelected = _selectedSport == name;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedSport = name;
        });
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? _goraOrange : Colors.grey.shade200,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 26,
              color: isSelected ? _goraOrange : const Color(0xFF5A3C2A),
            ),
            const SizedBox(height: 10),
            Text(
              name,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? _goraOrange : const Color(0xFF444444),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Color(0xFF222222),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: TextField(
            controller: controller,
            decoration: const InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              isDense: true,
            ),
            style: const TextStyle(fontSize: 13, color: Color(0xFF444444)),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: Colors.grey)),
        Text(
          value,
          style: const TextStyle(fontSize: 13, color: Color(0xFF444444)),
        ),
      ],
    );
  }
}
