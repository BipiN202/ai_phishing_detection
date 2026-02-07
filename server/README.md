AI Phishing Detector - Server

This small server provides two features used by the project:

- `POST /api/send-email` — send outbound email using Resend (configured via `RESEND_API_KEY`).
- `POST /api/inbound-webhook` — receive inbound mailhooks (JSON), run a lightweight phishing analysis, and either quarantine or accept the message.

Configuration:

- Create a `.env` file with:
  - `RESEND_API_KEY=<key>` (optional for send-email)
  - `WEBHOOK_SECRET=<hex or text secret>` (recommended for inbound webhook HMAC verification)
  - `PORT=3000` (optional)

Inbound webhook notes:

- The endpoint accepts raw JSON and supports optional HMAC-SHA256 verification using header `x-mailhook-signature`.
- The server performs a heuristic analysis on `subject` + `body` and marks messages as **QUARANTINED** (if suspicious) or **SAFE**.
- Quarantined items are saved under `data/quarantine/` (metadata + raw JSON) and accepted inbound items under `data/inbound/`.
- Admin inspection endpoints are available (only when `WEBHOOK_ADMIN_TOKEN` is set):
  - `GET /api/quarantine` — list quarantined metadata (requires header `x-admin-token: <token>`)
  - `GET /api/quarantine/:id` — fetch metadata + raw payload for an item (requires admin token)
- This is a privacy-first, minimal implementation intended for academic demonstrations. Consider encrypting quarantined raw data in production and/or using a secure event queue for processing.

Running locally:

- npm install
- npm run dev

