// Community pages and account data always come from the network.
self.addEventListener('fetch', event => {
 const url = new URL(event.request.url);
 if (event.request.mode !== 'navigate' || url.origin !== self.location.origin || !url.pathname.startsWith('/community/')) return;
 event.respondWith(fetch(event.request).catch(() => new Response(
  '<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">' +
  '<title>Muster Ground is offline</title><body style="margin:2rem;background:#f4f1e8;color:#172a22;font:1rem system-ui">' +
  '<h1>You’re offline</h1><p>Reconnect to see Muster Ground posts and events.</p><a href="">Try again</a></body></html>',
  {status:503,headers:{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store'}}
 )));
});
