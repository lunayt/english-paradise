// 英语幼儿乐园 · 网页版 Service Worker
//
// 为什么自己写：Flutter 自带的 service worker 已在 3.29+ 变成「自杀式」脚本
// （只负责注销旧缓存并刷新页面），官方也标记了将来会移除，
// 所以离线能力由这个文件提供，升级 Flutter 不受影响。
//
// 策略：
// - 预缓存应用外壳（index.html / 启动脚本 / 图标 / manifest）；
// - 同源其它请求（main.dart.js、canvaskit、assets、字体、封面占位图）边走边缓存，
//   采用「先给缓存、后台更新」，第二次打开就能离线进入；
// - 页面导航：优先联网拿最新版，断网时回退到缓存的 index.html；
// - 跨域请求（B 站播放器、图床封面）一律不管，交给浏览器自己处理。

const CACHE_NAME = 'english-paradise-web-v1';

// 应用外壳：体积很小，装完就能离线打开一个可用的空壳。
const CORE_ASSETS = [
  './',
  './index.html',
  './flutter_bootstrap.js',
  './manifest.json',
  './favicon.png',
  './icons/Icon-192.png',
  './icons/apple-touch-icon-180.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      // 单个文件失败不影响整体安装。
      await Promise.allSettled(
        CORE_ASSETS.map((url) => cache.add(new Request(url, { cache: 'reload' })))
      );
      await self.skipWaiting();
    })()
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(
        keys.filter((key) => key !== CACHE_NAME).map((key) => caches.delete(key))
      );
      await self.clients.claim();
    })()
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;

  let url;
  try {
    url = new URL(request.url);
  } catch (e) {
    return;
  }
  // 只接管同源静态资源；B 站播放器 / 图床等跨域请求原样放行。
  if (url.origin !== self.location.origin) return;
  if (url.pathname.endsWith('/sw.js')) return;

  // 页面导航：联网优先，断网回退到缓存里的外壳。
  if (request.mode === 'navigate') {
    event.respondWith(
      (async () => {
        try {
          const response = await fetch(request);
          const cache = await caches.open(CACHE_NAME);
          cache.put('./index.html', response.clone());
          return response;
        } catch (e) {
          const cache = await caches.open(CACHE_NAME);
          const cached =
            (await cache.match('./index.html')) || (await cache.match('./'));
          return cached || Response.error();
        }
      })()
    );
    return;
  }

  // 其它同源资源：先给缓存（快、可离线），同时后台拉新版本写回缓存。
  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      const cached = await cache.match(request);
      const network = fetch(request)
        .then((response) => {
          if (response && response.ok && response.type === 'basic') {
            cache.put(request, response.clone());
          }
          return response;
        })
        .catch(() => null);

      if (cached) return cached;
      const fresh = await network;
      return fresh || Response.error();
    })()
  );
});
