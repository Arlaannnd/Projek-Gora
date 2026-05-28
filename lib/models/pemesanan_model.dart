// ============================================================
//  FILE    : lib/models/pemesanan_model.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Model untuk tabel 'pemesanan' di Supabase.
//    Perubahan dari versi sqflite:
//    - userId: String (UUID dari Supabase Auth, bukan int)
//    - id: int (BIGSERIAL Supabase)
//    - createdAt / expiredAt: bisa berupa ISO string dari Supabase
// ============================================================

enum StatusPemesanan {
  menunggu, // Booking baru, belum dikonfirmasi admin
  dikonfirmasi, // Admin sudah verifikasi + pembayaran valid
  dibatalkan, // Dibatalkan oleh user atau admin
}

extension StatusPemesananExtension on StatusPemesanan {
  String toStringValue() {
    switch (this) {
      case StatusPemesanan.menunggu:
        return 'Menunggu';
      case StatusPemesanan.dikonfirmasi:
        return 'Dikonfirmasi';
      case StatusPemesanan.dibatalkan:
        return 'Dibatalkan';
    }
  }

  /// Label + warna untuk badge status di halaman History.
  String get labelBadge {
    switch (this) {
      case StatusPemesanan.menunggu:
        return '🟡 Menunggu Konfirmasi';
      case StatusPemesanan.dikonfirmasi:
        return '🟢 Dikonfirmasi';
      case StatusPemesanan.dibatalkan:
        return '🔴 Dibatalkan';
    }
  }

  /// Apakah pesanan masih aktif (bukan dibatalkan)?
  bool get isAktif => this != StatusPemesanan.dibatalkan;
}

StatusPemesanan statusPemesananFromString(String value) {
  switch (value.toLowerCase()) {
    case 'menunggu':
      return StatusPemesanan.menunggu;
    case 'dikonfirmasi':
      return StatusPemesanan.dikonfirmasi;
    case 'dibatalkan':
      return StatusPemesanan.dibatalkan;
    default:
      throw ArgumentError('Status pemesanan tidak valid: $value');
  }
}

// ============================================================

class PemesananModel {
  // ----------------------------------------------------------
  // PROPERTI
  // ----------------------------------------------------------

  /// Primary key – BIGSERIAL dari Supabase.
  final int? id;

  /// Foreign key ke auth.users — UUID String (bukan int).
  final String userId;

  /// Foreign key ke tabel 'jadwal'.
  final int jadwalId;

  /// Kode unik pemesanan yang ditampilkan di History dan
  /// berfungsi sebagai tiket masuk GOR.
  final String kodeVerifikasi;

  /// Nama lengkap pemesan.
  final String namaPemesan;

  /// Email pemesan.
  final String emailPemesan;

  /// Nomor telepon pemesan.
  final String nomorTeleponPemesan;

  /// Jenis olahraga yang dipesan.
  final String jenisOlahraga;

  /// Total biaya yang harus dibayarkan.
  final double totalBiaya;

  /// Catatan / permintaan khusus. Opsional.
  final String? catatan;

  /// Status terkini pemesanan ini.
  final StatusPemesanan status;

  /// Timestamp kapan pemesanan dibuat (ISO 8601 string).
  final String createdAt;

  /// Timestamp kapan status terakhir diperbarui. Opsional.
  final String? updatedAt;

  /// Timestamp kedaluwarsa pemesanan.
  final String expiredAt;

  // ----------------------------------------------------------
  // CONSTRUCTOR
  // ----------------------------------------------------------
  const PemesananModel({
    this.id,
    required this.userId,
    required this.jadwalId,
    required this.kodeVerifikasi,
    required this.namaPemesan,
    required this.emailPemesan,
    required this.nomorTeleponPemesan,
    required this.jenisOlahraga,
    required this.totalBiaya,
    this.catatan,
    this.status = StatusPemesanan.menunggu,
    required this.createdAt,
    this.updatedAt,
    required this.expiredAt,
  });

  // ----------------------------------------------------------
  // GETTER TAMBAHAN
  // ----------------------------------------------------------

  bool get sudahDikonfirmasi => status == StatusPemesanan.dikonfirmasi;

  String get labelTombolHistory {
    return sudahDikonfirmasi ? 'Ulas' : 'Detail';
  }

  // ----------------------------------------------------------
  // toMap()
  // Untuk dikirim ke Supabase.
  // user_id bertipe String (UUID).
  // ----------------------------------------------------------
  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'jadwal_id': jadwalId,
      'kode_verifikasi': kodeVerifikasi,
      'nama_pemesan': namaPemesan,
      'email_pemesan': emailPemesan,
      'nomor_telepon_pemesan': nomorTeleponPemesan,
      'jenis_olahraga': jenisOlahraga,
      'total_biaya': totalBiaya,
      'catatan': catatan,
      'status': status.toStringValue(),
      'created_at': createdAt,
      'updated_at': updatedAt,
      'expired_at': expiredAt,
    };
  }

  Map<String, dynamic> toMapWithId() {
    return {'id': id, ...toMap()};
  }

  // ----------------------------------------------------------
  // fromMap()
  // Menerima data dari Supabase JSON response.
  // user_id dari Supabase berupa UUID String.
  // Supabase mengembalikan timestamp sebagai ISO 8601 string.
  // ----------------------------------------------------------
  factory PemesananModel.fromMap(Map<String, dynamic> map) {
    return PemesananModel(
      id: map['id'] as int?,
      userId: map['user_id'] as String,
      jadwalId: map['jadwal_id'] as int,
      kodeVerifikasi: map['kode_verifikasi'] as String,
      namaPemesan: map['nama_pemesan'] as String,
      emailPemesan: map['email_pemesan'] as String,
      nomorTeleponPemesan: map['nomor_telepon_pemesan'] as String,
      jenisOlahraga: map['jenis_olahraga'] as String,
      totalBiaya: (map['total_biaya'] as num).toDouble(),
      catatan: map['catatan'] as String?,
      status: statusPemesananFromString(map['status'] as String),
      // Supabase mengembalikan timestamp dalam format ISO 8601
      // Ambil 19 karakter pertama untuk format 'YYYY-MM-DD HH:MM:SS'
      createdAt: _parseTimestamp(map['created_at']),
      updatedAt: map['updated_at'] != null ? _parseTimestamp(map['updated_at']) : null,
      expiredAt: _parseTimestamp(map['expired_at']),
    );
  }

  /// Helper: normalisasi timestamp dari Supabase ke format string lokal.
  static String _parseTimestamp(dynamic value) {
    if (value == null) return DateTime.now().toLocal().toString().substring(0, 19);
    final str = value.toString();
    // ISO 8601 dari Supabase: '2026-11-28T10:30:00.000+07:00'
    // Konversi ke DateTime lalu ambil representasi lokal
    try {
      return DateTime.parse(str).toLocal().toString().substring(0, 19);
    } catch (_) {
      return str.length >= 19 ? str.substring(0, 19) : str;
    }
  }

  // ----------------------------------------------------------
  // copyWith()
  // ----------------------------------------------------------
  PemesananModel copyWith({
    int? id,
    String? userId,
    int? jadwalId,
    String? kodeVerifikasi,
    String? namaPemesan,
    String? emailPemesan,
    String? nomorTeleponPemesan,
    String? jenisOlahraga,
    double? totalBiaya,
    String? catatan,
    StatusPemesanan? status,
    String? createdAt,
    String? updatedAt,
    String? expiredAt,
  }) {
    return PemesananModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      jadwalId: jadwalId ?? this.jadwalId,
      kodeVerifikasi: kodeVerifikasi ?? this.kodeVerifikasi,
      namaPemesan: namaPemesan ?? this.namaPemesan,
      emailPemesan: emailPemesan ?? this.emailPemesan,
      nomorTeleponPemesan: nomorTeleponPemesan ?? this.nomorTeleponPemesan,
      jenisOlahraga: jenisOlahraga ?? this.jenisOlahraga,
      totalBiaya: totalBiaya ?? this.totalBiaya,
      catatan: catatan ?? this.catatan,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      expiredAt: expiredAt ?? this.expiredAt,
    );
  }

  @override
  String toString() {
    return 'PemesananModel('
        'id: $id, '
        'kode: $kodeVerifikasi, '
        'pemesan: $namaPemesan, '
        'olahraga: $jenisOlahraga, '
        'status: ${status.toStringValue()}'
        ')';
  }
}
