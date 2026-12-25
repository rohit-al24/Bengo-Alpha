// A separate registration keeps push independent of Flutter's cache worker.
window.bengoAlerts = async function (key) {
  if (
    !isSecureContext ||
    !("Notification" in window) ||
    !("serviceWorker" in navigator) ||
    !("PushManager" in window)
  ) {
    return JSON.stringify({
      error:
        "Use HTTPS or localhost in a push-enabled browser. On iPhone, open BenGo from the Home Screen.",
    });
  }
  if ((await Notification.requestPermission()) !== "granted") {
    return JSON.stringify({
      error: "Allow notifications in site settings, then try again.",
    });
  }
  const worker = await navigator.serviceWorker.register("alerts-worker.js", {
    scope: "./alerts/",
  });
  if (!worker.active) {
    const pending = worker.installing || worker.waiting;
    if (pending)
      await new Promise((resolve, reject) => {
        pending.addEventListener("statechange", () => {
          if (pending.state === "activated") resolve();
          if (pending.state === "redundant")
            reject(new Error("Registration failed"));
        });
      });
  }
  let old = await worker.pushManager.getSubscription();
  const bytes = Uint8Array.from(
    atob(key.replace(/-/g, "+").replace(/_/g, "/")),
    (x) => x.charCodeAt(0),
  );
  if (
    old &&
    String(new Uint8Array(old.options.applicationServerKey)) !== String(bytes)
  ) {
    await old.unsubscribe();
    old = null;
  }
  const sub =
    old ||
    (await worker.pushManager.subscribe({
      userVisibleOnly: true,
      applicationServerKey: bytes,
    }));
  return JSON.stringify(sub.toJSON());
};
