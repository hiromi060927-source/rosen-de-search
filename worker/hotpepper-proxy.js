// 路線DEサーチ用：ホットペッパー グルメサーチAPIの中継（Cloudflare Workers）
// ブラウザからホットペッパーを直接呼べないため、ここを通して呼びます。
const HP_KEY = "6d60d086ab144716";
const ALLOW_ORIGIN = "https://hiromi060927-source.github.io";
const PARAMS = ["lat", "lng", "range", "count", "start", "genre", "keyword", "lunch", "budget", "wifi"];

export default {
  async fetch(req) {
    const cors = {
      "Access-Control-Allow-Origin": ALLOW_ORIGIN,
      "Access-Control-Allow-Methods": "GET, OPTIONS",
      "Vary": "Origin",
    };
    if (req.method === "OPTIONS") return new Response(null, { headers: cors });

    const inUrl = new URL(req.url);
    const q = new URLSearchParams();
    for (const k of PARAMS) {
      const v = inUrl.searchParams.get(k);
      if (v !== null) q.set(k, v);
    }
    q.set("key", HP_KEY);
    q.set("format", "json");

    const r = await fetch("https://webservice.recruit.co.jp/hotpepper/gourmet/v1/?" + q, {
      cf: { cacheTtl: 3600, cacheEverything: true },
    });
    return new Response(r.body, {
      status: r.status,
      headers: { ...cors, "Content-Type": "application/json; charset=utf-8", "Cache-Control": "public, max-age=3600" },
    });
  },
};
