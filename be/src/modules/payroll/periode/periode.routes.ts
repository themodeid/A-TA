import { Router } from "express";
import * as controller from "./periode.controller";
import { authorizeRole } from "../../../middlewares/auth";

const router = Router();

// Base URL: /api/payroll/periode/

// 1. Root Collection Routes
router
  .route("/")
  .get(controller.getAllPeriode)
  .post(authorizeRole("Admin", "Staf Gaji"), controller.createPeriode);

// 2. Lifecycle & Approval Actions
router.get("/:id/readiness", controller.getReadiness);
router.get("/:id/approval-logs", controller.getApprovalLogs);
router.post(
  "/:id/auto-init",
  authorizeRole("Admin", "Staf Gaji"),
  controller.autoInit,
);
router.post(
  "/:id/submit-approval",
  authorizeRole("Admin", "Staf Gaji"),
  controller.submitApproval,
);
router.post(
  "/:id/approve",
  authorizeRole("Approver", "Admin"),
  controller.approve,
);
router.post(
  "/:id/reject",
  authorizeRole("Approver", "Admin"),
  controller.reject,
);

// 3. Snapshot Rekap
router.get("/:id/rekap", controller.getRekapByPeriode);

// 4. Single Resource Routes (CRUD)
router
  .route("/:id")
  .get(controller.getPeriodeById)
  .patch(authorizeRole("Admin", "Staf Gaji"), controller.updatePeriode)
  .delete(authorizeRole("Admin"), controller.deletePeriode);

export default router;
