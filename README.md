# Pay Demo (Flutter web)

Business: name, UPI ID, QR picture. Client: name, pick business, save the QR and scan it with the phone's QR scanner (amount is typed in the app).
Data is saved in a GitHub repo (data.json + qr/). No database.

## Setup
1. GitHub: create a PRIVATE repo `pay-demo-data` with a README (so it is not empty).
2. GitHub: fine-grained token, only that repo, Contents: Read and write.
3. Vercel: import this code repo. Env vars: GITHUB_TOKEN, DATA_REPO=yourname/pay-demo-data, ADMIN_PIN=a PIN you choose (needed to delete)
4. Deploy. The first build downloads Flutter, so it takes a few minutes.

## Note
Demo only: no login, anyone with the link can register a business.
UPI apps refuse link payments to personal UPI IDs, so the client saves the QR and scans it with the phone's QR scanner (or inside the UPI app).
