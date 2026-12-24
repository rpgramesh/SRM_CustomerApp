# Delhi Nights payment server (Vercel, Stripe TEST mode)

Live URL: https://delhinights-payments.vercel.app

Vercel project `delhinights-payments`, Root Directory `server`, linked to
`rpgramesh/SRM_CustomerApp`. Pushes to `main` redeploy it. The Flutter sites
use this URL automatically when they are not running on localhost; local
development still uses `http://localhost:4242` (`npm start` in this folder).

## Environment variables (names only)

Vercel Dashboard -> project `delhinights-payments` -> Settings ->
Environment Variables. Add for Production, type Sensitive where offered,
then Deployments -> latest -> Redeploy.

Required for Stripe test checkout:
- `STRIPE_PUBLISHABLE_KEY` = Stripe test publishable key, starts `pk_test_`
- `STRIPE_SECRET_KEY` = Stripe test secret key, starts `sk_test_`

Required for webhook verification:
- `STRIPE_WEBHOOK_SECRET` = signing secret `whsec_...` from Stripe Dashboard
  (test mode) -> Developers -> Webhooks -> Add endpoint
  `https://delhinights-payments.vercel.app/webhook`
  Events: `payment_intent.succeeded`, `payment_intent.payment_failed`,
  `charge.refunded`. Copy the signing secret into Vercel, never into chat/code.

Required for Google reviews:
- `GOOGLE_PLACES_API_KEY`
- `GOOGLE_PLACE_ID` (Cobblebank place)

Optional:
- `FIREBASE_PROJECT_ID` (defaults to `delhinightsapps`)
- `ALLOWED_ORIGINS` (comma-separated extra browser origins)
- `STRIPE_CONNECT_ACCOUNT` (only if using Stripe Connect)

Live keys (`pk_live_` / `sk_live_`) are rejected by this deployment on
purpose. Do not enable live money until the server verifies the
PaymentIntent and creates/confirms the order, gift card and reservation
records server-side (needs a Firebase service account or Cloud Function),
and Ramesh approves live mode.

## Endpoints

- `GET /` and `GET /health` - status booleans only, no secrets
- `GET /config` - test publishable key only
- `POST /payment-intents`, `POST /create-payment-sheet`
- `GET /saved-cards`, `POST /setup-intent`,
  `POST /saved-cards/default`, `DELETE /saved-cards/:id` (Firebase sign-in)
- `GET /google-reviews`, `GET /google-photo?name=...`
- `GET /admin/payments?range=today|7d|month`, `POST /admin/refunds`
  (manager/admin staff only)
- `POST /webhook` (Stripe signature verified, raw body)

Test card: Australian domestic test Visa `4000 0003 6000 0006`, any future
expiry and CVC. Visa `4242...` is treated as international for fees.
