'use strict';
const CACHE_PREFIX='nawa-shell-';
const CACHE_NAME=CACHE_PREFIX+'v20261228-1-safe-public-media-cache';
const PUBLIC_IMAGE_CACHE='afghan-rasanay-public-images-v1';
const CORE_ASSETS=['/','/index.html','/nawa-enhancements.js','/offline.html','/help.html','/privacy.html','/terms.html','/cookies.html','/community-rules.html','/account-deletion.html','/manifest.webmanifest','/favicon.ico','/assets/apple-touch-icon.png','/assets/icon-192.png','/assets/icon-512.png','/assets/nawa_logo.png'];
const MAX_CACHED_ASSETS=100;
self.addEventListener('install',event=>{
 event.waitUntil((async()=>{
  const cache=await caches.open(CACHE_NAME);
  await Promise.all(CORE_ASSETS.map(async path=>{
   try{const response=await fetch(path,{cache:'reload',credentials:'same-origin'});if(response.ok&&response.type==='basic')await cache.put(path,response)}catch(_){}
  }));
 })());
});
self.addEventListener('activate',event=>{
 event.waitUntil((async()=>{
  const names=await caches.keys();
  await Promise.all(names.map(name=>name.startsWith(CACHE_PREFIX)&&name!==CACHE_NAME?caches.delete(name):Promise.resolve(false)));
  await self.clients.claim();
 })());
});
self.addEventListener('message',event=>{if(event.data&&event.data.type==='SKIP_WAITING')self.skipWaiting();if(event.data&&event.data.type==='CLEAR_PUBLIC_IMAGE_CACHE')event.waitUntil(caches.delete(PUBLIC_IMAGE_CACHE))});
function isPrivateOrApiRequest(url){return /\.php$/i.test(url.pathname)||url.pathname.includes('/api/')||url.searchParams.has('r')}
function isCacheableStaticAsset(url){
 if(url.origin!==self.location.origin||isPrivateOrApiRequest(url))return false;
 if(url.pathname==='/favicon.ico')return true;
 if(!url.pathname.startsWith('/assets/'))return false;
 return /\.(?:css|js|mjs|png|jpe?g|webp|svg|ico|woff2?|ttf|otf)$/i.test(url.pathname);
}
async function trimCache(cache){const keys=await cache.keys();if(keys.length>MAX_CACHED_ASSETS)await Promise.all(keys.slice(0,keys.length-MAX_CACHED_ASSETS).map(key=>cache.delete(key)))}
function refreshShell(request){
 return fetch(request).then(async response=>{
  if(response.ok&&(response.headers.get('content-type')||'').includes('text/html')){
   const cache=await caches.open(CACHE_NAME);await cache.put('/index.html',response.clone());await cache.put('/',response.clone());
  }
  return response;
 }).catch(()=>null);
}
function navigationResponse(request){
 const update=refreshShell(request);
 const response=(async()=>{
  const cache=await caches.open(CACHE_NAME),url=new URL(request.url),shell=url.pathname==='/'||url.pathname==='/index.html';
  if(shell){const cached=await cache.match('/index.html')||await cache.match('/');if(cached)return cached}
  const network=await update;if(network)return network;
  if(shell){const cached=await cache.match('/index.html')||await cache.match('/');if(cached)return cached}
  return (await cache.match('/offline.html'))||new Response('اوس له انټرنېټ سره اړیکه نشته. اړیکه بېرته فعاله کړئ او بیا هڅه وکړئ.',{status:503,headers:{'Content-Type':'text/plain; charset=utf-8','Cache-Control':'no-store'}});
 })();
 return {response,update};
}
function assetResponse(request){
 const update=(async()=>{
  const cache=await caches.open(CACHE_NAME);
  try{const response=await fetch(request);if(response.ok&&response.type==='basic'){await cache.put(request,response.clone());await trimCache(cache)}return response}catch(_){return null}
 })();
 const response=(async()=>{const cache=await caches.open(CACHE_NAME),cached=await cache.match(request);return cached||(await update)||new Response('',{status:504,statusText:'Offline'})})();
 return {response,update};
}
async function publicImageResponse(request){
 const cache=await caches.open(PUBLIC_IMAGE_CACHE);
 try{
  const response=await fetch(request);
  const control=(response.headers.get('cache-control')||'').toLowerCase();
  const cacheable=response.ok&&(response.type==='basic'||response.type==='cors')&&
   /(?:^|,)\s*public(?:\s|,|$)/i.test(control)&&
   !/(?:^|,)\s*(?:private|no-store|no-cache)\b/i.test(control)&&
   /(?:^|,)\s*max-age=\d+/i.test(control);
  if(cacheable){
   await cache.put(request,response.clone());
   const keys=await cache.keys();
   if(keys.length>100)await Promise.all(keys.slice(0,keys.length-100).map(key=>cache.delete(key)));
  }
  return response;
 }catch(_){
  const cached=await cache.match(request);
  return cached||new Response('',{status:504,statusText:'Image unavailable offline'});
 }
}
function isPublicImageRequest(url){
 return url.protocol==='https:'&&url.hostname==='res.cloudinary.com'&&
  url.pathname.indexOf('/image/upload/')>-1&&url.pathname.length<4096;
}
self.addEventListener('fetch',event=>{
 const request=event.request;if(request.method!=='GET')return;
 const url=new URL(request.url);
 // Opaque no-CORS responses cannot be inspected for private/no-store headers:
 // let the browser fetch those directly instead of persisting them offline.
 if(isPublicImageRequest(url)&&request.mode==='cors'){event.respondWith(publicImageResponse(request));return}
 if(url.origin!==self.location.origin||isPrivateOrApiRequest(url))return;
 if(request.mode==='navigate'){const nav=navigationResponse(request);event.respondWith(nav.response);event.waitUntil(nav.update.then(()=>undefined));return}
 if(isCacheableStaticAsset(url)){const asset=assetResponse(request);event.respondWith(asset.response);event.waitUntil(asset.update.then(()=>undefined))}
});
