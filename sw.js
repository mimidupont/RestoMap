// Network-first: always try the latest files, fall back to the last copy when offline.
const C='ptb-v1';
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>e.waitUntil(clients.claim()));
self.addEventListener('fetch',e=>{
  const u=new URL(e.request.url);
  const ok=u.origin===location.origin||u.host==='cdnjs.cloudflare.com'||u.host==='cdn.jsdelivr.net';
  if(e.request.method!=='GET'||!ok)return;
  e.respondWith(fetch(e.request).then(r=>{if(r.ok){const c=r.clone();caches.open(C).then(x=>x.put(e.request,c))}return r}).catch(()=>caches.match(e.request)));
});
