"use client";

import { useEffect, useState, useSyncExternalStore } from "react";

type BeforeInstallPromptEvent = Event & {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: "accepted" | "dismissed" }>;
};

type InstallSnapshot = {
  ready: boolean;
  hidden: boolean;
  isIos: boolean;
  deferred: BeforeInstallPromptEvent | null;
};

const DISMISS_KEY = "install_prompt_dismissed";

const SERVER_SNAPSHOT: InstallSnapshot = {
  ready: false,
  hidden: true,
  isIos: false,
  deferred: null,
};

let snapshot: InstallSnapshot = SERVER_SNAPSHOT;
let initialized = false;
const listeners = new Set<() => void>();

function update(patch: Partial<InstallSnapshot>) {
  snapshot = { ...snapshot, ...patch };
  listeners.forEach((listener) => listener());
}

function initialize() {
  if (initialized || typeof window === "undefined") return;
  initialized = true;

  const media = window.matchMedia("(display-mode: standalone)");
  const standalone =
    media.matches ||
    (window.navigator as Navigator & { standalone?: boolean }).standalone ===
      true;
  const dismissed = window.localStorage.getItem(DISMISS_KEY) === "1";
  const ios = /iPad|iPhone|iPod/.test(navigator.userAgent);

  snapshot = { ...snapshot, ready: true, hidden: standalone || dismissed, isIos: ios };

  window.addEventListener("beforeinstallprompt", (event) => {
    event.preventDefault();
    update({ deferred: event as BeforeInstallPromptEvent });
  });
  window.addEventListener("appinstalled", () => {
    update({ hidden: true, deferred: null });
  });
  media.addEventListener("change", () => {
    if (media.matches) update({ hidden: true });
  });
}

function subscribe(listener: () => void) {
  initialize();
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}

function getSnapshot() {
  return snapshot;
}

function getServerSnapshot() {
  return SERVER_SNAPSHOT;
}

export function InstallPrompt({ className = "" }: { className?: string }) {
  const state = useSyncExternalStore(subscribe, getSnapshot, getServerSnapshot);
  const [showSteps, setShowSteps] = useState(false);

  useEffect(() => {
    if ("serviceWorker" in navigator) {
      navigator.serviceWorker.register("/sw.js").catch(() => {});
    }
  }, []);

  function dismiss() {
    window.localStorage.setItem(DISMISS_KEY, "1");
    update({ hidden: true });
  }

  async function install() {
    if (state.isIos) {
      setShowSteps(true);
      return;
    }
    if (!state.deferred) return;
    await state.deferred.prompt();
    const choice = await state.deferred.userChoice;
    update({ deferred: null });
    if (choice.outcome === "accepted") {
      update({ hidden: true });
      return;
    }
    setShowSteps(false);
  }

  if (!state.ready || state.hidden) return null;

  return (
    <div
      className={`fixed left-1/2 z-40 w-[calc(100%-2rem)] max-w-sm -translate-x-1/2 ${className}`}
    >
      <div className="rounded-2xl bg-white p-2 shadow-lg ring-1 ring-slate-200">
        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={install}
            className="flex-1 rounded-xl bg-slate-900 px-3 py-2.5 text-sm font-bold text-white"
          >
            Ajouter à l’écran d’accueil
          </button>
          <button
            type="button"
            onClick={dismiss}
            aria-label="Fermer"
            className="shrink-0 rounded-full px-2.5 py-2 text-sm font-semibold text-slate-500"
          >
            ✕
          </button>
        </div>
        {showSteps && state.isIos && (
          <ol className="mt-2 space-y-1 rounded-xl bg-slate-50 px-3 py-2 text-xs text-slate-700">
            <li>
              1. Appuyez sur <strong>Partager</strong> (le carré avec une
              flèche).
            </li>
            <li>
              2. Choisissez <strong>Sur l’écran d’accueil</strong>.
            </li>
          </ol>
        )}
      </div>
    </div>
  );
}
