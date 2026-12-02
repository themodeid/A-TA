import multer from "multer";
import path from "path";

export const uploadExcel = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 10 * 1024 * 1024 },
  fileFilter: (_req, file, cb) => {
    const allowedMimeTypes = new Set([
      "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      "application/vnd.ms-excel",
      "application/octet-stream",
    ]);

    const ext = path.extname(file.originalname).toLowerCase();
    const isAllowedExt = ext === ".xlsx" || ext === ".xls";
    const isAllowedMime = allowedMimeTypes.has(file.mimetype);

    if (isAllowedExt && isAllowedMime) {
      return cb(null, true);
    }

    return cb(new Error("File harus berformat .xlsx atau .xls yang valid"));
  },
});
