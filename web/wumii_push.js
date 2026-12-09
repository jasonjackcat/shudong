// SPDX-License-Identifier: AGPL-3.0-or-later
// Wumii: Web Push helpers, called from lib/shudong/web_push_js_web.dart.
(function () {
  function supported() {
    return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
  }

  function keyBytes(base64url) {
    const b64 = (base64url + '='.repeat((4 - base64url.length % 4) % 4))
      .replace(/-/g, '+').replace(/_/g, '/');
    return Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
  }

  function sameKey(buffer, bytes) {
    if (!buffer) return true;
    const a = new Uint8Array(buffer);
    return a.length === bytes.length && a.every((v, i) => v === bytes[i]);
  }

  window.wumiiPushSupported = supported;

  window.wumiiPushIsIOS = function () {
    const ua = navigator.userAgent;
    return /iPad|iPhone|iPod/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1);
  };

  // Turns on push for this browser and returns its subscription as JSON
  // ({endpoint, p256dh, auth}), or null. `prompt` must only be true when
  // called from a button tap: Safari ignores permission requests otherwise.
  window.wumiiPushSubscribe = async function (vapidKey, prompt) {
    if (!supported()) return null;
    let permission = Notification.permission;
    if (permission === 'default' && prompt) {
      permission = await Notification.requestPermission();
    }
    if (permission !== 'granted') return null;

    await navigator.serviceWorker.register('wumii_sw.js', { scope: './' });
    const registration = await navigator.serviceWorker.ready;
    const key = keyBytes(vapidKey);
    let subscription = await registration.pushManager.getSubscription();
    if (subscription && !sameKey(subscription.options.applicationServerKey, key)) {
      await subscription.unsubscribe();
      subscription = null;
    }
    if (!subscription) {
      subscription = await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: key,
      });
    }
    const json = subscription.toJSON();
    return JSON.stringify({ endpoint: json.endpoint, p256dh: json.keys.p256dh, auth: json.keys.auth });
  };
})();
