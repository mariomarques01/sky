async function startSkybound(engine, config, progress) {
    if (typeof DecompressionStream !== "function") {
        throw new Error("Atualize o navegador para abrir esta versão do Skybound.");
    }
    const pack = "index.pck";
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
    await engine.start({ ...progress, args: ["--main-pack", pack, ...config.args] });
    window.dispatchEvent(new Event("skybound-started"));
}
