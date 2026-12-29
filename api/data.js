// Stores everything in a GitHub repo (no database).
// Vercel env: GITHUB_TOKEN (fine-grained, Contents read+write on the data repo), DATA_REPO e.g. "yourname/pay-demo-data" (keep it PRIVATE)
const GH = "https://api.github.com";

async function gh(path, opt = {}) {
  const r = await fetch(`${GH}/repos/${process.env.DATA_REPO}/contents/${path}`, {
    ...opt,
    headers: { Authorization: "Bearer " + process.env.GITHUB_TOKEN, Accept: "application/vnd.github+json", "User-Agent": "pay-demo", "Cache-Control": "no-cache" },
  });
  return { status: r.status, ok: r.ok, json: await r.json().catch(() => ({})) };
}
const fail = (status, msg) => Object.assign(new Error(msg), { status });
const ghError = (r) => fail(502, r.status === 401 || r.status === 403 ? "GitHub token rejected. Check GITHUB_TOKEN permissions" : "GitHub error " + r.status + ". Check DATA_REPO");

async function load() {
  const r = await gh("data.json");
  if (r.status === 404) return { data: { businesses: [], clients: [] }, sha: undefined };
  if (!r.ok) throw ghError(r);
  return { data: JSON.parse(Buffer.from(r.json.content, "base64").toString("utf8")), sha: r.json.sha };
}
async function put(path, base64, message, sha) {
  return gh(path, { method: "PUT", body: JSON.stringify({ message, content: base64, sha }) });
}
// read, change, write; retry if someone else saved at the same moment
async function update(message, change) {
  for (let i = 0; i < 3; i++) {
    const { data, sha } = await load();
    const result = change(data);
    const r = await put("data.json", Buffer.from(JSON.stringify(data, null, 2)).toString("base64"), message, sha);
    if (r.ok) return result;
    if (r.status !== 409 && r.status !== 422) throw ghError(r);
  }
  throw fail(503, "Busy, try again");
}

const clean = (s) => String(s || "").replace(/\s+/g, " ").trim().slice(0, 60);
function qrUpiId(text) {
  if (!/^upi:\/\/pay\?/i.test(text) || text.length > 1500 || /[\s#"'<>]/.test(text)) return "";
  return new URLSearchParams(text.slice(text.indexOf("?") + 1)).get("pa") || "";
}
const pub = (b) => ({ id: b.id, name: b.name, upiId: b.upiId, qrText: b.qrText });

module.exports = async function handler(req, res) {
  res.setHeader("Cache-Control", "no-store");
  try {
    if (!process.env.GITHUB_TOKEN || !process.env.DATA_REPO) throw fail(503, "Server not set up: add GITHUB_TOKEN and DATA_REPO in Vercel");

    if (req.method === "GET") {
      const id = String((req.query && req.query.qr) || "");
      if (id) {
        if (!/^b[a-z0-9]{1,20}$/.test(id)) throw fail(400, "Bad id");
        const r = await gh(`qr/${id}.jpg`);
        if (!r.ok) throw fail(404, "QR not found");
        res.setHeader("Content-Type", "image/jpeg");
        return res.status(200).send(Buffer.from(r.json.content, "base64"));
      }
      const { data } = await load();
      return res.status(200).json({ businesses: data.businesses.map(pub) });
    }

    if (req.method !== "POST") return res.status(405).json({ error: "Not allowed" });
    const b = req.body || {};
    if (b.action === "delete") {
      const pin = process.env.ADMIN_PIN;
      if (!pin) throw fail(503, "Add ADMIN_PIN in Vercel to allow delete");
      if (String(b.pin || "") !== pin) { await new Promise((r) => setTimeout(r, 1500)); throw fail(403, "Wrong PIN"); }
      const id = String(b.id || "");
      if (!/^b[a-z0-9]{1,20}$/.test(id)) throw fail(400, "Bad id");
      await update("delete business " + id, (d) => {
        const i = d.businesses.findIndex((x) => x.id === id);
        if (i < 0) throw fail(404, "Already deleted");
        d.businesses.splice(i, 1);
      });
      const img = await gh(`qr/${id}.jpg`);
      if (img.ok) await gh(`qr/${id}.jpg`, { method: "DELETE", body: JSON.stringify({ message: "delete qr " + id, sha: img.json.sha }) });
      return res.status(200).json({ ok: true });
    }
    const name = clean(b.name);
    if (!name) throw fail(400, "Enter a name");

    if (b.action === "client") {
      await update("client: " + name, (d) => {
        if (!d.clients.some((c) => c.name.toLowerCase() === name.toLowerCase())) d.clients.push({ name, at: new Date().toISOString() });
      });
      return res.status(200).json({ ok: true });
    }

    if (b.action === "business") {
      const upiId = clean(b.upiId), qrText = String(b.qrText || "");
      if (!/^[\w.\-]{2,}@[a-zA-Z][\w.\-]+$/.test(upiId)) throw fail(400, "Enter a correct UPI ID, like name@ybl");
      const inQr = qrUpiId(qrText);
      if (!inQr) throw fail(400, "This is not a UPI payment QR");
      if (inQr.toLowerCase() !== upiId.toLowerCase()) throw fail(400, `The QR belongs to ${inQr}, not ${upiId}`);
      const m = /^data:image\/jpeg;base64,([A-Za-z0-9+/=]+)$/.exec(String(b.qrImage || ""));
      if (!m || m[1].length > 2000000) throw fail(400, "Upload the QR picture again");
      const taken = (d) => d.businesses.some((x) => x.upiId.toLowerCase() === upiId.toLowerCase());
      if (taken((await load()).data)) throw fail(409, "This UPI ID is already registered");
      const id = "b" + Date.now().toString(36);
      const img = await put(`qr/${id}.jpg`, m[1], "qr: " + name);
      if (!img.ok) throw ghError(img);
      await update("business: " + name, (d) => {
        if (taken(d)) throw fail(409, "This UPI ID is already registered");
        d.businesses.push({ id, name, upiId, qrText, at: new Date().toISOString() });
      });
      return res.status(200).json({ ok: true, id });
    }
    throw fail(400, "Unknown action");
  } catch (e) {
    if (!e.status) console.error(e);
    res.status(e.status || 500).json({ error: e.status ? e.message : "Something went wrong" });
  }
};
