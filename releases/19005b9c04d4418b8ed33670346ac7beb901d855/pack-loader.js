const skyboundMobile = navigator.maxTouchPoints > 0 ||
    window.matchMedia("(any-pointer: coarse)").matches ||
    /Android|iPhone|iPad|iPod/i.test(navigator.userAgent);
document.documentElement.classList.toggle("skybound-mobile", skyboundMobile);

// Each pack carries the textures of a single GPU family, which halves the download.
const skyboundPack = (() => {
    const context = document.createElement("canvas").getContext("webgl2");
    const desktop = Boolean(context?.getExtension("WEBGL_compressed_texture_s3tc"));
    const mobile = Boolean(context?.getExtension("WEBGL_compressed_texture_etc"));
    context?.getExtension("WEBGL_lose_context")?.loseContext();
    // Without either format Godot decompresses the desktop textures by itself.
    return mobile && (skyboundMobile || !desktop) ? "index.mobile.pck" : "index.pck";
})();

// Installed on an iPhone, the page can end one status bar short of the screen.
// The canvas then runs past the reported height, so no empty strip is left.
function screenHeight() {
    const { innerWidth, innerHeight, screen } = window;
    const installed = navigator.standalone === true;
    const longest = Math.max(screen.width, screen.height);
    const missing = longest - innerHeight;
    return installed && innerHeight > innerWidth && missing > 0 && missing <= 120 ? longest : innerHeight;
}

function setupMobileLandscape(canvas) {
    function resize() {
        const { innerWidth, devicePixelRatio } = window;
        const innerHeight = screenHeight();
        document.documentElement.style.height = `${innerHeight}px`;
        const rotated = innerHeight > innerWidth;
        const width = rotated ? innerHeight : innerWidth;
        const height = rotated ? innerWidth : innerHeight;
        canvas.classList.toggle("skybound-rotated", rotated);
        canvas.style.width = `${width}px`;
        canvas.style.height = `${height}px`;

        const pixelWidth = Math.floor(width * devicePixelRatio);
        const pixelHeight = Math.floor(height * devicePixelRatio);
        if (canvas.width !== pixelWidth) canvas.width = pixelWidth;
        if (canvas.height !== pixelHeight) canvas.height = pixelHeight;
    }

    function mapInput(event) {
        if (!canvas.classList.contains("skybound-rotated")) return;
        const rect = canvas.getBoundingClientRect();
        if (!rect.width || !rect.height) return;
        const scaleX = rect.width / rect.height;
        const scaleY = rect.height / rect.width;

        // Godot normalizes input against the canvas's axis-aligned bounds.
        // Undo the rotation in that coordinate space before its listeners run.
        const points = event.changedTouches ?? [event];
        for (let i = 0; i < points.length; i++) {
            const point = points[i];
            Object.defineProperties(point, {
                clientX: { configurable: true, value: rect.left + (point.clientY - rect.top) * scaleX },
                clientY: { configurable: true, value: rect.top + (rect.right - point.clientX) * scaleY },
            });
        }
        if (event.type === "pointermove") {
            Object.defineProperties(event, {
                movementX: { configurable: true, value: event.movementY * scaleX },
                movementY: { configurable: true, value: -event.movementX * scaleY },
            });
        }
    }

    for (const type of ["touchstart", "touchmove", "touchend", "touchcancel", "mousedown"]) {
        canvas.addEventListener(type, mapInput, { capture: true, passive: true });
    }
    for (const type of ["pointermove", "mouseup"]) {
        window.addEventListener(type, mapInput, { capture: true, passive: true });
    }
    window.addEventListener("resize", resize);
    resize();
}

async function startSkybound(engine, config, progress) {
    if (typeof DecompressionStream !== "function") {
        throw new Error("Atualize o navegador para abrir esta versão do Skybound.");
    }
    const pack = skyboundPack;
    const init = engine.init(config.executable);
    const preload = (async () => {
        const response = await fetch(`${pack}.gz`);
        if (!response.ok || !response.body) {
            throw new Error("Não foi possível carregar os dados do Skybound.");
        }
        const total = Number(response.headers.get("content-length"));
        let loaded = 0;
        const meter = new TransformStream({
            transform(chunk, controller) {
                loaded += chunk.byteLength;
                progress.onProgress(loaded, total);
                controller.enqueue(chunk);
            },
        });
        const stream = response.body.pipeThrough(meter).pipeThrough(new DecompressionStream("gzip"));
        await engine.preloadFile(await new Response(stream).arrayBuffer(), pack);
    })();
    await Promise.all([init, preload]);
    const options = { ...progress, args: ["--main-pack", pack, ...config.args] };
    if (skyboundMobile) {
        setupMobileLandscape(document.getElementById("canvas"));
        options.canvasResizePolicy = 0;
    }
    await engine.start(options);
    window.dispatchEvent(new Event("skybound-started"));
}
