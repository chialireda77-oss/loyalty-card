"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { QrScanner } from "@/components/qr-scanner";
import { parseShopScan } from "@/lib/shop-scan";

const INVALID_QR = "Ce QR code n'est pas une boutique.";
const CAMERA_ERROR =
  "Caméra refusée ou indisponible. Autorisez l’accès à la caméra dans les réglages du navigateur, ou utilisez l’appareil photo de votre téléphone pour scanner l’affiche.";

export function AddShopButton() {
  const router = useRouter();
  const [scanning, setScanning] = useState(false);
  const [error, setError] = useState<string | null>(null);

  function openScanner() {
    setError(null);
    setScanning(true);
  }

  function handleScan(value: string) {
    const path = parseShopScan(value, window.location.origin);
    setScanning(false);
    if (!path) {
      setError(INVALID_QR);
      return;
    }
    router.push(path);
  }

  return (
    <div className="space-y-2">
      <button
        type="button"
        onClick={openScanner}
        className="w-full rounded-2xl bg-emerald-600 px-5 py-4 text-base font-bold text-white transition active:scale-[0.99]"
      >
        Ajouter une boutique
      </button>
      {error && (
        <div
          role="alert"
          className="rounded-2xl bg-red-50 px-4 py-3 text-sm text-red-700"
        >
          <p>{error}</p>
          <button
            type="button"
            onClick={openScanner}
            className="mt-2 rounded-xl bg-red-600 px-4 py-2 text-sm font-semibold text-white"
          >
            Scanner à nouveau
          </button>
        </div>
      )}
      {scanning && (
        <QrScanner
          onScan={handleScan}
          onClose={() => setScanning(false)}
          cameraError={CAMERA_ERROR}
        />
      )}
    </div>
  );
}
