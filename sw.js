// Network-first: always try the latest files, fall back to the last copy when offline.
const C='ptb-v2';
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>e.waitUntil(
  caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==C).map(k=>caches.delete(k)))).then(()=>clients.claim())
));
self.addEventListener('fetch',e=>{
  const u=new URL(e.request.url);
  const ok=u.origin===location.origin||u.host==='cdnjs.cloudflare.com'||u.host==='cdn.jsdelivr.net';
  if(e.request.method!=='GET'||!ok)return;
  e.respondWith(
    fetch(e.request).then(r=>{
      // Opaque responses (cross-origin without CORS) report ok=false but are still usable offline.
      if(r.ok||r.type==='opaque'){const c=r.clone();e.waitUntil(caches.open(C).then(x=>x.put(e.request,c)))}
      return r;
    }).catch(async()=>{
      const hit=await caches.match(e.request,{ignoreSearch:e.request.mode==='navigate'});
      if(hit)return hit;
      if(e.request.mode==='navigate'){const home=await caches.match('./')||await caches.match('index.html');if(home)return home}
      return Response.error();
    })
  );
});
