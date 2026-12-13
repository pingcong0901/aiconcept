// 新通知 → Apple 推送（APNs）。由数据库触发器 notifications_push 调用，body: { id }。
// 需要的 Secrets（在 Supabase Dashboard → Edge Functions → Secrets 设置）：
//   APNS_KEY      .p8 文件全文（Apple Push Notifications service 的 Key）
//   APNS_KEY_ID   该 Key 的 Key ID
//   APNS_TEAM_ID  77LZWATM28（可不设）
// SUPABASE_URL 与 SUPABASE_SERVICE_ROLE_KEY 由 Supabase 自动提供。

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const APNS_KEY = Deno.env.get("APNS_KEY") ?? "";
const APNS_KEY_ID = Deno.env.get("APNS_KEY_ID") ?? "";
const TEAM_ID = Deno.env.get("APNS_TEAM_ID") ?? "77LZWATM28";
const BUNDLE_ID = Deno.env.get("APNS_BUNDLE_ID") ?? "com.aiconcept.app";
const APNS_HOST = Deno.env.get("APNS_HOST") ?? "https://api.push.apple.com";

type Lang = "zh" | "en" | "ms";
const TEXT: Record<string, Record<Lang, [string, string]>> = {
  auctionEnding: {
    zh: ["竞标即将结束", "%@ 的竞标将在一小时内结束。"],
    en: ["Auction Ending Soon", "The auction for %@ ends in less than an hour."],
    ms: ["Bidaan Hampir Tamat", "Bidaan untuk %@ tamat dalam masa kurang sejam."],
  },
  outbid: {
    zh: ["您的出价已被超越", "有人对 %@ 出了更高的价。"],
    en: ["You've Been Outbid", "Someone placed a higher bid on %@."],
    ms: ["Bidaan Anda Telah Diatasi", "Seseorang membida lebih tinggi untuk %@."],
  },
  orderUpdate: {
    zh: ["订单更新", "客服已就订单 %@ 与您联系。"],
    en: ["Order Update", "Customer service has contacted you about order %@."],
    ms: ["Kemas Kini Pesanan", "Khidmat pelanggan telah menghubungi anda tentang pesanan %@."],
  },
  prizePool: {
    zh: ["奖盘开奖", "%@ 奖盘已开奖，打开 App 查看结果。"],
    en: ["Prize Pool Draw", "The %@ prize pool has been drawn. Open the app to see the result."],
    ms: ["Cabutan Bertuah", "Cabutan %@ telah diadakan. Buka aplikasi untuk melihat keputusan."],
  },
  walletTopUp: {
    zh: ["充值成功", "%@ 已存入您的钱包。"],
    en: ["Top Up Successful", "%@ has been added to your wallet."],
    ms: ["Tambah Nilai Berjaya", "%@ telah dimasukkan ke dompet anda."],
  },
  newListing: {
    zh: ["新车牌上架", "%@ 已在商城上架。"],
    en: ["New Plate Listed", "%@ is now available in the Market."],
    ms: ["Plat Baharu Disenaraikan", "%@ kini tersedia di Pasaran."],
  },
};

const rest = (path: string, init: RequestInit = {}) =>
  fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...init,
    headers: {
      apikey: SERVICE_KEY,
      // New-style secret keys (sb_secret_…) go in apikey only; legacy JWT keys also as Bearer.
      ...(SERVICE_KEY.startsWith("eyJ") ? { Authorization: `Bearer ${SERVICE_KEY}` } : {}),
      "Content-Type": "application/json",
      ...(init.headers ?? {}),
    },
  });

const b64url = (data: ArrayBuffer | Uint8Array | string) => {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

let cachedJWT: { token: string; at: number } | null = null;

async function apnsJWT(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedJWT && now - cachedJWT.at < 50 * 60) return cachedJWT.token;
  const pem = APNS_KEY.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "ECDSA", namedCurve: "P-256" }, false, ["sign"]);
  const head = b64url(JSON.stringify({ alg: "ES256", kid: APNS_KEY_ID }));
  const claims = b64url(JSON.stringify({ iss: TEAM_ID, iat: now }));
  const sig = await crypto.subtle.sign({ name: "ECDSA", hash: "SHA-256" }, key, new TextEncoder().encode(`${head}.${claims}`));
  cachedJWT = { token: `${head}.${claims}.${b64url(sig)}`, at: now };
  return cachedJWT.token;
}

const ringgit = (n: number) => "RM " + n.toLocaleString("en-MY", { minimumFractionDigits: 2, maximumFractionDigits: 2 });

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("ok");
  if (!APNS_KEY || !APNS_KEY_ID) {
    // Only names, never values.
    const names = Object.keys(Deno.env.toObject()).filter((k) => k.toUpperCase().includes("APNS"));
    return Response.json({ skipped: "APNs not configured", hasKey: !!APNS_KEY, hasKeyID: !!APNS_KEY_ID, names });
  }
  const { id } = await req.json().catch(() => ({ id: null }));
  if (typeof id !== "string") return Response.json({ error: "id" }, { status: 400 });

  // 只发一次：抢到 pushed_at 的那次才发。
  const claim = await rest(`notifications?id=eq.${id}&pushed_at=is.null`, {
    method: "PATCH",
    headers: { Prefer: "return=representation" },
    body: JSON.stringify({ pushed_at: new Date().toISOString() }),
  });
  const claimed = await claim.json().catch(() => null);
  if (!claim.ok || !Array.isArray(claimed)) {
    console.log("claim failed", claim.status, JSON.stringify(claimed));
    return Response.json({ error: "database", status: claim.status, detail: claimed }, { status: 500 });
  }
  const n = claimed[0];
  if (!n) return Response.json({ skipped: "already sent" });

  const tokenRows = await (await rest(`device_tokens?user_id=eq.${n.user_id}&select=token,language`)).json().catch(() => []);
  const tokens: { token: string; language: string }[] = Array.isArray(tokenRows) ? tokenRows : [];
  const unread = await rest(`notifications?user_id=eq.${n.user_id}&is_read=eq.false&select=id`, {
    method: "HEAD",
    headers: { Prefer: "count=exact" },
  });
  const badge = Number(unread.headers.get("content-range")?.split("/")[1] ?? 0) || 1;

  const value = n.kind === "walletTopUp" ? ringgit(n.amount ?? 0)
    : n.kind === "orderUpdate" ? (n.order_number ?? n.plate ?? "") : (n.plate ?? "");
  const jwt = await apnsJWT();
  let sent = 0;
  for (const t of tokens) {
    const lang = (["zh", "en", "ms"].includes(t.language) ? t.language : "zh") as Lang;
    const [title, body] = TEXT[n.kind]?.[lang] ?? ["AI Concept", ""];
    const res = await fetch(`${APNS_HOST}/3/device/${t.token}`, {
      method: "POST",
      headers: {
        authorization: `bearer ${jwt}`,
        "apns-topic": BUNDLE_ID,
        "apns-push-type": "alert",
        "apns-priority": "10",
      },
      body: JSON.stringify({
        aps: { alert: { title, body: body.replace("%@", value) }, sound: "default", badge },
        kind: n.kind,
      }),
    });
    if (res.ok) sent++;
    else {
      const reason = (await res.json().catch(() => ({}))).reason ?? res.status;
      console.log("APNs", res.status, reason);
      if (res.status === 410 || reason === "BadDeviceToken" || reason === "Unregistered") {
        await rest(`device_tokens?token=eq.${t.token}`, { method: "DELETE" });
      }
    }
  }
  return Response.json({ sent });
});
