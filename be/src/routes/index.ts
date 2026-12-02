import { Router } from "express";
import { authenticateToken } from "../middlewares/auth";

// ==========================================
// 0. AUTHENTICATION & SECURITY
// ==========================================
import authRoutes from "../modules/auth/auth.routes";

// ==========================================
// 1. MODULES: CORE & ABSENSI
// ==========================================
import absensiRoutes from "../modules/payroll/absensi/absensi.routes";

// dashboard
import dashboardRoutes from "../modules/page-ui/dashboard/dashboard.routes";

// ==========================================
// 2. MODULES: MASTER DATA
// ==========================================
import pegawaiRoutes from "../modules/master-data/pegawai/pegawai.routes";
import jabatanRoutes from "../modules/master-data/jabatan/jabatan.routes";
import golonganRoutes from "../modules/master-data/golongan/golongan.routes";

// ==========================================
// 3. MODULES: PAYROLL
// ==========================================
import periodeRoutes from "../modules/payroll/periode/periode.routes";
import gajiRoutes from "../modules/payroll/gaji_payroll/gaji.routes";

// Tunjangan
import tunjanganMasterRoutes from "../modules/payroll/tunjangan/tunjangan-master/tunjangan-master.routes";
import tunjanganBulananRoutes from "../modules/payroll/tunjangan/tunjangan-bulanan/tunjangan-bulanan.routes";

// Potongan
import potonganMasterRoutes from "../modules/payroll/potongan/potongan_master/master-potongan.routes";
import potonganBulananRoutes from "../modules/payroll/potongan/potongan_bulanan/potongan-bulanan.routes";

// Koreksi Jam / Audit Lembur
import koreksiJamRoutes from "../modules/payroll/koreksi-jam/koreksi-jam.routes";

const router = Router();

// ------------------------------------------
// ROUTE REGISTRATION
// ------------------------------------------

// Auth & Security
router.use("/auth", authRoutes);

// Core & Absensi (Protected by JWT Authentication)
router.use("/absensi", authenticateToken, absensiRoutes);

// Dashboard (Protected by JWT Authentication)
router.use("/dashboard", authenticateToken, dashboardRoutes);

// Master Data (Protected by JWT Authentication)
router.use("/master/pegawai", authenticateToken, pegawaiRoutes);
router.use("/master/jabatan", authenticateToken, jabatanRoutes);
router.use("/master/golongan", authenticateToken, golonganRoutes);

// Payroll System (Protected by JWT Authentication)
router.use("/payroll/periode", authenticateToken, periodeRoutes);
router.use("/payroll/gaji", authenticateToken, gajiRoutes);

// Payroll: Tunjangan (Protected by JWT Authentication)
router.use("/payroll/tunjangan-master", authenticateToken, tunjanganMasterRoutes);
router.use("/payroll/tunjangan-bulanan", authenticateToken, tunjanganBulananRoutes);

// Payroll: Potongan (Protected by JWT Authentication)
router.use("/payroll/potongan-master", authenticateToken, potonganMasterRoutes);
router.use("/payroll/potongan-bulanan", authenticateToken, potonganBulananRoutes);

// Payroll: Koreksi Jam Lembur (Protected by JWT Authentication)
router.use("/payroll/koreksi-jam", authenticateToken, koreksiJamRoutes);

export default router;
