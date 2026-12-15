'use strict';

const CACHE_PREFIX = 'nawa-shell-';
const CACHE_NAME = CACHE_PREFIX + 'v1';
const CORE_ASSETS = [
  '/',
  '/index.html',
  '/offline.html',
  '/manifest.webmanifest',
  '/favicon.ico',
  '/assets/icon-192.png',
  '/assets/icon-512.png',
  '/assets/nawa_logo.png'
];
const MAX_CACHED_ASSETS = 80;

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE_NAME);
    await Promise.all(CORE_ASSETS.map(async path => {
      try {
        const response = await fetch(path, { cache: 'reload', credentials: 'same-origin' });
        if (response.ok && response.type === 'basic') {
          await cache.put(path, response);
        }
      } catch (_) {
        // A single optional asset must not prevent installation.
      }
    }));
    // Let the page's existing update banner ask before activating a new version.
  })());
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const names = await caches.keys();
    await Promise.all(names.map(name => {
      if (name.startsWith(CACHE_PREFIX) && name !== CACHE_NAME) {
        return caches.delete(name);
      }
      return Promise.resolve(false);
    }));
    await self.clients.claim();
  })());
});

self.addEventListener('message', event => {
  if (event.data && event.data.type === 'SKIP_WAITING') {
    self.skipWaiting();
  }
});

function isPrivateOrApiRequest(url) {
  return url.pathname.endsWith('/api.php') ||
    url.pathname.includes('/api/') ||
    url.searchParams.has('r');
}

function isCacheableStaticAsset(url) {
  if (url.origin !== self.location.origin || isPrivateOrApiRequest(url)) return false;
  if (url.pathname === '/favicon.ico') return true;
  if (!url.pathname.startsWith('/assets/')) return false;
  return /\.(?:css|js|mjs|png|jpe?g|webp|svg|ico|woff2?|ttf|otf)$/i.test(url.pathname);
}

async function trimCache(cache) {
  const keys = await cache.keys();
  if (keys.length <= MAX_CACHED_ASSETS) return;
  await Promise.all(keys.slice(0, keys.length - MAX_CACHED_ASSETS).map(key => cache.delete(key)));
}

async function networkFirstNavigation(request) {
  const cache = await caches.open(CACHE_NAME);
  const url = new URL(request.url);
  try {
    const response = await fetch(request);
    const type = response.headers.get('content-type') || '';
    if ((url.pathname === '/' || url.pathname === '/index.html') &&
        response.ok && type.includes('text/html')) {
      await cache.put('/index.html', response.clone());
    }
    return response;
  } catch (_) {
    if (url.pathname === '/' || url.pathname === '/index.html') {
      const shell = await cache.match('/index.html') || await cache.match('/');
      if (shell) return shell;
    }
    return (await cache.match('/offline.html')) ||
      new Response('اوس له انټرنېټ سره اړیکه نشته. اړیکه بېرته فعاله کړئ او بیا هڅه وکړئ.', {
        status: 503,
        headers: { 'Content-Type': 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' }
      });
  }
}

async function staleWhileRevalidate(request) {
  const cache = await caches.open(CACHE_NAME);
  const cached = await cache.match(request);
  const network = fetch(request).then(async response => {
    if (response.ok && response.type === 'basic') {
      await cache.put(request, response.clone());
      await trimCache(cache);
    }
    return response;
  }).catch(() => null);

  if (cached) {
    // Refresh in the background; the cached asset is returned immediately.
    void network;
    return cached;
  }
  return (await network) || new Response('', { status: 504, statusText: 'Offline' });
}

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin || isPrivateOrApiRequest(url)) return;

  if (request.mode === 'navigate') {
    event.respondWith(networkFirstNavigation(request));
    return;
  }

  if (isCacheableStaticAsset(url)) {
    event.respondWith(staleWhileRevalidate(request));
  }
});
