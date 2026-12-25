self.addEventListener("push", (event) => {
  if (!event.data) return;
  const { title, body, kind, id } = event.data.json();
  event.waitUntil(
    self.registration.showNotification(title, {
      body,
      icon: "icons/Icon-192.png",
      tag: "bengo-" + id,
      data: { kind },
    }),
  );
});
self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const social = ["friends", "games"].includes(event.notification.data?.kind);
  const url = new URL(social ? "./?inbox=1" : "./", self.location.href);
  event.waitUntil(self.clients.openWindow(url.href));
});
