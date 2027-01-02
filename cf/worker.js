// 《怪物安眠曲》Web 版静态托管：GET 路径 -> R2 对象流。
// Godot 导出文件名固定（index.wasm/index.pck 等）、内容随版本变化：
//   HTML 不缓存保证每次进游戏拿到最新入口；
//   其余 max-age=1 天 + ETag 协商 304 —— 版本更新后 ETag 变化自动失效，老版本重复访问只回一个空 304，
//   不再像以前那样缓存 10 分钟一过期就整包重拉 27MB。
// index.pck 是 octet-stream，CF 边缘不会自动压缩它 —— 部署脚本额外传 index.pck.gz，
// 这里按 Accept-Encoding 协商（wasm/js/html 由 CF 边缘自动 br/gzip，无需处理）。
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

function normTag(v) {
	return (v ?? "").replace(/^W\//, "").replaceAll('"', "");
}

export default {
	async fetch(request, env) {
		if (request.method !== "GET" && request.method !== "HEAD") {
			return new Response("Method Not Allowed", { status: 405 });
		}
		let path = decodeURIComponent(new URL(request.url).pathname);
		if (path.endsWith("/")) path += "index.html";
		const key = path.replace(/^\/+/, "");
		const ext = key.split(".").pop().toLowerCase();

		// pck 预压缩协商：上传端有同名 .gz 且客户端接受 gzip 就发压缩版（省 20-40% 流量）。
		// 探测通过才换 key，之后 obj 不可能为 null（除竞态，退回 404 概率可忽略）。
		let serveKey = key;
		let contentEnc = null;
		if (ext === "pck" && (request.headers.get("accept-encoding") ?? "").includes("gzip")) {
			if (await env.ASSETS.get(key + ".gz") !== null) {
				serveKey = key + ".gz";
				contentEnc = "gzip";
			}
		}

		const obj = await env.ASSETS.get(serveKey);
		if (obj === null) {
			return new Response("Not Found", { status: 404 });
		}

		const headers = new Headers();
		obj.writeHttpMetadata(headers);
		headers.set("ETag", obj.httpEtag);
		headers.set("Content-Type", MIME[ext] ?? "application/octet-stream");
		headers.set("Cache-Control", ext === "html" ? "no-cache" : "public, max-age=86400");
		if (contentEnc) {
			headers.set("Content-Encoding", contentEnc);
			headers.set("Vary", "Accept-Encoding");
		}

		// ETag 协商：If-None-Match 对上就回 304（空响应），重复进游戏不重拉大文件
		const inm = request.headers.get("if-none-match");
		if (inm && normTag(inm) === normTag(obj.httpEtag)) {
			return new Response(null, { status: 304, headers });
		}
		return new Response(request.method === "HEAD" ? null : obj.body, { headers });
	},
};
