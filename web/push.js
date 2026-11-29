(function () {
  function keyBytes(b64) {
    const pad = '='.repeat((4 - (b64.length % 4)) % 4);
    const raw = atob((b64 + pad).replace(/-/g, '+').replace(/_/g, '/'));
    return Uint8Array.from(raw, (c) => c.charCodeAt(0));
  }

  function registration() {
    return navigator.serviceWorker.register('push_sw.js', { scope: './' });
  }

  window.dayroomPush = {
    supported() {
      return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
    },
    standalone() {
      return window.matchMedia('(display-mode: standalone)').matches || window.navigator.standalone === true;
    },
    permission() {
      return Notification.permission;
    },
    async subscribe(key) {
      const permission = await Notification.requestPermission();
      if (permission !== 'granted') return null;
      const reg = await registration();
      await navigator.serviceWorker.ready;
      let sub = await reg.pushManager.getSubscription();
      if (!sub) {
        sub = await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: keyBytes(key) });
      }
      return JSON.stringify(sub);
    },
    async current() {
      if (Notification.permission !== 'granted') return null;
      const reg = await registration();
      const sub = await reg.pushManager.getSubscription();
      return sub ? JSON.stringify(sub) : null;
    },
  };
})();
