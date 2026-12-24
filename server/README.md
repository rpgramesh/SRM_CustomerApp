# One multi-tenant payment server (Stripe TEST only)

Live URL: https://delhinights-payments.vercel.app
Vercel project `delhinights-payments`, Root Directory `server`, linked to
`rpgramesh/SRM_CustomerApp`. One deployment serves both businesses:

- Delhi Nights: `https://delhinights-payments.vercel.app/delhi/...`
- Kisaan Foods: `https://delhinights-payments.vercel.app/kisaan/...`
- Unprefixed routes remain Delhi for backward compatibility.

Each tenant has separate Stripe keys, webhook secret, Firebase project
and CORS origins. For testing both may use the same Stripe test account
values in their prefixed variables. Before live money, each client
should use their own Stripe account (their money, fees, refunds and
payouts stay separate); only env values change.

## Environment variables (names only)

Vercel -> delhinights-payments -> Settings -> Environment Variables ->
Production, Sensitive where offered, then redeploy. Never paste values
in chat or code.

Delhi (legacy unprefixed STRIPE_... names also still work):
- DELHI_STRIPE_PUBLISHABLE_KEY (pk_test_...)
- DELHI_STRIPE_SECRET_KEY (sk_test_...)
- DELHI_STRIPE_WEBHOOK_SECRET (whsec_...)
- GOOGLE_PLACES_API_KEY, GOOGLE_PLACE_ID (Delhi reviews)

Kisaan:
- KISAAN_STRIPE_PUBLISHABLE_KEY (pk_test_...)
- KISAAN_STRIPE_SECRET_KEY (sk_test_...)
- KISAAN_STRIPE_WEBHOOK_SECRET (whsec_...)

Optional: DELHI_/KISAAN_ FIREBASE_PROJECT_ID, ALLOWED_ORIGINS,
STRIPE_CONNECT_ACCOUNT.

## Webhooks (Stripe test mode, one per tenant/account)

- Delhi endpoint: https://delhinights-payments.vercel.app/delhi/webhook
- Kisaan endpoint: https://delhinights-payments.vercel.app/kisaan/webhook
Events: checkout.session.completed, payment_intent.succeeded,
payment_intent.payment_failed, charge.refunded.

Live keys are rejected. Do not enable live money until server-side
order confirmation (Firebase service account / Cloud Function) and
client Stripe account approval are in place.

AU domestic test Visa: 4000 0003 6000 0006, any future expiry/CVC.
