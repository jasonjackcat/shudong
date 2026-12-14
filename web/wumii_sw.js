// SPDX-License-Identifier: AGPL-3.0-or-later
// Wumii: background script that shows push notifications for the web
// version (also the iPhone home screen app), even when Wumii is closed.
// Pushes come from our Sygnal gateway (see wumii-server/setup-webpush.sh).
// Messages are end-to-end encrypted, so the push only says who wrote.
'use strict';

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

const ua = self.navigator.userAgent || '';
const isIOS = /iPad|iPhone|iPod/.test(ua) ||
  (/Macintosh/.test(ua) && self.navigator.maxTouchPoints > 1);
const zh = (self.navigator.language || '').toLowerCase().startsWith('zh');
const text = zh
  ? { newMessage: '傳來新訊息', newMessages: (n) => `傳來 ${n} 則新訊息`, call: '來電', said: (who, what) => `${who}：${what}` }
  : { newMessage: 'New message', newMessages: (n) => `${n} new messages`, call: 'Incoming call', said: (who, what) => `${who}: ${what}` };

self.addEventListener('push', (event) => {
  event.waitUntil((async () => {
    let d = {};
    try { d = event.data ? event.data.json() : {}; } catch (_) {}

    // A Wumii page that is on screen shows its own notification (with the
    // decrypted text). iPhone always needs one shown here, or it may turn
    // pushes off for the app.
    if (!isIOS) {
      const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      if (windows.some((w) => w.visibilityState === 'visible')) return;
    }

    const type = d.type || '';
    const content = d.content || {};
    let body = text.newMessage;
    if (/call|rtc/i.test(type)) body = text.call;
    else if (type === 'm.room.message' && typeof content.body === 'string') body = content.body;

    // One notification per chat: replace the earlier one and count the
    // messages (Safari does not merge notifications with the same tag).
    const tag = d.room_id || 'wumii';
    let count = 1;
    if (body === text.newMessage) {
      const earlier = await self.registration.getNotifications({ tag });
      for (const n of earlier) {
        count += (n.data && n.data.count) || 1;
        n.close();
      }
      if (count > 1) body = text.newMessages(count);
    }

    const sender = d.sender_display_name;
    const title = d.room_name || sender || 'Wumii';
    if (d.room_name && sender && d.room_name !== sender) body = text.said(sender, body);

    await self.registration.showNotification(title, {
      body,
      tag,
      renotify: true,
      icon: 'icons/Icon-192.png',
      badge: 'icons/Icon-192.png',
      data: { roomId: d.room_id || null, count },
    });
  })());
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const roomId = event.notification.data && event.notification.data.roomId;
  const scope = self.registration.scope;
  const url = new URL(roomId ? `./#/rooms/${roomId}` : './', scope).href;
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    // Only the Wumii web app itself, not another wumii.app page.
    const app = windows.find((w) => w.url.startsWith(scope) && 'focus' in w);
    if (app) {
      await app.focus();
      // The page is already running: tell it which chat to open, in the
      // format the app already uses for notification taps
      // ("client|roomId|eventId", see FluffyChatPushPayload).
      if (roomId) {
        app.postMessage({
          id: event.notification.tag || '',
          payload: `|${roomId}|`,
          action: '',
          reply: '',
        });
      }
      return;
    }
    await self.clients.openWindow(url);
  })());
});
