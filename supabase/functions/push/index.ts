// 新通知 → Apple 推送（APNs）。由数据库触发器 notifications_push 调用，body: { ids: [...] }（每批最多 500 条），旧格式 { id } 也接受。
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
    zh: ["订单更新", "您的订单 %@ 状态已更新，请打开查看。"],
    en: ["Order Update", "Your order %@ has been updated. Open it to see the latest status."],
    ms: ["Kemas Kini Pesanan", "Pesanan anda %@ telah dikemas kini. Buka untuk melihat status terkini."],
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
  topUpRejected: {
    zh: ["充值未通过", "您 %@ 的充值申请未通过，如有疑问请联系我们。"],
    en: ["Top Up Not Approved", "Your top up request of %@ was not approved. Contact us if you have questions."],
    ms: ["Tambah Nilai Tidak Diluluskan", "Permohonan tambah nilai %@ anda tidak diluluskan. Hubungi kami jika ada pertanyaan."],
  },
  refundApproved: {
    zh: ["退款已批准", "您 %@ 的退款已批准，将转入您的银行帐户。"],
    en: ["Refund Approved", "Your refund of %@ was approved and will be transferred to your bank account."],
    ms: ["Bayaran Balik Diluluskan", "Bayaran balik %@ anda telah diluluskan dan akan dipindahkan ke akaun bank anda."],
  },
  refundRejected: {
    zh: ["退款未通过", "您 %@ 的退款申请未通过，如有疑问请联系我们。"],
    en: ["Refund Not Approved", "Your refund request of %@ was not approved. Contact us if you have questions."],
    ms: ["Bayaran Balik Tidak Diluluskan", "Permohonan bayaran balik %@ anda tidak diluluskan. Hubungi kami jika ada pertanyaan."],
  },
  prizeRefund: {
    zh: ["奖盘已取消", "%@ 奖盘未开奖已取消，您的参与费 %@ 已退回钱包。"],
    en: ["Prize Pool Cancelled", "The %@ prize pool was not drawn. Your entry fee of %@ has been refunded to your wallet."],
    ms: ["Cabutan Bertuah Dibatalkan", "Cabutan %@ tidak diadakan. Yuran penyertaan %@ anda telah dikembalikan ke dompet."],
  },
  depositForfeited: {
    zh: ["保证金已没收", "您 %@ 的中标订单已取消，保证金 %@ 已被没收。"],
    en: ["Deposit Forfeited", "Your winning order for %@ was cancelled, so your deposit of %@ was forfeited."],
    ms: ["Deposit Dilucuthak", "Pesanan bidaan %@ anda telah dibatalkan, maka deposit %@ anda dilucuthak."],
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

type Row = {
  id: string; kind: string; plate: string | null; order_number: string | null; amount: number | null;
  token: string; language: string; badge: number;
};

const AMOUNT_KINDS = ["walletTopUp", "topUpRejected", "refundApproved", "refundRejected"];

function message(n: Row): [string, string] {
  const lang = (["zh", "en", "ms"].includes(n.language) ? n.language : "zh") as Lang;
  const [title, template] = TEXT[n.kind]?.[lang] ?? ["AI Concept", ""];
  const values = AMOUNT_KINDS.includes(n.kind) ? [ringgit(n.amount ?? 0)]
    : n.kind === "orderUpdate" ? [n.order_number ?? n.plate ?? ""]
    : n.kind === "prizeRefund" || n.kind === "depositForfeited" ? [n.plate ?? "", ringgit(n.amount ?? 0)]
    : [n.plate ?? ""];
  let body = template;
  for (const v of values) body = body.replace("%@", v);
  return [title, body];
}

async function send(n: Row, jwt: string): Promise<boolean> {
  const [title, body] = message(n);
  const res = await fetch(`${APNS_HOST}/3/device/${n.token}`, {
    method: "POST",
    headers: {
      authorization: `bearer ${jwt}`,
      "apns-topic": BUNDLE_ID,
      "apns-push-type": "alert",
      "apns-priority": "10",
    },
    body: JSON.stringify({ aps: { alert: { title, body }, sound: "default", badge: n.badge }, kind: n.kind }),
  });
  if (res.ok) return true;
  const reason = (await res.json().catch(() => ({}))).reason ?? res.status;
  console.log("APNs", res.status, reason);
  if (res.status === 410 || reason === "BadDeviceToken" || reason === "Unregistered") {
    await rest(`device_tokens?token=eq.${encodeURIComponent(n.token)}`, { method: "DELETE" });
  }
  return false;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("ok");
  if (!APNS_KEY || !APNS_KEY_ID) {
    // Only names, never values.
    const names = Object.keys(Deno.env.toObject()).filter((k) => k.toUpperCase().includes("APNS"));
    return Response.json({ skipped: "APNs not configured", hasKey: !!APNS_KEY, hasKeyID: !!APNS_KEY_ID, names });
  }
  const payload = await req.json().catch(() => ({}));
  const ids: string[] = Array.isArray(payload.ids) ? payload.ids : typeof payload.id === "string" ? [payload.id] : [];
  if (ids.length === 0) return Response.json({ error: "ids" }, { status: 400 });

  // 只发一次：push_payload 会把这批通知标记为已推送，已推送过的不会再返回。
  const res = await rest("rpc/push_payload", { method: "POST", body: JSON.stringify({ p_ids: ids }) });
  const rows = await res.json().catch(() => null);
  if (!res.ok || !Array.isArray(rows)) {
    console.log("push_payload failed", res.status, JSON.stringify(rows));
    return Response.json({ error: "database", status: res.status, detail: rows }, { status: 500 });
  }

  const jwt = await apnsJWT();
  let sent = 0;
  // 同时最多 50 个请求，几千条也能在几十秒内发完。
  for (let i = 0; i < rows.length; i += 50) {
    const results = await Promise.all((rows as Row[]).slice(i, i + 50).map((n) => send(n, jwt).catch(() => false)));
    sent += results.filter(Boolean).length;
  }
  return Response.json({ notifications: ids.length, devices: rows.length, sent });
});
