const assert = require("assert");
const handler = require("../api/data.js");
process.env.GITHUB_TOKEN = "t"; process.env.DATA_REPO = "u/r";
const files = {}; let n = 0;
global.fetch = async (url, o = {}) => {
  const p = url.split("/contents/")[1];
  const J = (s, b) => ({ status: s, ok: s < 300, json: async () => b });
  if (o.method === "PUT") { const b = JSON.parse(o.body); if (files[p] && files[p].sha !== b.sha) return J(409, {}); files[p] = { content: b.content, sha: "s" + ++n }; return J(200, {}); }
  return files[p] ? J(200, files[p]) : J(404, {});
};
const call = async (method, body, query = {}) => {
  const r = { code: 200, setHeader() {}, status(c) { this.code = c; return this; }, json(j) { this.body = j; return this; }, send(b) { this.body = b; return this; } };
  await handler({ method, body, query }, r); return r;
};
(async () => {
  assert.deepEqual((await call("GET")).body.businesses, []);
  const good = { action: "business", name: "Ravi Stores", upiId: "ravi@ybl", qrText: "upi://pay?pa=ravi@ybl&pn=Ravi&mc=0000", qrImage: "data:image/jpeg;base64,aGVsbG8=" };
  assert.equal((await call("POST", { ...good, upiId: "other@ybl" })).code, 400);
  assert.equal((await call("POST", { ...good, qrText: "https://x.com" })).code, 400);
  const ok = await call("POST", good); assert.equal(ok.code, 200, JSON.stringify(ok.body));
  assert.equal((await call("POST", good)).code, 409);
  assert.equal((await call("POST", { action: "client", name: "Sai" })).code, 200);
  const list = (await call("GET")).body; assert.equal(list.businesses[0].upiId, "ravi@ybl"); assert(!("clients" in list));
  assert.equal(String((await call("GET", null, { qr: ok.body.id })).body), "hello");
  assert.equal((await call("GET", null, { qr: "../data" })).code, 400);
  console.log("api: all ok");
})().catch((e) => { console.error(e); process.exit(1); });
