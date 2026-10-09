-- ====================================================================
-- SKRIP OPERASIONAL: seed_pegawai_operasional.sql
-- ====================================================================
-- Mensimulasikan input data murni (runtime) oleh staf HR / TU:
-- Menambahkan 2 Pegawai Baru di luar skrip Seed Migration:
-- 1. Siti Aminah S.Pd. (ID 4 - Guru Normatif / Wali Kelas)
-- 2. Joko Susilo (ID 5 - Petugas Keamanan / Security)
-- Beserta seluruh data presensi, jam mengajar, tunjangan, & potongannya.
-- ====================================================================

-- 1. Insert 2 Pegawai Baru
INSERT INTO tb_pegawai (
  id_pegawai, nama, nama_dan_tanggal_lahir, tanggal_lahir, nip,
  id_jabatan, id_golongan, status_kepegawaian, status_perkawinan, jumlah_anak,
  gaji_pokok_dasar, kontak
) VALUES
  (4, 'Siti Aminah S.Pd.', 'Siti Aminah S.Pd. - 1990-08-20', '1990-08-20', '199008202015', 4, 4, 'GTY', 'K', 0, 2900000.00, '081234567893'),
  (5, 'Joko Susilo', 'Joko Susilo - 1985-04-12', '1985-04-12', '198504122010', 5, 5, 'PTT', 'TK', 0, 2200000.00, '081234567894')
ON CONFLICT (id_pegawai) DO UPDATE SET
  nama = EXCLUDED.nama,
  nip = EXCLUDED.nip,
  gaji_pokok_dasar = EXCLUDED.gaji_pokok_dasar;

SELECT setval('tb_pegawai_id_pegawai_seq', (SELECT MAX(id_pegawai) FROM tb_pegawai));

-- 2. Snapshot Gaji Pokok untuk 2 Pegawai Baru
INSERT INTO tb_gaji_pokok (
  id_pegawai, golongan_ruang, status_kawin, jumlah_anak, gaji_pokok_pp,
  tunjangan_suami_istri, tunjangan_anak, tunjangan_kesra_dasar, tunjangan_jabatan_struktural,
  tunjangan_jabatan_fungsional, tunjangan_jabatan_25_pp85, sumbangan_dana_chuk_2, sumbangan_dana_chuk_8,
  tunjangan_perbaikan_penghasilan, pembulatan, jumlah_bruto, potongan_angsuran_pinjaman,
  potongan_simpanan_wajib, potongan_dana_chuk, potongan_premi_kesehatan, total_potongan_tetap, gaji_bersih_tetap
)
SELECT 
  p.id_pegawai,
  g.nama_golongan,
  p.status_perkawinan,
  p.jumlah_anak,
  p.gaji_pokok_dasar,
  CASE WHEN p.status_perkawinan = 'K' THEN (p.gaji_pokok_dasar * 0.10) ELSE 0 END,
  (p.gaji_pokok_dasar * 0.02 * LEAST(p.jumlah_anak, 3)),
  150000.00,
  j.tunjangan_jabatan_struktural,
  0.00,
  (p.gaji_pokok_dasar * 0.25),
  (p.gaji_pokok_dasar * 0.02),
  (p.gaji_pokok_dasar * 0.08),
  200000.00,
  500.00,
  (p.gaji_pokok_dasar + (CASE WHEN p.status_perkawinan = 'K' THEN (p.gaji_pokok_dasar * 0.10) ELSE 0 END) + (p.gaji_pokok_dasar * 0.02 * LEAST(p.jumlah_anak, 3)) + 150000.00 + j.tunjangan_jabatan_struktural + (p.gaji_pokok_dasar * 0.25) + 200000.00),
  0.00, 50000.00, 20000.00, 100000.00, 170000.00,
  ((p.gaji_pokok_dasar + (CASE WHEN p.status_perkawinan = 'K' THEN (p.gaji_pokok_dasar * 0.10) ELSE 0 END) + (p.gaji_pokok_dasar * 0.02 * LEAST(p.jumlah_anak, 3)) + 150000.00 + j.tunjangan_jabatan_struktural + (p.gaji_pokok_dasar * 0.25) + 200000.00) - 170000.00)
FROM tb_pegawai p
JOIN tb_jabatan j ON p.id_jabatan = j.id_jabatan
JOIN tb_golongan g ON p.id_golongan = g.id_golongan
WHERE p.id_pegawai IN (4, 5)
ON CONFLICT (id_pegawai) DO NOTHING;

-- 3. Transaksi Absensi Summary Periode 1 (Oktober 2026)
INSERT INTO tb_absensi_summary (id_periode, id_pegawai, total_hadir_ops_wfo, total_hadir_ops_wfh, total_izin, total_sakit, total_alpha) VALUES
  (1, 4, 20, 0, 1, 1, 0), -- Siti Aminah (20 hari WFO, 1 izin, 1 sakit)
  (1, 5, 22, 0, 0, 0, 0)  -- Joko Susilo (22 hari WFO penuh)
ON CONFLICT (id_periode, id_pegawai) DO NOTHING;

-- 4. Transaksi Presensi Harian tb_absensi (16 Sept - 15 Okt 2026)
DO $$
DECLARE
  v_pegawai_id INT;
  v_curr_date DATE;
  v_day_of_week INT;
  v_status VARCHAR(10);
  v_jam_masuk TIME;
  v_jam_keluar TIME;
BEGIN
  FOR v_pegawai_id IN 4..5 LOOP
    v_curr_date := '2026-09-16'::DATE;
    WHILE v_curr_date <= '2026-10-15'::DATE LOOP
      v_day_of_week := EXTRACT(ISODOW FROM v_curr_date);
      IF v_day_of_week BETWEEN 1 AND 5 THEN
        v_status := 'Hadir';
        v_jam_masuk := '06:45:00'::TIME + (TRUNC(RANDOM() * 20) || ' minutes')::INTERVAL;
        v_jam_keluar := '15:30:00'::TIME + (TRUNC(RANDOM() * 45) || ' minutes')::INTERVAL;

        IF v_pegawai_id = 4 AND v_curr_date = '2026-09-25'::DATE THEN
          v_status := 'Izin';
          v_jam_masuk := NULL;
          v_jam_keluar := NULL;
        ELSIF v_pegawai_id = 4 AND v_curr_date = '2026-10-05'::DATE THEN
          v_status := 'Sakit';
          v_jam_masuk := NULL;
          v_jam_keluar := NULL;
        END IF;

        INSERT INTO tb_absensi (id_pegawai, id_periode, tanggal, jam_masuk, jam_keluar, status, keterangan)
        VALUES (v_pegawai_id, 1, v_curr_date, v_jam_masuk, v_jam_keluar, v_status, 'Mesin Fingerprint');
      END IF;
      v_curr_date := v_curr_date + INTERVAL '1 day';
    END LOOP;
  END LOOP;
END $$;

-- 5. Jam Mengajar Guru (Siti Aminah)
INSERT INTO tb_jam_mengajar (id_pegawai, id_periode, keterangan_tugas, total_jam, jam_wajib, jam_lebih, jam_tidak_hadir, hari_hadir_honor) VALUES
  (4, 1, 'Guru Normatif / Wali Kelas', 28.00, 24.00, 4.00, 0.00, 20);

-- 6. Koreksi Jam Lembur (Joko Susilo - Security)
INSERT INTO tb_koreksi_jam (id_periode, id_pegawai, id_staf_gaji, jam_awal, jam_koreksi, jam_akhir, jenis_koreksi, keterangan) VALUES
  (1, 5, 4, 0.00, 16.00, 16.00, 'ADD', 'Shift malam pengamanan event dan gedung sekolah');

-- 7. Potongan Bulanan (Siti Aminah: Kasbon 200rb)
INSERT INTO tb_potongan_bulanan (id_periode, id_pegawai, total_potongan_terhitung) VALUES
  (1, 4, 200000.00),
  (1, 5, 0.00)
ON CONFLICT (id_periode, id_pegawai) DO NOTHING;

INSERT INTO tb_potongan_bulanan_detail (id_periode, id_pegawai, id_master_potongan, nilai_potongan)
SELECT 1, 4, id_master_potongan, 200000.00
FROM tb_master_potongan
WHERE kode_potongan = 'POT_TAKEN_LIST';

-- 8. Tunjangan Bulanan (Siti Aminah & Joko Susilo)
INSERT INTO tb_tunjangan_bulanan (id_periode, id_pegawai, total_jam_lebih, honor_bulan, total_tunjangan_terhitung) VALUES
  (1, 4, 4.00,  100000.00, 990000.00),    -- Transp: 600rb + Istri: 290rb + Honor: 100rb
  (1, 5, 16.00, 400000.00, 1060000.00)    -- Transp: 660rb + Honor: 400rb
ON CONFLICT (id_periode, id_pegawai) DO NOTHING;

-- Detail Transport WFO
INSERT INTO tb_tunjangan_bulanan_detail (id_periode, id_pegawai, id_tunjangan, nilai_terhitung)
SELECT 1, p.id_pegawai, t.id_tunjangan, 
  CASE 
    WHEN p.id_pegawai = 4 THEN 600000.00
    ELSE 660000.00
  END
FROM tb_pegawai p
CROSS JOIN tb_tunjangan t
WHERE t.kode_kondisi = 'TRN_WFO' AND p.id_pegawai IN (4, 5);

-- Detail Tunjangan Istri (Siti Aminah)
INSERT INTO tb_tunjangan_bulanan_detail (id_periode, id_pegawai, id_tunjangan, nilai_terhitung)
SELECT 1, 4, t.id_tunjangan, 290000.00
FROM tb_tunjangan t
WHERE t.kode_kondisi = 'TUNJ_ISTRI';
