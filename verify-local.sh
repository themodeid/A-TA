#!/bin/bash
set -e

echo "======================================================="
echo "   MEMULAI VERIFIKASI LOKAL CI (A-TA PSKD Payroll)    "
echo "======================================================="
echo ""

echo "[1/3] Menjalankan Automated Unit Tests Backend..."
cd be
node -r ts-node/register src/__tests__/run-tests.ts
cd ..

echo ""
echo "[2/3] Menguji Kompilasi TypeScript Backend..."
cd be
npm run build
cd ..

echo ""
echo "[3/3] Menguji Typecheck TypeScript Frontend..."
cd fe
npx tsc --noEmit
cd ..

echo ""
echo "======================================================="
echo "✅ [SUKSES BESAR] Seluruh pemeriksaan lokal berhasil!   "
echo "   Sistem Penggajian SMK PSKD 3 siap untuk produksi!   "
echo "======================================================="
