import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'booking_page.dart';
import '../services/schedule_service.dart';
import '../models/jadwal_model.dart';

class JadwalPage extends StatefulWidget {
  const JadwalPage({Key? key}) : super(key: key);

  @override
  State<JadwalPage> createState() => _JadwalPageState();
}

class _JadwalPageState extends State<JadwalPage> {
  int _selectedIndex = 1;
  late int _currentYear;
  late int _currentMonth;
  late int _realYear;
  late int _realMonth;

  Map<String, String> _ketersediaanData = {};
  DateTime? _selectedDate;
  JadwalModel? _selectedJadwal;
  List<JadwalModel> _slots = [];
  bool _isLoadingKetersediaan = true;
  bool _isSlotsLoading = false;

  final List<String> _monthNames = [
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

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentYear = now.year;
    _currentMonth = now.month;
    _realYear = now.year;
    _realMonth = now.month;
    _loadKetersediaan();
  }

  Future<void> _loadKetersediaan() async {
    setState(() {
      _isLoadingKetersediaan = true;
    });
    try {
      final res1 = await ScheduleService.instance.getKetersediaanBulanan(
        lapanganId: 1,
        tahun: _currentYear,
        bulan: _currentMonth,
      );
      int nextMonth = _currentMonth == 12 ? 1 : _currentMonth + 1;
      int nextYear = _currentMonth == 12 ? _currentYear + 1 : _currentYear;
      final res2 = await ScheduleService.instance.getKetersediaanBulanan(
        lapanganId: 1,
        tahun: nextYear,
        bulan: nextMonth,
      );

      if (mounted) {
        setState(() {
          _ketersediaanData.clear();
          _ketersediaanData.addAll(res1);
          _ketersediaanData.addAll(res2);
          _isLoadingKetersediaan = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingKetersediaan = false;
        });
      }
    }
  }

  void _onDayTapped(int day, int month, int year) async {
    final date = DateTime(year, month, day);
    // Langsung set selectedDate dulu agar hari langsung terlihat terpilih (highlight orange)
    setState(() {
      _selectedDate = date;
      _selectedJadwal = null;
      _slots = [];
      _isSlotsLoading = true; // Mulai loading slot
    });
    final dateStr =
        '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
    try {
      final slots = await ScheduleService.instance.getSlotByTanggal(
        lapanganId: 1,
        tanggal: dateStr,
      );
      if (mounted) {
        setState(() {
          _slots = slots;
          if (_slots.length == 1 && _slots.first.bisaDipesan) {
            _selectedJadwal = _slots.first;
          }
          _isSlotsLoading = false; // Selesai loading
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSlotsLoading = false;
        }); // Tetap matikan loading meski error
      }
    }
  }

  int _daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  int _firstWeekdayOfMonth(int year, int month) {
    int weekday = DateTime(year, month, 1).weekday;
    return weekday == 7 ? 0 : weekday; // Sunday as 0
  }

  String _getDayStatus(int day, int month, int year) {
    DateTime date = DateTime(year, month, day);
    DateTime today = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    if (date.isBefore(today)) {
      return 'holiday';
    }

    final dateStr =
        '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
    final status = _ketersediaanData[dateStr]?.toLowerCase();
    if (status == 'tersedia') return 'available';
    if (status == 'penuh' || status == 'terpesan') return 'full';
    if (status == 'tutup') return 'holiday';
    return 'available'; // Default
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'available':
        return const Color(0xFF10B981); // Green
      case 'full':
        return const Color(0xFFEF4444); // Red
      case 'holiday':
        return const Color(0xFF6B7280); // Grey
      default:
        return Colors.transparent;
    }
  }

  String _getHeaderText() {
    return '${_monthNames[_currentMonth - 1]} $_currentYear';
  }

  bool get _canGoBack {
    return (_currentYear > _realYear) ||
        (_currentYear == _realYear && _currentMonth > _realMonth);
  }

  Widget _buildCalendarCard(int year, int month) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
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
          // Days of week
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              _DayOfWeek('S'),
              _DayOfWeek('M'),
              _DayOfWeek('T'),
              _DayOfWeek('W'),
              _DayOfWeek('T'),
              _DayOfWeek('F'),
              _DayOfWeek('S'),
            ],
          ),
          const SizedBox(height: 16),

          // Calendar Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 16,
              crossAxisSpacing: 8,
              childAspectRatio: 0.8,
            ),
            itemCount:
                _firstWeekdayOfMonth(year, month) + _daysInMonth(year, month),
            itemBuilder: (context, index) {
              int firstWeekday = _firstWeekdayOfMonth(year, month);
              if (index < firstWeekday) {
                return const SizedBox.shrink();
              }
              int dayNum = index - firstWeekday + 1;
              String status = _getDayStatus(dayNum, month, year);
              bool isSelected =
                  _selectedDate?.year == year &&
                  _selectedDate?.month == month &&
                  _selectedDate?.day == dayNum;

              bool isPast = DateTime(year, month, dayNum).isBefore(
                DateTime(
                  DateTime.now().year,
                  DateTime.now().month,
                  DateTime.now().day,
                ),
              );

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: isPast
                      ? null
                      : () => _onDayTapped(dayNum, month, year),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFFF6600).withOpacity(0.15)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFFFF6600)
                            : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$dayNum',
                          style: TextStyle(
                            fontSize: 16,
                            color: isSelected
                                ? const Color(0xFFFF6600)
                                : Colors.grey.shade800,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: _getStatusColor(status),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool canGoBack = _canGoBack;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        elevation: 3,
        shadowColor: Colors.black.withOpacity(0.4),
        title: Text(
          'Jadwal',
          style: GoogleFonts.montserrat(
            color: const Color(0xFFB54504),
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Center(child: Image.asset('assets/logo.png', height: 85)),
          ),
        ],
      ),
      body: _isLoadingKetersediaan
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF6600)),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Month Header with navigation arrows
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _getHeaderText(),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A1A24),
                        ),
                      ),
                      Row(
                        children: [
                          _buildNavButton(Icons.chevron_left, () {
                            setState(() {
                              if (_currentMonth == 1) {
                                _currentMonth = 12;
                                _currentYear--;
                              } else {
                                _currentMonth--;
                              }
                            });
                            _loadKetersediaan();
                          }, enabled: canGoBack),
                          const SizedBox(width: 8),
                          _buildNavButton(Icons.chevron_right, () {
                            setState(() {
                              if (_currentMonth == 12) {
                                _currentMonth = 1;
                                _currentYear++;
                              } else {
                                _currentMonth++;
                              }
                            });
                            _loadKetersediaan();
                          }),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Single Calendar Card (current month only)
                  _buildCalendarCard(_currentYear, _currentMonth),
                  const SizedBox(height: 28),

                  // Legend
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildLegendItem('Available', const Color(0xFF10B981)),
                      _buildLegendItem('Full', const Color(0xFFEF4444)),
                      _buildLegendItem(
                        'Holiday / Closed',
                        const Color(0xFF6B7280),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Slots Section
                  if (_selectedDate != null) ...[
                    Text(
                      'Pilih Jam: ${_selectedDate!.day}/${_selectedDate!.month}/${_selectedDate!.year}',
                      style: GoogleFonts.montserrat(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1A1A24),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Bug fix: tampilkan loading saat slot masih dimuat dari server
                    if (_isSlotsLoading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 12.0),
                          child: CircularProgressIndicator(
                            color: Color(0xFFFF6600),
                            strokeWidth: 2.5,
                          ),
                        ),
                      )
                    else if (_slots.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 16,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: Colors.grey,
                              size: 16,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Slot kosong untuk tanggal ini.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _slots.map((slot) {
                          bool isSelected = _selectedJadwal?.id == slot.id;
                          bool isAvailable = slot.bisaDipesan;
                          return GestureDetector(
                            onTap: isAvailable
                                ? () {
                                    setState(() {
                                      _selectedJadwal = slot;
                                    });
                                  }
                                : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFFFF6600)
                                    : (isAvailable
                                          ? Colors.white
                                          : const Color(0xFFFFEBEE)),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFFFF6600)
                                      : (isAvailable
                                            ? Colors.grey.shade300
                                            : const Color(0xFFEF4444)),
                                ),
                              ),
                              child: Text(
                                slot.rentangJam,
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : (isAvailable
                                            ? Colors.black87
                                            : const Color(0xFFEF4444)),
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 32),
                  ] else ...[
                    const SizedBox(height: 16),
                  ],

                  // Book Button
                  Container(
                    decoration: BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF5C00).withOpacity(0.3),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        onPressed: () {
                          if (_selectedDate == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Silakan pilih tanggal terlebih dahulu',
                                ),
                                backgroundColor: Color(0xFFFF5C00),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            return;
                          }
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  BookingPage(jadwal: _selectedJadwal),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF5C00),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Pesan Sekarang',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          if (index == 0) {
            Navigator.pushReplacementNamed(context, '/home');
          } else if (index == 2) {
            Navigator.pushReplacementNamed(context, '/booking');
          } else if (index == 3) {
            Navigator.pushReplacementNamed(context, '/profile');
          } else {
            setState(() {
              _selectedIndex = index;
            });
          }
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFFC44500),
        unselectedItemColor: Colors.grey.shade500,
        showUnselectedLabels: true,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.normal,
          fontSize: 11,
        ),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: 'Jadwal',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.confirmation_number_outlined),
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

  Widget _buildNavButton(
    IconData icon,
    VoidCallback? onTap, {
    bool enabled = true,
  }) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: enabled ? const Color(0xFFF3F4F6) : const Color(0xFFF9FAFB),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 20,
          color: enabled ? Colors.grey.shade800 : Colors.grey.shade400,
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
        ),
      ],
    );
  }
}

class _DayOfWeek extends StatelessWidget {
  final String label;
  const _DayOfWeek(this.label);
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 30,
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
      ),
    );
  }
}
