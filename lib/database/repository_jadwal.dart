import '../models/jadwal_model.dart';
import 'supabase_client.dart';

class RepositoryJadwal {
  // Singleton
  RepositoryJadwal._internal();
  static final RepositoryJadwal instance = RepositoryJadwal._internal();

  // ----------------------------------------------------------
  // CREATE – Membuat slot jadwal baru
  // ----------------------------------------------------------

  /// Membuat SATU slot jadwal baru.
  /// Mengembalikan id slot yang baru dibuat.
  Future<int> insertJadwal(JadwalModel jadwal) async {
    final response = await supabaseClient
        .from(SupabaseTables.jadwal)
        .insert(jadwal.toMap())
        .select('id')
        .single();

    return (response as Map<String, dynamic>)['id'] as int;
  }

  /// Membuat BANYAK slot jadwal sekaligus (batch insert).
  Future<void> insertBatchJadwal(List<JadwalModel> jadwalList) async {
    final data = jadwalList.map((j) => j.toMap()).toList();
    // upsert dengan ignoreDuplicates untuk menghindari error UNIQUE constraint
    await supabaseClient
        .from(SupabaseTables.jadwal)
        .upsert(data, onConflict: 'lapangan_id,tanggal');
  }

  /// Generate jadwal harian untuk satu lapangan pada satu tanggal.
  Future<void> generateJadwalHarian({
    required int lapanganId,
    required String tanggal,
  }) async {
    final slot = JadwalModel(
      lapanganId: lapanganId,
      tanggal: tanggal,
      status: StatusJadwal.tersedia,
    );
    await insertBatchJadwal([slot]);
  }

  /// Generate jadwal untuk beberapa tanggal sekaligus.
  Future<void> generateJadwalBulk({
    required int lapanganId,
    required List<String> tanggalList,
  }) async {
    final slots = tanggalList
        .map(
          (tanggal) => JadwalModel(
            lapanganId: lapanganId,
            tanggal: tanggal,
            status: StatusJadwal.tersedia,
          ),
        )
        .toList();
    await insertBatchJadwal(slots);
  }

  // ----------------------------------------------------------
  // READ – Mengambil data jadwal
  // ----------------------------------------------------------

  /// Mengambil semua slot jadwal milik lapangan pada tanggal tertentu.
  Future<List<JadwalModel>> getJadwalByLapanganAndTanggal({
    required int lapanganId,
    required String tanggal,
  }) async {
    final response = await supabaseClient
        .from(SupabaseTables.jadwal)
        .select()
        .eq('lapangan_id', lapanganId)
        .eq('tanggal', tanggal);

    return (response as List)
        .map((row) => JadwalModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Mengambil HANYA slot yang statusnya 'Tersedia'.
  Future<List<JadwalModel>> getSlotTersedia({
    required int lapanganId,
    required String tanggal,
  }) async {
    final response = await supabaseClient
        .from(SupabaseTables.jadwal)
        .select()
        .eq('lapangan_id', lapanganId)
        .eq('tanggal', tanggal)
        .eq('status', StatusJadwal.tersedia.toStringValue());

    return (response as List)
        .map((row) => JadwalModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Mencari satu slot berdasarkan id-nya.
  Future<JadwalModel?> getJadwalById(int id) async {
    final response = await supabaseClient
        .from(SupabaseTables.jadwal)
        .select()
        .eq('id', id)
        .maybeSingle();

    if (response == null) return null;
    return JadwalModel.fromMap(response as Map<String, dynamic>);
  }

  /// Mencari slot spesifik berdasarkan lapangan + tanggal (kombinasi UNIQUE).
  Future<JadwalModel?> getJadwalByDetail({
    required int lapanganId,
    required String tanggal,
  }) async {
    final response = await supabaseClient
        .from(SupabaseTables.jadwal)
        .select()
        .eq('lapangan_id', lapanganId)
        .eq('tanggal', tanggal)
        .maybeSingle();

    if (response == null) return null;
    return JadwalModel.fromMap(response as Map<String, dynamic>);
  }

  /// Mengambil ringkasan status jadwal untuk SATU BULAN penuh.
  /// Mengembalikan Map<'YYYY-MM-DD', 'Tersedia'|'Terpesan'|'Tutup'>
  Future<Map<String, String>> getRingkasanBulanan({
    required int lapanganId,
    required String tahunBulan, // format: 'YYYY-MM'
  }) async {
    final parts = tahunBulan.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final lastDay = DateTime(year, month + 1, 0).day;
    final lastDayStr = lastDay.toString().padLeft(2, '0');

    final response = await supabaseClient
        .from(SupabaseTables.jadwal)
        .select('tanggal, status')
        .eq('lapangan_id', lapanganId)
        .gte('tanggal', '$tahunBulan-01')
        .lte('tanggal', '$tahunBulan-$lastDayStr')
        .order('tanggal', ascending: true);

    final Map<String, String> ringkasan = {};

    for (final row in response as List) {
      String tanggal = row['tanggal'] as String;
      // Truncate to just YYYY-MM-DD in case Supabase returns a timestamp format
      if (tanggal.length > 10) {
        tanggal = tanggal.substring(0, 10);
      }
      final status = row['status'] as String;

      // Prioritas: Tersedia > Terpesan > Tutup
      if (!ringkasan.containsKey(tanggal) ||
          (status == 'Tersedia' && ringkasan[tanggal] != 'Tersedia')) {
        ringkasan[tanggal] = status;
      }
    }

    return ringkasan;
  }

  /// Mengambil semua slot berstatus 'Tersedia' mulai hari ini.
  Future<List<JadwalModel>> getAllSlotTersedia(int lapanganId) async {
    final today = DateTime.now();
    final todayStr =
        '${today.year}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';

    final response = await supabaseClient
        .from(SupabaseTables.jadwal)
        .select()
        .eq('lapangan_id', lapanganId)
        .eq('status', StatusJadwal.tersedia.toStringValue())
        .gte('tanggal', todayStr)
        .order('tanggal', ascending: true);

    return (response as List)
        .map((row) => JadwalModel.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  // ----------------------------------------------------------
  // PENGECEKAN KETERSEDIAAN
  // ----------------------------------------------------------

  /// Mengecek apakah slot masih TERSEDIA.
  Future<bool> isSlotTersedia(int jadwalId) async {
    final jadwal = await getJadwalById(jadwalId);
    if (jadwal == null) return false;
    return jadwal.status == StatusJadwal.tersedia;
  }

  /// Mengecek ketersediaan berdasarkan detail slot.
  Future<bool> isSlotTersediaByDetail({
    required int lapanganId,
    required String tanggal,
  }) async {
    final jadwal = await getJadwalByDetail(
      lapanganId: lapanganId,
      tanggal: tanggal,
    );
    if (jadwal == null) return false;
    return jadwal.status == StatusJadwal.tersedia;
  }

  // ----------------------------------------------------------
  // UPDATE – Mengubah status slot
  // ----------------------------------------------------------

  /// Mengubah status satu slot jadwal.
  /// Dipanggil saat booking dikonfirmasi (Tersedia → Terpesan)
  /// atau saat booking dibatalkan (Terpesan → Tersedia).
  Future<void> updateStatusJadwal(int jadwalId, StatusJadwal statusBaru) async {
    await supabaseClient
        .from(SupabaseTables.jadwal)
        .update({'status': statusBaru.toStringValue()})
        .eq('id', jadwalId);
  }

  /// Menutup semua slot 'Tersedia' pada tanggal tertentu.
  Future<void> tutupSemuaSlot({
    required int lapanganId,
    required String tanggal,
  }) async {
    await supabaseClient
        .from(SupabaseTables.jadwal)
        .update({'status': StatusJadwal.tutup.toStringValue()})
        .eq('lapangan_id', lapanganId)
        .eq('tanggal', tanggal)
        .eq('status', StatusJadwal.tersedia.toStringValue());
  }

  /// Membuka kembali semua slot 'Tutup'.
  Future<void> bukaSemuaSlot({
    required int lapanganId,
    required String tanggal,
  }) async {
    await supabaseClient
        .from(SupabaseTables.jadwal)
        .update({'status': StatusJadwal.tersedia.toStringValue()})
        .eq('lapangan_id', lapanganId)
        .eq('tanggal', tanggal)
        .eq('status', StatusJadwal.tutup.toStringValue());
  }

  // ----------------------------------------------------------
  // DELETE – Menghapus jadwal
  // ----------------------------------------------------------

  /// Menghapus satu slot jadwal.
  /// ⚠️ Tidak bisa hapus slot yang sudah dipesan (FK constraint).
  Future<void> deleteJadwal(int id) async {
    await supabaseClient.from(SupabaseTables.jadwal).delete().eq('id', id);
  }
}
