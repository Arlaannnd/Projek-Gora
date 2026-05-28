// ============================================================
//  FILE    : lib/models/user_model.dart
//  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
//  DESKRIPSI:
//    Model untuk data profil pengguna yang disimpan di
//    tabel 'profiles' Supabase (linked ke auth.users).
//    id bertipe String (UUID) sesuai format Supabase Auth.
// ============================================================

class UserModel {
  /// UUID dari Supabase Auth — bisa null sebelum register selesai.
  final String? id;
  final String namaLengkap;
  final String email;
  final String nomorTelepon;

  /// Password tidak disimpan di model setelah migrasi ke Supabase Auth.
  /// Field ini dipertahankan hanya untuk kompatibilitas form UI (tidak disimpan ke DB).
  final String password;
  final String? fotoProfil;
  final String createdAt;

  // ----------------------------------------------------------
  // CONSTRUCTOR
  // ----------------------------------------------------------
  const UserModel({
    this.id,
    required this.namaLengkap,
    required this.email,
    required this.nomorTelepon,
    this.password = '',
    this.fotoProfil,
    required this.createdAt,
  });

  // ----------------------------------------------------------
  // toMap()
  // Mengubah objek UserModel menjadi Map untuk dikirim ke Supabase.
  // Hanya menyertakan kolom yang ada di tabel 'profiles'.
  // ----------------------------------------------------------
  Map<String, dynamic> toMap() {
    return {
      'nama_lengkap': namaLengkap,
      'nomor_telepon': nomorTelepon,
      'foto_profil': fotoProfil,
      'created_at': createdAt,
    };
  }

  /// Versi toMap() yang menyertakan 'id' (UUID).
  /// Digunakan saat INSERT ke tabel profiles.
  Map<String, dynamic> toMapWithId() {
    return {
      'id': id,
      ...toMap(),
    };
  }

  // ----------------------------------------------------------
  // fromMap() – dari data tabel 'profiles' Supabase
  // ----------------------------------------------------------
  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as String?,
      namaLengkap: map['nama_lengkap'] as String? ?? '',
      email: map['email'] as String? ?? '',
      nomorTelepon: map['nomor_telepon'] as String? ?? '',
      fotoProfil: map['foto_profil'] as String?,
      createdAt: (map['created_at'] as String?) ?? DateTime.now().toIso8601String(),
    );
  }

  /// Factory constructor dari data Supabase profile + email dari auth.
  /// Dipakai saat login berhasil: gabungkan data auth user dan profiles tabel.
  factory UserModel.fromSupabase({
    required String id,
    required String email,
    required Map<String, dynamic> profileData,
  }) {
    return UserModel(
      id: id,
      email: email,
      namaLengkap: profileData['nama_lengkap'] as String? ?? '',
      nomorTelepon: profileData['nomor_telepon'] as String? ?? '',
      fotoProfil: profileData['foto_profil'] as String?,
      createdAt: (profileData['created_at'] as String?) ?? DateTime.now().toIso8601String(),
    );
  }

  // ----------------------------------------------------------
  // copyWith()
  // ----------------------------------------------------------
  UserModel copyWith({
    String? id,
    String? namaLengkap,
    String? email,
    String? nomorTelepon,
    String? password,
    String? fotoProfil,
    String? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      namaLengkap: namaLengkap ?? this.namaLengkap,
      email: email ?? this.email,
      nomorTelepon: nomorTelepon ?? this.nomorTelepon,
      password: password ?? this.password,
      fotoProfil: fotoProfil ?? this.fotoProfil,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  // ----------------------------------------------------------
  // toString() – untuk debugging
  // ----------------------------------------------------------
  @override
  String toString() {
    return 'UserModel('
        'id: $id, '
        'namaLengkap: $namaLengkap, '
        'email: $email, '
        'nomorTelepon: $nomorTelepon'
        ')';
  }
}
