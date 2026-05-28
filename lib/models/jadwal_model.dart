enum StatusJadwal {
  tersedia, // Slot kosong, bisa dipesan
  terpesan, // Sudah ada yang booking
  tutup, // Libur / maintenance / jam operasional habis
}

extension StatusJadwalExtension on StatusJadwal {
  /// String untuk disimpan di SQLite.
  String toStringValue() {
    switch (this) {
      case StatusJadwal.tersedia:
        return 'Tersedia';
      case StatusJadwal.terpesan:
        return 'Terpesan';
      case StatusJadwal.tutup:
        return 'Tutup';
    }
  }

  /// Emoji/label warna untuk ditampilkan di UI kalender.
  /// Sesuai mockup proposal: hijau, merah, abu-abu.
  String get labelWarna {
    switch (this) {
      case StatusJadwal.tersedia:
        return '🟢 Tersedia';
      case StatusJadwal.terpesan:
        return '🔴 Terpesan';
      case StatusJadwal.tutup:
        return '⚫ Tutup';
    }
  }

  bool get bisaDipesan => this == StatusJadwal.tersedia;
}

StatusJadwal statusJadwalFromString(String value) {
  switch (value.toLowerCase()) {
    case 'tersedia':
      return StatusJadwal.tersedia;
    case 'terpesan':
      return StatusJadwal.terpesan;
    case 'tutup':
      return StatusJadwal.tutup;
    default:
      throw ArgumentError('Status jadwal tidak valid: $value');
  }
}

// ============================================================

class JadwalModel {
  // ----------------------------------------------------------
  // PROPERTI
  // ----------------------------------------------------------

  /// Primary key – AUTOINCREMENT dari SQLite.
  final int? id;

  /// Foreign key ke tabel 'lapangan'.
  /// Menghubungkan jadwal ini ke lapangan mana.
  final int lapanganId;

  /// Tanggal jadwal. Format: 'YYYY-MM-DD'.
  /// Contoh: '2026-11-28' (Sabtu 28 November 2026).
  final String tanggal;

  /// Status ketersediaan slot ini.
  final StatusJadwal status;

  // ----------------------------------------------------------
  // CONSTRUCTOR
  // ----------------------------------------------------------
  const JadwalModel({
    this.id,
    required this.lapanganId,
    required this.tanggal,
    this.status = StatusJadwal.tersedia, // default: tersedia
  });

  // ----------------------------------------------------------
  // GETTER TAMBAHAN
  // ----------------------------------------------------------

  /// Mengembalikan teks 'Sewa 1 Hari Full'
  String get rentangJam {
    return 'Sewa 1 Hari Full';
  }

  /// Shortcut cek apakah slot bisa dipesan.
  bool get bisaDipesan => status.bisaDipesan;

  // ----------------------------------------------------------
  // toMap()
  // ----------------------------------------------------------
  Map<String, dynamic> toMap() {
    return {
      'lapangan_id': lapanganId,
      'tanggal': tanggal,
      'status': status.toStringValue(),
    };
  }

  Map<String, dynamic> toMapWithId() {
    return {'id': id, ...toMap()};
  }

  // ----------------------------------------------------------
  // fromMap()
  // ----------------------------------------------------------
  factory JadwalModel.fromMap(Map<String, dynamic> map) {
    return JadwalModel(
      id: map['id'] as int?,
      lapanganId: map['lapangan_id'] as int,
      tanggal: (map['tanggal'] as String).length > 10
          ? (map['tanggal'] as String).substring(0, 10)
          : map['tanggal'] as String,
      status: statusJadwalFromString(map['status'] as String),
    );
  }

  // ----------------------------------------------------------
  // copyWith()
  // ----------------------------------------------------------
  JadwalModel copyWith({
    int? id,
    int? lapanganId,
    String? tanggal,
    StatusJadwal? status,
  }) {
    return JadwalModel(
      id: id ?? this.id,
      lapanganId: lapanganId ?? this.lapanganId,
      tanggal: tanggal ?? this.tanggal,
      status: status ?? this.status,
    );
  }

  @override
  String toString() {
    return 'JadwalModel('
        'id: $id, '
        'lapanganId: $lapanganId, '
        'tanggal: $tanggal, '
        'status: ${status.toStringValue()}'
        ')';
  }
}
