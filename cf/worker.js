// 《怪物安眠曲》Web 版静态托管：GET 路径 -> R2 对象流。
// Godot 导出文件名固定（index.wasm/index.pck 等）、内容随版本变化：
// HTML 不缓存保证每次进游戏拿到最新入口，其余短缓存 + ETag 协商 304。
// Godot 整文件下载、不依赖 Range；thread_support=false 无需 COOP/COEP 头。

const MIME = {
	html: "text/html; charset=utf-8",
	js: "text/javascript",
	wasm: "application/wasm",
	pck: "application/octet-stream",
	png: "image/png",
	svg: "image/svg+xml",
	ico: "image/x-icon",
	json: "application/json",
};

export default {
	async fetch(request, env) {
		if (request.method !== "GET" && request.method !== "HEAD") {
			return new Response("Method Not Allowed", { status: 405 });
		}
		let path = decodeURIComponent(new URL(request.url).pathname);
		if (path.endsWith("/")) path += "index.html";
		const key = path.replace(/^\/+/, "");

		const obj = await env.ASSETS.get(key);
		if (obj === null) {
			return new Response("Not Found", { status: 404 });
		}

		const ext = key.split(".").pop().toLowerCase();
		const headers = new Headers();
		obj.writeHttpMetadata(headers);
		headers.set("ETag", obj.httpEtag);
		headers.set("Content-Type", MIME[ext] ?? "application/octet-stream");
		headers.set("Cache-Control", ext === "html" ? "no-cache" : "public, max-age=600");
		return new Response(request.method === "HEAD" ? null : obj.body, { headers });
	},
};
