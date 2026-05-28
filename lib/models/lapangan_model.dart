// ============================================================
//  FILE    : lib/models/lapangan_model.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Model untuk tabel 'lapangan' di Supabase.
//    Perubahan dari versi sqflite:
//    - is_aktif: bool native PostgreSQL (bukan int 0/1)
//    - id: int (BIGSERIAL di Supabase, tetap kompatibel)
// ============================================================

enum JenisOlahraga { basketball, badminton, futsal, tennis, voli, yoga }

// Extension untuk mengubah enum ↔ String yang disimpan di DB.
extension JenisOlahragaExtension on JenisOlahraga {
  /// Mengubah enum menjadi String untuk disimpan di Supabase.
  /// Contoh: JenisOlahraga.futsal.toStringValue() → 'Futsal'
  String toStringValue() {
    switch (this) {
      case JenisOlahraga.basketball:
        return 'Basketball';
      case JenisOlahraga.badminton:
        return 'Badminton';
      case JenisOlahraga.futsal:
        return 'Futsal';
      case JenisOlahraga.tennis:
        return 'Tennis';
      case JenisOlahraga.voli:
        return 'Voli';
      case JenisOlahraga.yoga:
        return 'Yoga';
    }
  }
}

/// Mengubah String dari Supabase kembali menjadi enum JenisOlahraga.
JenisOlahraga jenisOlahragaFromString(String value) {
  switch (value.toLowerCase()) {
    case 'basketball':
      return JenisOlahraga.basketball;
    case 'badminton':
      return JenisOlahraga.badminton;
    case 'futsal':
      return JenisOlahraga.futsal;
    case 'tennis':
      return JenisOlahraga.tennis;
    case 'voli':
      return JenisOlahraga.voli;
    case 'yoga':
      return JenisOlahraga.yoga;
    default:
      throw ArgumentError('Jenis olahraga tidak valid: $value');
  }
}

// ============================================================

class LapanganModel {
  final int? id;
  final String namaLapangan;
  final JenisOlahraga jenisOlahraga;
  final String fasilitas;
  final double hargaPerHari;
  final double hargaWeekend;
  final double biayaLayanan;
  final int kapasitas;
  final String lokasi;
  final bool isAktif;

  // ----------------------------------------------------------
  // CONSTRUCTOR
  // ----------------------------------------------------------
  const LapanganModel({
    this.id,
    required this.namaLapangan,
    required this.jenisOlahraga,
    required this.fasilitas,
    required this.hargaPerHari,
    required this.hargaWeekend,
    required this.biayaLayanan,
    required this.kapasitas,
    required this.lokasi,
    this.isAktif = true,
  });

  // ----------------------------------------------------------
  // GETTER TAMBAHAN
  // ----------------------------------------------------------

  /// Total biaya yang dibayarkan pengguna (harga + layanan).
  double get totalBiaya => hargaPerHari + biayaLayanan;

  /// Nama jenis olahraga dalam bentuk String yang rapi.
  String get jenisOlahragaString => jenisOlahraga.toStringValue();

  // ----------------------------------------------------------
  // toMap()
  // Untuk dikirim ke Supabase — is_aktif langsung bool
  // karena PostgreSQL mendukung tipe BOOLEAN natively.
  // ----------------------------------------------------------
  Map<String, dynamic> toMap() {
    return {
      'nama_lapangan': namaLapangan,
      'jenis_olahraga': jenisOlahraga.toStringValue(),
      'fasilitas': fasilitas,
      'harga_per_hari': hargaPerHari,
      'harga_weekend': hargaWeekend,
      'biaya_layanan': biayaLayanan,
      'kapasitas': kapasitas,
      'lokasi': lokasi,
      // PostgreSQL punya tipe BOOLEAN native — tidak perlu konversi int
      'is_aktif': isAktif,
    };
  }

  Map<String, dynamic> toMapWithId() {
    return {'id': id, ...toMap()};
  }

  // ----------------------------------------------------------
  // fromMap()
  // Menerima data dari Supabase JSON response.
  // is_aktif dari Supabase sudah berupa bool native.
  // ----------------------------------------------------------
  factory LapanganModel.fromMap(Map<String, dynamic> map) {
    return LapanganModel(
      id: map['id'] as int?,
      namaLapangan: map['nama_lapangan'] as String,
      jenisOlahraga: jenisOlahragaFromString(map['jenis_olahraga'] as String),
      fasilitas: map['fasilitas'] as String,
      hargaPerHari: (map['harga_per_hari'] as num).toDouble(),
      hargaWeekend: (map['harga_weekend'] ?? map['harga_per_hari'] as num).toDouble(),
      biayaLayanan: (map['biaya_layanan'] as num).toDouble(),
      kapasitas: map['kapasitas'] as int,
      lokasi: map['lokasi'] as String,
      // Supabase mengembalikan bool langsung untuk kolom BOOLEAN
      isAktif: map['is_aktif'] as bool? ?? true,
    );
  }

  // ----------------------------------------------------------
  // copyWith()
  // ----------------------------------------------------------
  LapanganModel copyWith({
    int? id,
    String? namaLapangan,
    JenisOlahraga? jenisOlahraga,
    String? fasilitas,
    double? hargaPerHari,
    double? hargaWeekend,
    double? biayaLayanan,
    int? kapasitas,
    String? lokasi,
    bool? isAktif,
  }) {
    return LapanganModel(
      id: id ?? this.id,
      namaLapangan: namaLapangan ?? this.namaLapangan,
      jenisOlahraga: jenisOlahraga ?? this.jenisOlahraga,
      fasilitas: fasilitas ?? this.fasilitas,
      hargaPerHari: hargaPerHari ?? this.hargaPerHari,
      hargaWeekend: hargaWeekend ?? this.hargaWeekend,
      biayaLayanan: biayaLayanan ?? this.biayaLayanan,
      kapasitas: kapasitas ?? this.kapasitas,
      lokasi: lokasi ?? this.lokasi,
      isAktif: isAktif ?? this.isAktif,
    );
  }

  @override
  String toString() {
    return 'LapanganModel('
        'id: $id, '
        'namaLapangan: $namaLapangan, '
        'jenisOlahraga: $jenisOlahragaString, '
        'hargaPerHari: $hargaPerHari'
        ')';
  }
}
