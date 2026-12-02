import { pool } from "../../../../config/database";

// Interface untuk input dari Frontend/Client
export interface PotonganDetailInput {
  id_master_potongan: number;
  nilai_potongan: number;
}

export interface PotonganPegawaiInput {
  id_pegawai: number;
  details?: PotonganDetailInput[];
  potongan_angsuran?: number;
  potongan_dana_wajib?: number;
  potongan_s_pskd?: number;
  potongan_pelkes?: number;
  potongan_lainnya?: number;
}

const FLAT_POTONGAN_FIELDS = [
  { field: "potongan_angsuran" as const, kode: "POT_ANGSURAN" },
  { field: "potongan_dana_wajib" as const, kode: "POT_DANA_WAJIB" },
  { field: "potongan_s_pskd" as const, kode: "POT_S_PSKD" },
  { field: "potongan_pelkes" as const, kode: "POT_PELKES" },
  { field: "potongan_lainnya" as const, kode: "POT_LAINNYA" },
];

// ==========================================
// 1. GET ALL BY PERIODE (Untuk Grid UI)
// ==========================================
export const getAllByPeriode = async (id_periode: number) => {
  const queryText = `
    SELECT 
      pb.id_potongan_bulanan,
      pb.id_periode,
      pb.id_pegawai,
      p.nama_dan_tanggal_lahir,
      COALESCE(p.gaji_pokok_dasar, 0)::float AS gaji_pokok_dasar,
      pb.total_potongan_terhitung,
      COALESCE(MAX(CASE WHEN mp.kode_potongan = 'POT_ANGSURAN' THEN pbd.nilai_potongan END), 0)::float AS potongan_angsuran,
      COALESCE(MAX(CASE WHEN mp.kode_potongan = 'POT_DANA_WAJIB' THEN pbd.nilai_potongan END), 0)::float AS potongan_dana_wajib,
      COALESCE(MAX(CASE WHEN mp.kode_potongan = 'POT_S_PSKD' THEN pbd.nilai_potongan END), 0)::float AS potongan_s_pskd,
      COALESCE(MAX(CASE WHEN mp.kode_potongan = 'POT_PELKES' THEN pbd.nilai_potongan END), 0)::float AS potongan_pelkes,
      COALESCE(MAX(CASE WHEN mp.kode_potongan = 'POT_LAINNYA' THEN pbd.nilai_potongan END), 0)::float AS potongan_lainnya,
      COALESCE(
        JSON_AGG(
          JSON_BUILD_OBJECT(
            'id_potongan_detail', pbd.id_potongan_detail,
            'id_master_potongan', pbd.id_master_potongan,
            'nama_potongan', mp.nama_potongan,
            'kode_potongan', mp.kode_potongan,
            'nilai_potongan', pbd.nilai_potongan
          )
        ) FILTER (WHERE pbd.id_potongan_detail IS NOT NULL AND mp.id_master_potongan IS NOT NULL), '[]'
      ) AS details
    FROM tb_potongan_bulanan pb
    JOIN tb_pegawai p ON pb.id_pegawai = p.id_pegawai
    LEFT JOIN tb_potongan_bulanan_detail pbd 
      ON pb.id_periode = pbd.id_periode AND pb.id_pegawai = pbd.id_pegawai
    LEFT JOIN tb_master_potongan mp 
      ON pbd.id_master_potongan = mp.id_master_potongan AND mp.deleted_at IS NULL
    WHERE pb.id_periode = $1
    GROUP BY pb.id_potongan_bulanan, pb.id_periode, pb.id_pegawai, p.nama_dan_tanggal_lahir, p.gaji_pokok_dasar, pb.total_potongan_terhitung
    ORDER BY p.nama_dan_tanggal_lahir ASC;
  `;

  const result = await pool.query(queryText, [id_periode]);
  return result.rows;
};

// ==========================================
// 2. INITIALIZE PERIODE BARU
// ==========================================
export const initialize = async (id_periode: number) => {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");

    // Cek status periode
    const pCheck = await client.query(
      "SELECT status FROM tb_periode WHERE id_periode = $1 AND deleted_at IS NULL FOR UPDATE",
      [id_periode],
    );
    if (pCheck.rows.length === 0) throw new Error("Periode tidak ditemukan!");
    if (
      [
        "Menunggu Approval",
        "Menunggu Persetujuan",
        "Disetujui",
        "Dikunci",
        "Selesai",
        "Diproses Gaji",
      ].includes(pCheck.rows[0].status)
    ) {
      throw new Error(
        "Gagal. Status periode sudah dikunci atau selesai diproses!",
      );
    }

    // 1. Insert Header Potongan untuk semua pegawai aktif
    const initHeaderQuery = `
      INSERT INTO tb_potongan_bulanan (id_periode, id_pegawai, total_potongan_terhitung)
      SELECT $1, id_pegawai, 0.00
      FROM tb_pegawai
      WHERE deleted_at IS NULL
      ON CONFLICT (id_periode, id_pegawai) DO NOTHING;
    `;
    await client.query(initHeaderQuery, [id_periode]);

    // 2. Insert Default Detail untuk Potongan yang bersifat 'BULANAN' dan memiliki nilai > 0
    const initDetailQuery = `
      INSERT INTO tb_potongan_bulanan_detail (id_periode, id_pegawai, id_master_potongan, nilai_potongan)
      SELECT $1, p.id_pegawai, mp.id_master_potongan, mp.nilai
      FROM tb_pegawai p
      CROSS JOIN tb_master_potongan mp
      WHERE p.deleted_at IS NULL
        AND mp.deleted_at IS NULL
        AND mp.sifat_potongan = 'BULANAN'
        AND mp.nilai > 0
      ON CONFLICT (id_periode, id_pegawai, id_master_potongan) DO NOTHING;
    `;
    await client.query(initDetailQuery, [id_periode]);

    // 3. Sinkronisasi Header total_potongan_terhitung
    const syncHeaderQuery = `
      UPDATE tb_potongan_bulanan pb
      SET total_potongan_terhitung = COALESCE(
        (SELECT SUM(pbd.nilai_potongan) 
         FROM tb_potongan_bulanan_detail pbd 
         WHERE pbd.id_periode = pb.id_periode AND pbd.id_pegawai = pb.id_pegawai),
        0.00
      )
      WHERE pb.id_periode = $1;
    `;
    await client.query(syncHeaderQuery, [id_periode]);

    await client.query("COMMIT");
    return { message: "Inisialisasi wadah potongan bulanan beserta komponen rutin berhasil!" };
  } catch (error: any) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
};

export const saveBulk = async (
  id_periode: number,
  data_input: PotonganPegawaiInput[],
) => {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");

    const pCheck = await client.query(
      "SELECT status FROM tb_periode WHERE id_periode = $1 AND deleted_at IS NULL FOR UPDATE",
      [id_periode],
    );
    if (pCheck.rows.length === 0) {
      throw new Error("Periode tidak ditemukan!");
    }
    if (
      [
        "Menunggu Approval",
        "Menunggu Persetujuan",
        "Disetujui",
        "Dikunci",
        "Selesai",
        "Diproses Gaji",
      ].includes(pCheck.rows[0].status)
    ) {
      throw new Error("Gagal. Periode ini sudah dikunci atau selesai diproses!");
    }

    const masterResult = await client.query(
      `SELECT id_master_potongan, kode_potongan
       FROM tb_master_potongan
       WHERE deleted_at IS NULL`,
    );
    const kodeToId = new Map<string, number>(
      masterResult.rows.map((row) => [row.kode_potongan, row.id_master_potongan]),
    );

    // 1. Ratakan (Flatten) data array dari Javascript untuk dikirim sekaligus ke SQL
    const arrPeriode: number[] = [];
    const arrPegawai: number[] = [];
    const arrMasterPot: number[] = [];
    const arrNilaiPot: number[] = [];

    for (const item of data_input) {
      if (item.details && item.details.length > 0) {
        for (const detail of item.details) {
          arrPeriode.push(id_periode);
          arrPegawai.push(item.id_pegawai);
          arrMasterPot.push(detail.id_master_potongan);
          const valPot = parseFloat(detail.nilai_potongan.toString()) || 0;
          if (valPot < 0) {
            throw new Error(`Pegawai ID ${item.id_pegawai}: Nilai potongan tidak boleh bernilai negatif!`);
          }
          arrNilaiPot.push(valPot);
        }
        continue;
      }

      for (const { field, kode } of FLAT_POTONGAN_FIELDS) {
        const idMaster = kodeToId.get(kode);
        if (idMaster === undefined) continue;

        arrPeriode.push(id_periode);
        arrPegawai.push(item.id_pegawai);
        arrMasterPot.push(idMaster);
        const valPotFlat = parseFloat((item[field] ?? 0).toString()) || 0;
        if (valPotFlat < 0) {
          throw new Error(`Pegawai ID ${item.id_pegawai}: Nilai potongan tidak boleh bernilai negatif!`);
        }
        arrNilaiPot.push(valPotFlat);
      }
    }

    // 2. CIRCUIT BREAKER: Validasi mutlak agar total potongan tidak melebihi Gaji Pokok pegawai
    const uniquePegawaiIds = Array.from(new Set(arrPegawai));
    if (uniquePegawaiIds.length > 0) {
      const pegRes = await client.query(
        `SELECT id_pegawai, nama_dan_tanggal_lahir, COALESCE(gaji_pokok_dasar, 0)::float AS gaji_pokok_dasar
         FROM tb_pegawai
         WHERE id_pegawai = ANY($1::int[]) AND deleted_at IS NULL;`,
        [uniquePegawaiIds],
      );
      const pegMap = new Map<number, { nama: string; gapok: number }>();
      pegRes.rows.forEach((r: any) => {
        pegMap.set(r.id_pegawai, {
          nama: r.nama_dan_tanggal_lahir,
          gapok: Number(r.gaji_pokok_dasar) || 0,
        });
      });

      // Hitung total potongan per pegawai dari payload
      const totalPerPegawai = new Map<number, number>();
      for (let i = 0; i < arrPegawai.length; i++) {
        const pId = arrPegawai[i];
        const val = arrNilaiPot[i] || 0;
        totalPerPegawai.set(pId, (totalPerPegawai.get(pId) || 0) + val);
      }

      for (const [pId, totalPot] of totalPerPegawai.entries()) {
        const peg = pegMap.get(pId);
        if (peg && peg.gapok > 0 && totalPot > peg.gapok) {
          throw new Error(
            `Gagal validasi: Total potongan untuk "${peg.nama}" (Rp ${Math.round(totalPot).toLocaleString("id-ID")}) melampaui Gaji Pokok (Rp ${Math.round(peg.gapok).toLocaleString("id-ID")}). Pemotongan upah tidak boleh menghasilkan nilai negatif!`,
          );
        }
      }
    }

    // 3. QUERY BATCH 1: Bulk Upsert Detail sekaligus dalam 1 Kali Hit Query
    if (arrPegawai.length > 0) {
      const upsertDetailBulk = `
        INSERT INTO tb_potongan_bulanan_detail (id_periode, id_pegawai, id_master_potongan, nilai_potongan)
        SELECT * FROM UNNEST($1::int[], $2::int[], $3::int[], $4::numeric[])
        ON CONFLICT (id_periode, id_pegawai, id_master_potongan)
        DO UPDATE SET nilai_potongan = EXCLUDED.nilai_potongan;
      `;
      await client.query(upsertDetailBulk, [
        arrPeriode,
        arrPegawai,
        arrMasterPot,
        arrNilaiPot,
      ]);
    }

    // 3. QUERY BATCH 2: Auto Recalculate & Sync ke Header langsung dari Postgres!
    // Memastikan total_potongan_terhitung selalu presisi 100% dari data detail
    const syncHeaderQuery = `
      UPDATE tb_potongan_bulanan pb
      SET total_potongan_terhitung = COALESCE(
        (SELECT SUM(pbd.nilai_potongan) 
         FROM tb_potongan_bulanan_detail pbd 
         WHERE pbd.id_periode = pb.id_periode AND pbd.id_pegawai = pb.id_pegawai), 
        0
      )
      WHERE pb.id_periode = $1;
    `;
    await client.query(syncHeaderQuery, [id_periode]);

    // 4. POST-UPSERT DB CIRCUIT BREAKER: Pastikan total akumulasi seluruh komponen di DB tidak melampaui Gaji Pokok
    const dbOverCheck = await client.query(
      `SELECT p.nama_dan_tanggal_lahir AS nama,
              pb.total_potongan_terhitung::float AS total_pot,
              COALESCE(p.gaji_pokok_dasar, 0)::float AS gapok
       FROM tb_potongan_bulanan pb
       JOIN tb_pegawai p ON pb.id_pegawai = p.id_pegawai
       WHERE pb.id_periode = $1
         AND p.deleted_at IS NULL
         AND COALESCE(p.gaji_pokok_dasar, 0) > 0
         AND pb.total_potongan_terhitung > COALESCE(p.gaji_pokok_dasar, 0)
       LIMIT 1;`,
      [id_periode],
    );
    if (dbOverCheck.rows.length > 0) {
      const violator = dbOverCheck.rows[0];
      throw new Error(
        `Gagal validasi: Total akumulasi potongan untuk "${violator.nama}" (Rp ${Math.round(violator.total_pot).toLocaleString("id-ID")}) melampaui Gaji Pokok (Rp ${Math.round(violator.gapok).toLocaleString("id-ID")}). Transaksi dibatalkan demi mencegah gaji minus!`,
      );
    }

    await client.query("COMMIT");
    return {
      message: "Data potongan bulanan berhasil disimpan dan disinkronkan!",
    };
  } catch (error: any) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
};

// ==========================================
// 4. SALIN POTONGAN DARI PERIODE SEBELUMNYA
// ==========================================
export const copyFromPrevious = async (id_periode: number) => {
  const client = await pool.connect();
  try {
    await client.query("BEGIN");

    // 1. Cek periode saat ini
    const curRes = await client.query(
      "SELECT id_periode, bulan_gaji, tanggal_awal, status FROM tb_periode WHERE id_periode = $1 AND deleted_at IS NULL",
      [id_periode],
    );
    if (curRes.rows.length === 0) throw new Error("Periode tidak ditemukan!");
    const currentPeriode = curRes.rows[0];
    if (["Dikunci", "Selesai", "Diproses Gaji"].includes(currentPeriode.status)) {
      throw new Error("Gagal. Status periode sudah dikunci atau selesai diproses!");
    }

    // 2. Cari periode sebelumnya yang terdekat
    const prevRes = await client.query(
      `SELECT id_periode, bulan_gaji 
       FROM tb_periode 
       WHERE (tanggal_awal < $1 OR (tanggal_awal = $1 AND id_periode < $2))
         AND deleted_at IS NULL
       ORDER BY tanggal_awal DESC, id_periode DESC
       LIMIT 1;`,
      [currentPeriode.tanggal_awal, id_periode],
    );

    if (prevRes.rows.length === 0) {
      throw new Error("Tidak ditemukan periode sebelumnya untuk menyalin data potongan.");
    }
    const prevPeriode = prevRes.rows[0];

    // 3. Pastikan header potongan di periode target sudah ada untuk semua pegawai aktif
    const initHeaderQuery = `
      INSERT INTO tb_potongan_bulanan (id_periode, id_pegawai, total_potongan_terhitung)
      SELECT $1, id_pegawai, 0.00
      FROM tb_pegawai
      WHERE deleted_at IS NULL
      ON CONFLICT (id_periode, id_pegawai) DO NOTHING;
    `;
    await client.query(initHeaderQuery, [id_periode]);

    // 4. Salin detail potongan dari periode sebelumnya (hanya master potongan yang masih aktif)
    const copyDetailQuery = `
      INSERT INTO tb_potongan_bulanan_detail (id_periode, id_pegawai, id_master_potongan, nilai_potongan)
      SELECT $1, pbd.id_pegawai, pbd.id_master_potongan, pbd.nilai_potongan
      FROM tb_potongan_bulanan_detail pbd
      JOIN tb_pegawai p ON p.id_pegawai = pbd.id_pegawai AND p.deleted_at IS NULL
      JOIN tb_master_potongan mp ON mp.id_master_potongan = pbd.id_master_potongan AND mp.deleted_at IS NULL
      WHERE pbd.id_periode = $2
      ON CONFLICT (id_periode, id_pegawai, id_master_potongan)
      DO UPDATE SET nilai_potongan = EXCLUDED.nilai_potongan;
    `;
    const copyRes = await client.query(copyDetailQuery, [
      id_periode,
      prevPeriode.id_periode,
    ]);

    // 5. Inisialisasi komponen 'BULANAN' wajib jika belum ada
    const initUniversalDetailQuery = `
      INSERT INTO tb_potongan_bulanan_detail (id_periode, id_pegawai, id_master_potongan, nilai_potongan)
      SELECT $1, p.id_pegawai, mp.id_master_potongan, mp.nilai
      FROM tb_pegawai p
      CROSS JOIN tb_master_potongan mp
      WHERE p.deleted_at IS NULL
        AND mp.deleted_at IS NULL
        AND mp.sifat_potongan = 'BULANAN'
        AND mp.nilai > 0
      ON CONFLICT (id_periode, id_pegawai, id_master_potongan) DO NOTHING;
    `;
    await client.query(initUniversalDetailQuery, [id_periode]);

    // 6. Sinkronisasi Header total_potongan_terhitung
    const syncHeaderQuery = `
      UPDATE tb_potongan_bulanan pb
      SET total_potongan_terhitung = COALESCE(
        (SELECT SUM(pbd.nilai_potongan) 
         FROM tb_potongan_bulanan_detail pbd 
         WHERE pbd.id_periode = pb.id_periode AND pbd.id_pegawai = pb.id_pegawai),
        0.00
      )
      WHERE pb.id_periode = $1;
    `;
    await client.query(syncHeaderQuery, [id_periode]);

    await client.query("COMMIT");
    return {
      message: `Berhasil menyalin data potongan dari periode ${prevPeriode.bulan_gaji}!`,
      copiedCount: copyRes.rowCount || 0,
      previousPeriode: prevPeriode.bulan_gaji,
    };
  } catch (error: any) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
};
