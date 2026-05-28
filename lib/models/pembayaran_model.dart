// ============================================================
//  FILE    : lib/models/pembayaran_model.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Model untuk tabel 'pembayaran' di Supabase.
//    Perubahan dari versi sqflite:
//    - id, pemesananId: int (BIGSERIAL Supabase)
//    - tanggalBayar, tanggalVerifikasi: timestamp ISO 8601 dari Supabase
// ============================================================

enum MetodePembayaran {
  eWallet, // QRIS, GoPay, Dana, ShopeePay
  bankTransfer, // Virtual Account berbagai bank
  kartuKredit, // Visa, Mastercard, JCB
}

extension MetodePembayaranExtension on MetodePembayaran {
  String toStringValue() {
    switch (this) {
      case MetodePembayaran.eWallet:
        return 'E-Wallet';
      case MetodePembayaran.bankTransfer:
        return 'Bank Transfer';
      case MetodePembayaran.kartuKredit:
        return 'Kartu Kredit';
    }
  }

  /// Icon emoji untuk ditampilkan di UI halaman Pembayaran.
  String get icon {
    switch (this) {
      case MetodePembayaran.eWallet:
        return '📱';
      case MetodePembayaran.bankTransfer:
        return '🏦';
      case MetodePembayaran.kartuKredit:
        return '💳';
    }
  }

  /// Deskripsi singkat provider yang didukung.
  String get deskripsiProvider {
    switch (this) {
      case MetodePembayaran.eWallet:
        return 'QRIS, GoPay, Dana, ShopeePay';
      case MetodePembayaran.bankTransfer:
        return 'Virtual Account';
      case MetodePembayaran.kartuKredit:
        return 'Visa, Mastercard, JCB';
    }
  }
}

MetodePembayaran metodePembayaranFromString(String value) {
  switch (value.toLowerCase().replaceAll(' ', '').replaceAll('-', '')) {
    case 'ewallet':
    case 'e-wallet':
      return MetodePembayaran.eWallet;
    case 'banktransfer':
    case 'bank transfer':
      return MetodePembayaran.bankTransfer;
    case 'kartukredit':
    case 'kartu kredit':
      return MetodePembayaran.kartuKredit;
    default:
      throw ArgumentError('Metode pembayaran tidak valid: $value');
  }
}

// ----------------------------------------------------------
// Enum status verifikasi pembayaran.
// ----------------------------------------------------------
enum StatusVerifikasi {
  menunggu, // Bukti bayar sudah diupload, belum dicek admin
  terverifikasi, // Admin sudah konfirmasi pembayaran valid
  ditolak, // Admin menolak (bukti tidak valid / kurang bayar)
}

extension StatusVerifikasiExtension on StatusVerifikasi {
  String toStringValue() {
    switch (this) {
      case StatusVerifikasi.menunggu:
        return 'Menunggu';
      case StatusVerifikasi.terverifikasi:
        return 'Terverifikasi';
      case StatusVerifikasi.ditolak:
        return 'Ditolak';
    }
  }
}

StatusVerifikasi statusVerifikasiFromString(String value) {
  switch (value.toLowerCase()) {
    case 'menunggu':
      return StatusVerifikasi.menunggu;
    case 'terverifikasi':
      return StatusVerifikasi.terverifikasi;
    case 'ditolak':
      return StatusVerifikasi.ditolak;
    default:
      throw ArgumentError('Status verifikasi tidak valid: $value');
  }
}

// ============================================================

class PembayaranModel {
  final int? id;
  final int pemesananId;
  final String idTransaksi;
  final MetodePembayaran metodePembayaran;
  final String? namaProvider;
  final double jumlahBayar;
  final String? pathBuktiBayar;
  final String tanggalBayar;
  final StatusVerifikasi statusVerifikasi;
  final String? tanggalVerifikasi;
  final String? catatanAdmin;

  const PembayaranModel({
    this.id,
    required this.pemesananId,
    required this.idTransaksi,
    required this.metodePembayaran,
    this.namaProvider,
    required this.jumlahBayar,
    this.pathBuktiBayar,
    required this.tanggalBayar,
    this.statusVerifikasi = StatusVerifikasi.menunggu,
    this.tanggalVerifikasi,
    this.catatanAdmin,
  });

  // ----------------------------------------------------------
  // GETTER TAMBAHAN
  // ----------------------------------------------------------

  bool get sudahUploadBukti => pathBuktiBayar != null;

  bool get sudahVerifikasi =>
      statusVerifikasi == StatusVerifikasi.terverifikasi;

  String get labelMetode {
    final icon = metodePembayaran.icon;
    final provider = namaProvider ?? metodePembayaran.toStringValue();
    return '$icon $provider';
  }

  // ----------------------------------------------------------
  // toMap()
  // Untuk dikirim ke Supabase.
  // ----------------------------------------------------------
  Map<String, dynamic> toMap() {
    return {
      'pemesanan_id': pemesananId,
      'id_transaksi': idTransaksi,
      'metode_pembayaran': metodePembayaran.toStringValue(),
      'nama_provider': namaProvider,
      'jumlah_bayar': jumlahBayar,
      'path_bukti_bayar': pathBuktiBayar,
      'tanggal_bayar': tanggalBayar,
      'status_verifikasi': statusVerifikasi.toStringValue(),
      'tanggal_verifikasi': tanggalVerifikasi,
      'catatan_admin': catatanAdmin,
    };
  }

  Map<String, dynamic> toMapWithId() {
    return {'id': id, ...toMap()};
  }

  // ----------------------------------------------------------
  // fromMap()
  // Menerima data dari Supabase JSON response.
  // Timestamp dari Supabase berformat ISO 8601.
  // ----------------------------------------------------------
  factory PembayaranModel.fromMap(Map<String, dynamic> map) {
    return PembayaranModel(
      id: map['id'] as int?,
      pemesananId: map['pemesanan_id'] as int,
      idTransaksi: map['id_transaksi'] as String,
      metodePembayaran: metodePembayaranFromString(
        map['metode_pembayaran'] as String,
      ),
      namaProvider: map['nama_provider'] as String?,
      jumlahBayar: (map['jumlah_bayar'] as num).toDouble(),
      pathBuktiBayar: map['path_bukti_bayar'] as String?,
      tanggalBayar: _parseTimestamp(map['tanggal_bayar']),
      statusVerifikasi: statusVerifikasiFromString(
        map['status_verifikasi'] as String,
      ),
      tanggalVerifikasi: map['tanggal_verifikasi'] != null
          ? _parseTimestamp(map['tanggal_verifikasi'])
          : null,
      catatanAdmin: map['catatan_admin'] as String?,
    );
  }

  /// Helper: normalisasi timestamp dari Supabase ke format string lokal.
  static String _parseTimestamp(dynamic value) {
    if (value == null) return DateTime.now().toLocal().toString().substring(0, 19);
    final str = value.toString();
    try {
      return DateTime.parse(str).toLocal().toString().substring(0, 19);
    } catch (_) {
      return str.length >= 19 ? str.substring(0, 19) : str;
    }
  }

  // ----------------------------------------------------------
  // copyWith()
  // ----------------------------------------------------------
  PembayaranModel copyWith({
    int? id,
    int? pemesananId,
    String? idTransaksi,
    MetodePembayaran? metodePembayaran,
    String? namaProvider,
    double? jumlahBayar,
    String? pathBuktiBayar,
    String? tanggalBayar,
    StatusVerifikasi? statusVerifikasi,
    String? tanggalVerifikasi,
    String? catatanAdmin,
  }) {
    return PembayaranModel(
      id: id ?? this.id,
      pemesananId: pemesananId ?? this.pemesananId,
      idTransaksi: idTransaksi ?? this.idTransaksi,
      metodePembayaran: metodePembayaran ?? this.metodePembayaran,
      namaProvider: namaProvider ?? this.namaProvider,
      jumlahBayar: jumlahBayar ?? this.jumlahBayar,
      pathBuktiBayar: pathBuktiBayar ?? this.pathBuktiBayar,
      tanggalBayar: tanggalBayar ?? this.tanggalBayar,
      statusVerifikasi: statusVerifikasi ?? this.statusVerifikasi,
      tanggalVerifikasi: tanggalVerifikasi ?? this.tanggalVerifikasi,
      catatanAdmin: catatanAdmin ?? this.catatanAdmin,
    );
  }

  @override
  String toString() {
    return 'PembayaranModel('
        'id: $id, '
        'idTransaksi: $idTransaksi, '
        'metode: ${metodePembayaran.toStringValue()}, '
        'jumlah: $jumlahBayar, '
        'status: ${statusVerifikasi.toStringValue()}'
        ')';
  }
}
