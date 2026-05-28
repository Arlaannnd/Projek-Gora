-- ============================================================
--  FILE    : supabase_setup.sql
--  PROJECT : GORA – Aplikasi Pemesanan Lapangan Olahraga
--  CARA PAKAI:
--    1. Buka Supabase Dashboard → https://supabase.com/dashboard
--    2. Pilih project Anda
--    3. Buka menu "SQL Editor"
--    4. Copy-paste seluruh isi file ini ke editor
--    5. Klik "Run" untuk mengeksekusi
-- ============================================================


-- ============================================================
-- DROP TABEL LAMA JIKA ADA (Mencegah error tipe data)
-- ============================================================
DROP TABLE IF EXISTS public.pembayaran CASCADE;
DROP TABLE IF EXISTS public.pemesanan CASCADE;
DROP TABLE IF EXISTS public.jadwal CASCADE;
DROP TABLE IF EXISTS public.lapangan CASCADE;
DROP TABLE IF EXISTS public.profiles CASCADE;

-- ============================================================
-- TABEL 1: profiles
-- Menyimpan data tambahan user yang tidak ada di auth.users
-- (Supabase Auth hanya menyimpan email, password, metadata dasar)
-- id di tabel ini = UUID dari auth.users (foreign key)
-- ============================================================
CREATE TABLE IF NOT EXISTS public.profiles (
  id             UUID        PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  nama_lengkap   TEXT        NOT NULL,
  nomor_telepon  TEXT        NOT NULL,
  foto_profil    TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Row Level Security: user hanya bisa akses data profil miliknya sendiri
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own profile"
  ON public.profiles FOR SELECT
  USING (auth.uid() = id);

CREATE POLICY "Users can insert own profile"
  ON public.profiles FOR INSERT
  WITH CHECK (auth.uid() = id);

CREATE POLICY "Users can update own profile"
  ON public.profiles FOR UPDATE
  USING (auth.uid() = id);


-- ============================================================
-- TABEL 2: lapangan
-- Menyimpan info lapangan GOR (nama, jenis, harga, fasilitas).
-- ============================================================
CREATE TABLE IF NOT EXISTS public.lapangan (
  id              BIGSERIAL   PRIMARY KEY,
  nama_lapangan   TEXT        NOT NULL,
  jenis_olahraga  TEXT        NOT NULL,
  fasilitas       TEXT        NOT NULL,
  harga_per_hari  NUMERIC     NOT NULL,
  harga_weekend   NUMERIC     NOT NULL DEFAULT 1500000,
  biaya_layanan   NUMERIC     NOT NULL DEFAULT 250000,
  kapasitas       INTEGER     NOT NULL DEFAULT 20,
  lokasi          TEXT        NOT NULL,
  is_aktif        BOOLEAN     NOT NULL DEFAULT TRUE
);

ALTER TABLE public.lapangan ENABLE ROW LEVEL SECURITY;

-- Semua orang (termasuk yang belum login) bisa lihat data lapangan
CREATE POLICY "Anyone can view lapangan"
  ON public.lapangan FOR SELECT
  USING (TRUE);


-- ============================================================
-- TABEL 3: jadwal
-- Menyimpan slot waktu per lapangan per tanggal.
-- ============================================================
CREATE TABLE IF NOT EXISTS public.jadwal (
  id           BIGSERIAL   PRIMARY KEY,
  lapangan_id  BIGINT      NOT NULL REFERENCES public.lapangan(id) ON DELETE CASCADE,
  tanggal      DATE        NOT NULL,
  status       TEXT        NOT NULL DEFAULT 'Tersedia',
  UNIQUE (lapangan_id, tanggal)
);

ALTER TABLE public.jadwal ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can view jadwal"
  ON public.jadwal FOR SELECT
  USING (TRUE);

CREATE POLICY "Authenticated users can update jadwal"
  ON public.jadwal FOR UPDATE
  USING (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can insert jadwal"
  ON public.jadwal FOR INSERT
  WITH CHECK (auth.role() = 'authenticated');


-- ============================================================
-- TABEL 4: pemesanan
-- Inti aplikasi. Menghubungkan users ↔ jadwal.
-- user_id adalah UUID dari auth.users (bukan integer).
-- ============================================================
CREATE TABLE IF NOT EXISTS public.pemesanan (
  id                      BIGSERIAL   PRIMARY KEY,
  user_id                 UUID        NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  jadwal_id               BIGINT      NOT NULL UNIQUE REFERENCES public.jadwal(id) ON DELETE RESTRICT,
  kode_verifikasi         TEXT        NOT NULL UNIQUE,
  nama_pemesan            TEXT        NOT NULL,
  email_pemesan           TEXT        NOT NULL,
  nomor_telepon_pemesan   TEXT        NOT NULL,
  jenis_olahraga          TEXT        NOT NULL,
  total_biaya             NUMERIC     NOT NULL,
  catatan                 TEXT,
  status                  TEXT        NOT NULL DEFAULT 'Menunggu',
  created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at              TIMESTAMPTZ,
  expired_at              TIMESTAMPTZ
);

ALTER TABLE public.pemesanan ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own pemesanan"
  ON public.pemesanan FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Authenticated users can insert pemesanan"
  ON public.pemesanan FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own pemesanan"
  ON public.pemesanan FOR UPDATE
  USING (auth.uid() = user_id);


-- ============================================================
-- TABEL 5: pembayaran
-- Mencatat transaksi pembayaran. Relasi 1-to-1 dengan pemesanan.
-- ============================================================
CREATE TABLE IF NOT EXISTS public.pembayaran (
  id                  BIGSERIAL   PRIMARY KEY,
  pemesanan_id        BIGINT      NOT NULL UNIQUE REFERENCES public.pemesanan(id) ON DELETE CASCADE,
  id_transaksi        TEXT        NOT NULL UNIQUE,
  metode_pembayaran   TEXT        NOT NULL,
  nama_provider       TEXT,
  jumlah_bayar        NUMERIC     NOT NULL,
  path_bukti_bayar    TEXT,
  tanggal_bayar       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  status_verifikasi   TEXT        NOT NULL DEFAULT 'Menunggu',
  tanggal_verifikasi  TIMESTAMPTZ,
  catatan_admin       TEXT
);

ALTER TABLE public.pembayaran ENABLE ROW LEVEL SECURITY;

-- User bisa lihat pembayaran miliknya (via join ke pemesanan)
CREATE POLICY "Users can view own pembayaran"
  ON public.pembayaran FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.pemesanan
      WHERE pemesanan.id = pembayaran.pemesanan_id
        AND pemesanan.user_id = auth.uid()
    )
  );

CREATE POLICY "Authenticated users can insert pembayaran"
  ON public.pembayaran FOR INSERT
  WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can update pembayaran"
  ON public.pembayaran FOR UPDATE
  USING (auth.role() = 'authenticated');


-- ============================================================
-- SEED DATA: Lapangan GOR Gondrong
-- Data awal agar tampilan demo tidak kosong.
-- ============================================================
INSERT INTO public.lapangan (nama_lapangan, jenis_olahraga, fasilitas, harga_per_hari, harga_weekend, biaya_layanan, kapasitas, lokasi, is_aktif)
VALUES
  (
    'GOR Gondrong – Lapangan Futsal',
    'Futsal',
    'Standar internasional, parkir luas, shower room, locker area',
    1250000, 1500000, 250000, 10,
    'Green Lake City, Cipondoh, Tangerang',
    TRUE
  ),
  (
    'GOR Gondrong – Lapangan Badminton',
    'Badminton',
    'Lantai kayu, net standar BWF, AC, locker area',
    1250000, 1500000, 250000, 4,
    'Green Lake City, Cipondoh, Tangerang',
    TRUE
  ),
  (
    'GOR Gondrong – Lapangan Basketball',
    'Basketball',
    'Lantai parket, ring standar NBA, tribun penonton',
    1250000, 1500000, 250000, 10,
    'Green Lake City, Cipondoh, Tangerang',
    TRUE
  )
ON CONFLICT DO NOTHING;


-- ============================================================
-- SEED DATA: Jadwal Demo
-- Slot tersedia untuk lapangan Futsal (id=1).
-- ============================================================
INSERT INTO public.jadwal (lapangan_id, tanggal, status)
VALUES
  (1, '2026-11-28', 'Tersedia'),
  (1, '2026-11-29', 'Tersedia'),
  (1, '2026-11-30', 'Tersedia'),
  (2, '2026-11-28', 'Tersedia'),
  (2, '2026-11-29', 'Tersedia'),
  (3, '2026-11-28', 'Tersedia'),
  (3, '2026-11-29', 'Tersedia')
ON CONFLICT (lapangan_id, tanggal) DO NOTHING;


-- ============================================================
-- TRIGGER OTOMATIS: Buat profil saat user baru register
-- Ini memastikan tabel 'profiles' selalu punya data
-- segera setelah Supabase Auth berhasil membuat akun.
-- OPSIONAL — bisa tidak dipakai jika insert profiles dilakukan
-- dari Flutter (sudah ada di auth_service.dart).
-- ============================================================
-- CREATE OR REPLACE FUNCTION public.handle_new_user()
-- RETURNS TRIGGER AS $$
-- BEGIN
--   INSERT INTO public.profiles (id, nama_lengkap, nomor_telepon)
--   VALUES (
--     NEW.id,
--     COALESCE(NEW.raw_user_meta_data->>'nama_lengkap', ''),
--     COALESCE(NEW.raw_user_meta_data->>'nomor_telepon', '')
--   );
--   RETURN NEW;
-- END;
-- $$ LANGUAGE plpgsql SECURITY DEFINER;
--
-- CREATE OR REPLACE TRIGGER on_auth_user_created
--   AFTER INSERT ON auth.users
--   FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
