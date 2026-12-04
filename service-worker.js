const VERSION = "3a95488d2a2e74bc72b702858aa9062fa6f64e3a";
const PRECACHE = ["releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/index.apple-touch-icon.png", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/index.audio.position.worklet.js", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/index.audio.worklet.js", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/index.html", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/index.icon.png", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/index.js", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/index.pck.gz", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/index.png", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/index.wasm", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/pack-loader.js", "releases/3a95488d2a2e74bc72b702858aa9062fa6f64e3a/pwa-client.js", "manifest.webmanifest", "icons/icon-192.png", "icons/icon-512.png", "icons/icon-maskable-512.png", "icons/apple-touch-icon.png"];
const scope = new URL(self.registration.scope);
const cachePrefix = `skybound:${scope.pathname}:`;
const cacheName = cachePrefix + VERSION;
const shell = new URL(`releases/${VERSION}/index.html`, scope).href;

self.addEventListener("install", (event) => {
    event.waitUntil((async () => {
        const cache = await caches.open(cacheName);
        // Activate only after the entire playable release is available.
        await cache.addAll(PRECACHE.map((path) => new URL(path, scope).href));
        await self.skipWaiting();
    })());
});

self.addEventListener("activate", (event) => {
    event.waitUntil((async () => {
        // Keep one earlier release for tabs that still have that game running.
        const previous = (await caches.keys())
            .filter((name) => name.startsWith(cachePrefix) && name !== cacheName);
        await Promise.all(previous.slice(0, -1).map((name) => caches.delete(name)));
        await self.clients.claim();
    })());
});

self.addEventListener("message", (event) => {
    if (event.data === "SKYBOUND_VERSION") {
        event.source?.postMessage({ skyboundVersion: VERSION });
    }
});

self.addEventListener("fetch", (event) => {
    const request = event.request;
    const url = new URL(request.url);
    if (request.method !== "GET" || url.origin !== scope.origin ||
        !url.pathname.startsWith(scope.pathname)) {
        return;
    }
    if (request.mode === "navigate" &&
        (url.pathname === scope.pathname || url.pathname === scope.pathname + "index.html")) {
        event.respondWith((async () => {
            const cache = await caches.open(cacheName);
            return (await cache.match(shell)) || fetch(request);
        })());
    } else if (url.pathname.startsWith(scope.pathname + "releases/") ||
               url.pathname.startsWith(scope.pathname + "icons/") ||
               url.pathname === scope.pathname + "manifest.webmanifest") {
        event.respondWith((async () => {
            const cache = await caches.open(cacheName);
            return (await cache.match(request)) ||
                (await caches.match(request)) || fetch(request);
        })());
    }
});
