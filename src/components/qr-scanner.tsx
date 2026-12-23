"use client";

import { useEffect, useRef, useState } from "react";

export function QrScanner({
  onScan,
  onClose,
  cameraError,
}: {
  onScan: (value: string) => void;
  onClose: () => void;
  cameraError?: string;
}) {
  const videoRef = useRef<HTMLVideoElement>(null);
  const onScanRef = useRef(onScan);
  const [ready, setReady] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    onScanRef.current = onScan;
  });

  useEffect(() => {
    let cancelled = false;
    let stream: MediaStream | null = null;
    let frame = 0;
    let lastScan = 0;

    async function start() {
      try {
        if (!navigator.mediaDevices?.getUserMedia) {
          setError(
            cameraError ?? "La caméra n’est pas disponible sur cet appareil.",
          );
          return;
        }
        const jsqrModule = await import("jsqr");
        const jsQR = jsqrModule.default;
        stream = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: { ideal: "environment" } },
          audio: false,
        });
        if (cancelled) {
          stream.getTracks().forEach((track) => track.stop());
          return;
        }
        const video = videoRef.current;
        if (!video) return;
        video.srcObject = stream;
        await video.play().catch(() => {});
        setReady(true);

        const canvas = document.createElement("canvas");
        const context = canvas.getContext("2d", { willReadFrequently: true });

        const scan = (time: number) => {
          if (cancelled) return;
          if (video.readyState >= 2 && video.videoWidth > 0) {
            if (time - lastScan >= 150 && context) {
              lastScan = time;
              const scale = Math.min(1, 640 / video.videoWidth);
              canvas.width = Math.round(video.videoWidth * scale);
              canvas.height = Math.round(video.videoHeight * scale);
              context.drawImage(video, 0, 0, canvas.width, canvas.height);
              const image = context.getImageData(0, 0, canvas.width, canvas.height);
              const result = jsQR(image.data, image.width, image.height, {
                inversionAttempts: "dontInvert",
              });
              if (result?.data) {
                cancelled = true;
                cancelAnimationFrame(frame);
                stream?.getTracks().forEach((track) => track.stop());
                onScanRef.current(result.data);
                return;
              }
            }
          }
          frame = requestAnimationFrame(scan);
        };
        frame = requestAnimationFrame(scan);
      } catch {
        if (!cancelled) {
          setError(
            cameraError ??
              "Impossible d’accéder à la caméra. Autorisez l’accès ou saisissez le code manuellement.",
          );
        }
      }
    }

    void start();

    return () => {
      cancelled = true;
      cancelAnimationFrame(frame);
      stream?.getTracks().forEach((track) => track.stop());
    };
  }, [cameraError]);

  return (
    <div className="fixed inset-0 z-50 flex flex-col bg-black text-white">
      <div className="flex items-center justify-between px-4 py-3">
        <span className="text-sm font-semibold">Scanner un QR code</span>
        <button
          type="button"
          onClick={onClose}
          className="rounded-full bg-white/15 px-4 py-2 text-sm font-semibold"
        >
          Fermer
        </button>
      </div>
      <div className="relative flex-1 overflow-hidden">
        <video
          ref={videoRef}
          playsInline
          muted
          className="h-full w-full object-cover"
        />
        {!ready && !error && (
          <p className="absolute inset-0 flex items-center justify-center text-sm text-white/80">
            Ouverture de la caméra…
          </p>
        )}
        {error && (
          <p
            role="alert"
            className="absolute inset-0 flex items-center justify-center px-6 text-center text-base font-medium text-white"
          >
            {error}
          </p>
        )}
        <div className="pointer-events-none absolute inset-0 flex items-center justify-center">
          <div className="h-56 w-56 rounded-2xl border-2 border-white/80 shadow-[0_0_0_9999px_rgba(0,0,0,0.45)]" />
        </div>
      </div>
      <p className="px-4 py-3 text-center text-xs text-white/70">
        Placez le QR code dans le cadre.
      </p>
    </div>
  );
}
