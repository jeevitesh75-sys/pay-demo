// Small browser helpers called from Dart.
window.app = {
  qrFiles: {},
  prepareQr: function (url) {
    fetch(url).then(function (r) { if (!r.ok) throw 0; return r.blob(); })
      .then(function (blob) { window.app.qrFiles[url] = new File([blob], "pay-qr.jpg", { type: "image/jpeg" }); })
      .catch(function () {});
  },
  // Share the QR picture to a UPI app. Returns "ok" or "no".
  shareQr: async function (url) {
    var f = window.app.qrFiles[url];
    if (!f || !navigator.canShare || !navigator.canShare({ files: [f] })) return "no";
    try { await navigator.share({ files: [f] }); return "ok"; }
    catch (e) { return e.name === "AbortError" ? "ok" : "no"; }
  },
  saveQr: function (url, name) {
    var a = document.createElement("a");
    a.href = url; a.download = name; document.body.appendChild(a); a.click(); a.remove();
  },
  api: async function (method, query, body) {
    try {
      var r = await fetch("/api/data" + query, { method: method, headers: body ? { "Content-Type": "application/json" } : {}, body: body || undefined });
      var j = await r.json().catch(function () { return { error: "Server error " + r.status }; });
      if (!r.ok && !j.error) j.error = "Server error " + r.status;
      return JSON.stringify(j);
    } catch (e) { return JSON.stringify({ error: "No internet or server not reachable" }); }
  },
  // Pick a QR photo/screenshot, read the text inside it, return a small JPEG + the text.
  pickQr: function () {
    return new Promise(function (resolve) {
      var fail = function (m) { resolve(JSON.stringify({ error: m })); };
      var inp = document.createElement("input");
      inp.type = "file"; inp.accept = "image/*"; inp.style.display = "none";
      document.body.appendChild(inp);
      inp.oncancel = function () { inp.remove(); resolve("{}"); };
      inp.onchange = function () {
        var f = inp.files && inp.files[0]; inp.remove();
        if (!f) return resolve("{}");
        var img = new Image(), url = URL.createObjectURL(f);
        img.onload = function () {
          var sizes = [1400, 1000, 700, 2000], found = null, keep = null;
          for (var i = 0; i < sizes.length && !found; i++) {
            var k = Math.min(1, sizes[i] / Math.max(img.width, img.height));
            var c = document.createElement("canvas");
            c.width = Math.round(img.width * k); c.height = Math.round(img.height * k);
            var g = c.getContext("2d");
            g.fillStyle = "#fff"; g.fillRect(0, 0, c.width, c.height);
            g.drawImage(img, 0, 0, c.width, c.height);
            var d = g.getImageData(0, 0, c.width, c.height);
            found = window.jsQR(d.data, c.width, c.height);
            if (found) keep = c;
          }
          URL.revokeObjectURL(url);
          if (!found) return fail("Could not read a QR in this picture. Upload a clear screenshot of the QR.");
          resolve(JSON.stringify({ text: found.data, image: keep.toDataURL("image/jpeg", 0.85) }));
        };
        img.onerror = function () { fail("This file is not a picture"); };
        img.src = url;
      };
      inp.click();
    });
  }
};
