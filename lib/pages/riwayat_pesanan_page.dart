import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// Import Service dan Model asli
import '../services/booking_service.dart';
import '../services/schedule_service.dart';
import '../models/pemesanan_model.dart';

// Import Halaman Tujuan
import 'detail_pemesanan_page.dart';
import 'payment_page.dart';
import 'bca_payment_page.dart';
import 'qris_payment_page.dart';

class RiwayatPesananPage extends StatefulWidget {
  const RiwayatPesananPage({super.key});

  @override
  State<RiwayatPesananPage> createState() => _RiwayatPesananPageState();
}

class _RiwayatPesananPageState extends State<RiwayatPesananPage> {
  String _selectedFilter = 'Semua';
  final List<String> _filters = ['Semua', 'Belum Dibayar', 'Sudah Dibayar', 'Selesai'];

  // List ini sekarang kosong di awal dan akan diisi data dari SQLite
  List<Map<String, dynamic>> _allOrders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDataRiwayat();
  }

  // ============================================================
  // LOGIKA PENGAMBILAN DATA DARI DATABASE
  // ============================================================
  Future<void> _loadDataRiwayat() async {
    try {
      // 1. Ambil seluruh pesanan milik user yang sedang login
      final pesananList = await BookingService.instance.getRiwayatPesanan();
      
      List<Map<String, dynamic>> tempOrders = [];
      final todayDate = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);

      // 2. Looping setiap pesanan untuk melengkapi datanya (Jadwal & Pembayaran)
      for (var pesanan in pesananList) {
        // Abaikan pesanan yang dibatalkan agar tidak muncul di tab (opsional)
        if (pesanan.status == StatusPemesanan.dibatalkan) continue;

        // Ambil data jadwal untuk mengetahui tanggal main
        final jadwal = await ScheduleService.instance.getJadwalById(pesanan.jadwalId);
        if (jadwal == null) continue;

        // Ambil data pembayaran jika sudah ada
        final pembayaran = await BookingService.instance.getPembayaranByPesanan(pesanan.id!);

        // 3. LOGIKA KLASIFIKASI TAB BERDASARKAN STATUS & TANGGAL
        String kategoriTab = '';
        if (pesanan.status == StatusPemesanan.menunggu) {
          kategoriTab = 'Belum Dibayar';
        } else if (pesanan.status == StatusPemesanan.dikonfirmasi) {
          // Jika sudah dikonfirmasi, cek apakah tanggal main sudah lewat
          DateTime tanggalMain = DateTime.parse(jadwal.tanggal);
          if (tanggalMain.isBefore(todayDate)) {
            kategoriTab = 'Selesai';
          } else {
            kategoriTab = 'Sudah Dibayar';
          }
        }

        // 4. Masukkan ke dalam map untuk di-render oleh UI
        tempOrders.add({
          'pesanan_obj': pesanan,
          'jadwal_obj': jadwal,
          'pembayaran_obj': pembayaran,
          'status_tab': kategoriTab,
          'title': 'GOR GONDRONG',
          'sportType': pesanan.jenisOlahraga,
          'date': _formatTanggal(jadwal.tanggal),
          // Jika belum dibayar, jangan tampilkan metode
          'paymentMethod': pembayaran != null 
              ? (pembayaran.namaProvider ?? pembayaran.metodePembayaran.name) 
              : 'Belum Pilih Metode',
        });
      }

      // Sort logic: Belum Dibayar (top), Sudah Dibayar (middle), Selesai (bottom)
      tempOrders.sort((a, b) {
        int priorityA = a['status_tab'] == 'Belum Dibayar' ? 1 : (a['status_tab'] == 'Sudah Dibayar' ? 2 : 3);
        int priorityB = b['status_tab'] == 'Belum Dibayar' ? 1 : (b['status_tab'] == 'Sudah Dibayar' ? 2 : 3);
        return priorityA.compareTo(priorityB);
      });

      if (mounted) {
        setState(() {
          _allOrders = tempOrders;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat riwayat: $e')),
        );
      }
    }
  }

  // ============================================================
  // FUNGSI UTILITY (Ikon & Format Teks)
  // ============================================================
  String _formatTanggal(String tanggalStr) {
    try {
      final parts = tanggalStr.split('-');
      const bulan = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
      return '${parts[2]} ${bulan[int.parse(parts[1]) - 1]} ${parts[0]}';
    } catch (e) {
      return tanggalStr;
    }
  }

  IconData _getSportIcon(String sport) {
    final s = sport.toLowerCase();
    if (s.contains('futsal')) return Icons.sports_soccer;
    if (s.contains('basket')) return Icons.sports_basketball;
    if (s.contains('tenis') || s.contains('tennis')) return Icons.sports_tennis;
    if (s.contains('voli')) return Icons.sports_volleyball;
    return Icons.sports;
  }

  @override
  Widget build(BuildContext context) {
    // Filter list berdasarkan tab yang dipilih
    final filteredOrders = _selectedFilter == 'Semua'
        ? _allOrders
        : _allOrders.where((order) => order['status_tab'] == _selectedFilter).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        shape: const Border(bottom: BorderSide(color: Color(0xFFEEEEEE), width: 1)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF14141E)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Riwayat Pesanan',
          style: GoogleFonts.montserrat(
            color: const Color(0xFF14141E),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: Color(0xFFFF6600)))
        : Column(
            children: [
              _buildFilterChips(),
              Expanded(
                child: filteredOrders.isEmpty
                    ? Center(
                        child: Text(
                          'Tidak ada pesanan di kategori ini.',
                          style: TextStyle(color: Colors.grey.shade500),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(20.0),
                        itemCount: filteredOrders.length,
                        itemBuilder: (context, index) {
                          return _buildOrderCard(filteredOrders[index]);
                        },
                      ),
              ),
            ],
          ),
    );
  }

  Widget _buildFilterChips() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _filters.map((filter) {
            bool isSelected = _selectedFilter == filter;
            return Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: ChoiceChip(
                label: Text(
                  filter,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey.shade600,
                    fontWeight: isSelected ? FontWeight.normal : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
                selected: isSelected,
                showCheckmark: false,
                onSelected: (selected) {
                  setState(() {
                    _selectedFilter = filter;
                  });
                },
                backgroundColor: const Color(0xFFF3F4F6),
                selectedColor: const Color(0xFFB54504),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: isSelected ? const Color(0xFFB54504) : Colors.transparent,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final PemesananModel pesanan = order['pesanan_obj'];
    final bool isBelumDibayar = order['status_tab'] == 'Belum Dibayar';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: const BoxDecoration(
                    image: DecorationImage(
                      image: AssetImage('assets/image2.png'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order['title'],
                      style: GoogleFonts.montserrat(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF14141E),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(_getSportIcon(order['sportType']), size: 12, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Text(
                          order['sportType'],
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isBelumDibayar ? Icons.access_time : Icons.receipt_long,
                  color: Colors.grey.shade600,
                  size: 20,
                ),
              ),
            ],
          ),
          
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(color: Colors.grey.shade200, height: 1),
          ),

          // Date Row
          Row(
            children: [
              Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey.shade600),
              const SizedBox(width: 6),
              Text(
                order['date'],
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
            ],
          ),
          
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(color: Colors.grey.shade200, height: 1),
          ),

          // Footer Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Status',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    order['status_tab'],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isBelumDibayar ? const Color(0xFFB54504) : Colors.green.shade700,
                    ),
                  ),
                ],
              ),
              ElevatedButton(
                onPressed: () async {
                  if (isBelumDibayar) {
                    final pembayaran = order['pembayaran_obj'];
                    if (pembayaran != null) {
                      final String namaProvider = pembayaran.namaProvider ?? pembayaran.metodePembayaran.name;
                      final String transactionId = pesanan.kodeVerifikasi;
                      final String expiredAtStr = pesanan.expiredAt;
                      final double totalAmount = pesanan.totalBiaya;

                      if (namaProvider.contains('BCA') || namaProvider.contains('Bank Transfer BCA')) {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => BcaPaymentPage(
                              pesananId: pesanan.id!,
                              transactionId: transactionId,
                              totalAmount: totalAmount,
                              expiredAt: expiredAtStr,
                            ),
                          ),
                        );
                      } else {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => QrisPaymentPage(
                              pesananId: pesanan.id!,
                              transactionId: transactionId,
                              totalAmount: totalAmount,
                              expiredAt: expiredAtStr,
                            ),
                          ),
                        );
                      }
                    } else {
                      // ARAHKAN KE PAYMENT PAGE, BUKAN LANGSUNG KE QRIS/BCA
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PaymentPage(
                            pesananId: pesanan.id!,
                            totalHarga: pesanan.totalBiaya,
                            jenisOlahraga: pesanan.jenisOlahraga,
                            jadwal: order['jadwal_obj'], // Kirim data jadwal
                          ),
                        ),
                      );
                    }
                  } else {
                    await Navigator.push(
                      context,
                    MaterialPageRoute(
                      builder: (context) => DetailPemesananPage(
                        pesananId: pesanan.id!,
                        ),
                      ),
                    );
                  }
                  
                  // Refresh halaman ketika kembali dari halaman pembayaran / detail
                  if (mounted) {
                    setState(() {
                      _isLoading = true;
                    });
                    _loadDataRiwayat();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: isBelumDibayar ? const Color(0xFFB54504) : Colors.grey.shade700,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                ),
                child: Text(
                  isBelumDibayar ? 'Bayar' : 'Detail',
                  style: GoogleFonts.montserrat(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}