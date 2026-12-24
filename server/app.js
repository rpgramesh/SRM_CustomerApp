import express from 'express';
import cors from 'cors';
import dotenv from 'dotenv';
import Stripe from 'stripe';
import crypto from 'crypto';

dotenv.config();

const app = express();
app.disable('x-powered-by');

// One multi-tenant payment server for Delhi Nights and Kisaan Foods.
// Routes: /delhi/... and /kisaan/... . Unprefixed routes remain Delhi
// for backward compatibility. Each tenant has separate Stripe keys,
// webhook secret, Firebase project and CORS origins. Later, each
// client should use their own Stripe account; only the env values
// change, the server code stays one deployment.
function tenantConfig(id, label, prefix, legacy, firebaseProject, origins) {
  const env = (name) =>
    process.env[prefix + name] || (legacy ? process.env[name] : '') || '';
  const publishableKey = env('STRIPE_PUBLISHABLE_KEY');
  const secretKey = env('STRIPE_SECRET_KEY');
  const publishableIsTest = publishableKey.startsWith('pk_test_');
  const secretIsTest =
    secretKey.startsWith('sk_test_') || secretKey.startsWith('rk_test_');
  return {
    id,
    label,
    prefix,
    publishableKey,
    publishableIsTest,
    secretIsTest,
    stripe: secretIsTest ? new Stripe(secretKey) : null,
    webhookSecret: env('STRIPE_WEBHOOK_SECRET'),
    connectAccount: env('STRIPE_CONNECT_ACCOUNT'),
    firebaseProjectId: env('FIREBASE_PROJECT_ID') || firebaseProject,
    origins: new Set([
      ...origins,
      ...(env('ALLOWED_ORIGINS') || '')
        .split(',')
        .map((value) => value.trim())
        .filter(Boolean),
    ]),
  };
}

const tenants = {
  delhi: tenantConfig(
    'delhi',
    'Delhi Nights',
    'DELHI_',
    true,
    'delhinightsapps',
    [
      'https://delhinight.vercel.app',
      'https://delhinightspos.vercel.app',
      'http://localhost:7357',
      'http://localhost:7358',
      'http://127.0.0.1:7357',
      'http://127.0.0.1:7358',
    ],
  ),
  kisaan: tenantConfig(
    'kisaan',
    'Kisaan Foods',
    'KISAAN_',
    false,
    'groceriesapps',
    [
      'https://groceriescustomerapp.vercel.app',
      'https://groceriespos.vercel.app',
      'http://localhost:7360',
      'http://localhost:7361',
      'http://127.0.0.1:7360',
      'http://127.0.0.1:7361',
    ],
  ),
};

app.use((req, res, next) => {
  const match = req.url.match(/^\/(delhi|kisaan)(?=\/|\?|$)/);
  req.tenant = match ? tenants[match[1]] : tenants.delhi;
  if (match) {
    req.url = req.url.slice(match[0].length) || '/';
    if (req.url.startsWith('?')) req.url = '/' + req.url;
  }
  next();
});

app.use(
  cors({
    origin(origin, callback) {
      // Tenant is not known inside the cors origin callback, so allow
      // any tenant origin here; the tenant middleware below rejects a
      // browser origin that belongs to the other tenant.
      const allowed = Object.values(tenants).some((tenant) =>
        tenant.origins.has(origin),
      );
      if (!origin || allowed) return callback(null, true);
      return callback(new Error('Origin not allowed'));
    },
    methods: ['GET', 'POST', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization', 'Idempotency-Key'],
  }),
);
app.use((req, res, next) => {
  const origin = req.headers.origin;
  if (origin && !req.tenant.origins.has(origin)) {
    return res.status(403).json({ error: 'Origin not allowed for this tenant.' });
  }
  res.set({
    'X-Content-Type-Options': 'nosniff',
    'Referrer-Policy': 'no-referrer',
    'Cache-Control': 'no-store',
  });
  next();
});

function requireStripe(req, res) {
  const tenant = req.tenant;
  if (!tenant.stripe || !tenant.publishableIsTest) {
    res.status(503).json({
      error:
        'Stripe test mode is not configured for ' + tenant.label + '. ' +
        'Add ' + tenant.prefix + 'STRIPE_PUBLISHABLE_KEY (pk_test_...) and ' +
        tenant.prefix + 'STRIPE_SECRET_KEY (sk_test_...) in Vercel project ' +
        'delhinights-payments Environment Variables and redeploy.',
      configured: false,
      mode: 'test',
      tenant: tenant.id,
    });
    return false;
  }
  return true;
}

// Webhook MUST receive the exact raw body, so it is registered before JSON parsing.
app.post('/webhook', express.raw({ type: '*/*', limit: '1mb' }), (req, res) => {
  if (!requireStripe(req, res)) return;
  if (!req.tenant.webhookSecret) {
    return res.status(503).json({ error: req.tenant.prefix + 'STRIPE_WEBHOOK_SECRET is not configured.' });
  }
  let event;
  try {
    event = req.tenant.stripe.webhooks.constructEvent(
      req.body,
      req.headers['stripe-signature'],
      req.tenant.webhookSecret,
    );
  } catch (err) {
    return res.status(400).json({ error: 'Webhook signature verification failed.' });
  }
  // No filesystem on serverless. Verification is real; order confirmation in
  // Firestore still needs a Firebase service account / Cloud Function before
  // live money. Never log the full event or customer details.
  console.log('Stripe webhook verified:', req.tenant.id, event.type, event.id);
  return res.json({ received: true, tenant: req.tenant.id, type: event.type });
});

app.use(express.json({ limit: '256kb' }));

function tenantStatus(tenant) {
  return {
    tenant: tenant.id,
    service: tenant.label + ' payments',
    mode: 'test',
    stripeConfigured: Boolean(tenant.stripe && tenant.publishableIsTest),
    webhookConfigured: Boolean(tenant.webhookSecret),
    firebaseProjectId: tenant.firebaseProjectId,
  };
}

app.get('/', (req, res) => {
  // Unprefixed root keeps the old Delhi fields for backward
  // compatibility and adds both tenant statuses.
  res.json({
    ok: true,
    service: 'SRM multi-tenant payments',
    mode: 'test',
    stripeConfigured: tenantStatus(tenants.delhi).stripeConfigured,
    webhookConfigured: tenantStatus(tenants.delhi).webhookConfigured,
    googleReviewsConfigured: Boolean(
      process.env.GOOGLE_PLACES_API_KEY && process.env.GOOGLE_PLACE_ID,
    ),
    tenants: {
      delhi: tenantStatus(tenants.delhi),
      kisaan: tenantStatus(tenants.kisaan),
    },
  });
});
app.get('/health', (req, res) =>
  res.json({ ok: true, mode: 'test', tenant: req.tenant.id }),
);
app.get('/status', (req, res) =>
  res.json({ ok: true, ...tenantStatus(req.tenant) }),
);

app.get('/config', (req, res) => {
  if (!req.tenant.publishableIsTest) {
    return res.status(503).json({
      error:
        'Stripe test publishable key is not configured for ' +
        req.tenant.label + '. Add ' + req.tenant.prefix +
        'STRIPE_PUBLISHABLE_KEY (pk_test_...) in Vercel and redeploy.',
      configured: false,
      mode: 'test',
      tenant: req.tenant.id,
    });
  }
  return res.json({
    publishableKey: req.tenant.publishableKey,
    mode: 'test',
    configured: true,
    tenant: req.tenant.id,
  });
});

// --- Firebase ID token verification (no service account needed) ---
let certCache = { at: 0, certs: null };
async function firebaseCerts() {
  if (certCache.certs && Date.now() - certCache.at < 3600000) return certCache.certs;
  const r = await fetch(
    'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com',
  );
  if (!r.ok) throw new Error('Could not fetch Firebase certs');
  certCache = { at: Date.now(), certs: await r.json() };
  return certCache.certs;
}
function b64urlJson(part) {
  return JSON.parse(
    Buffer.from(part.replace(/-/g, '+').replace(/_/g, '/'), 'base64').toString('utf8'),
  );
}
async function verifyFirebaseUser(req) {
  const FIREBASE_PROJECT_ID = req.tenant.firebaseProjectId;
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) return null;
  const token = header.slice(7);
  const parts = token.split('.');
  if (parts.length !== 3) throw new Error('Invalid sign-in token');
  const head = b64urlJson(parts[0]);
  const payload = b64urlJson(parts[1]);
  const now = Math.floor(Date.now() / 1000);
  if (payload.aud !== FIREBASE_PROJECT_ID) throw new Error('Invalid sign-in token audience');
  if (payload.iss !== 'https://securetoken.google.com/' + FIREBASE_PROJECT_ID) {
    throw new Error('Invalid sign-in token issuer');
  }
  if (!payload.sub || payload.exp <= now || payload.iat > now + 300) {
    throw new Error('Sign-in token expired');
  }
  const certs = await firebaseCerts();
  const cert = certs[head.kid];
  if (!cert) throw new Error('Unknown sign-in token key');
  const verifier = crypto.createVerify('RSA-SHA256');
  verifier.update(parts[0] + '.' + parts[1]);
  const ok = verifier.verify(
    cert,
    Buffer.from(parts[2].replace(/-/g, '+').replace(/_/g, '/'), 'base64'),
  );
  if (!ok) throw new Error('Invalid sign-in token signature');
  return { uid: payload.sub, email: payload.email || '', name: payload.name || '' };
}
async function requireUser(req, res) {
  try {
    const user = await verifyFirebaseUser(req);
    if (!user) {
      res.status(401).json({ error: 'Sign in to use saved cards.' });
      return null;
    }
    return user;
  } catch (e) {
    res.status(401).json({ error: String(e.message || e) });
    return null;
  }
}
async function requireManager(req, res) {
  const user = await requireUser(req, res);
  if (!user) return null;
  try {
    const token = (req.headers.authorization || '').slice(7);
    const r = await fetch(
      'https://firestore.googleapis.com/v1/projects/' + req.tenant.firebaseProjectId +
        '/databases/(default)/documents/staff/' + encodeURIComponent(user.uid),
      { headers: { Authorization: 'Bearer ' + token } },
    );
    if (!r.ok) {
      res.status(403).json({ error: 'Manager access required.' });
      return null;
    }
    const doc = await r.json();
    const role = doc.fields?.role?.stringValue || '';
    if (role !== 'manager' && role !== 'admin') {
      res.status(403).json({ error: 'Manager access required.' });
      return null;
    }
    return { ...user, role };
  } catch (e) {
    res.status(403).json({ error: 'Could not verify manager access.' });
    return null;
  }
}

async function stripeCustomerFor(req, user) {
  const stripe = req.tenant.stripe;
  const found = await req.tenant.stripe.customers.search({
    query: "metadata['firebaseUid']:'" + user.uid + "'",
    limit: 1,
  });
  if (found.data.length) return found.data[0];
  return req.tenant.stripe.customers.create({
    email: user.email || undefined,
    name: user.name || undefined,
    metadata: { firebaseUid: user.uid, tenant: req.tenant.id },
  });
}
function cardJson(m, defaultId) {
  return {
    id: m.id,
    brand: m.card?.brand || 'card',
    last4: m.card?.last4 || '',
    expMonth: m.card?.exp_month || 0,
    expYear: m.card?.exp_year || 0,
    isDefault: m.id === defaultId,
  };
}
async function ownedCard(req, customer, paymentMethodId) {
  const methods = await req.tenant.stripe.paymentMethods.list({ customer: customer.id, type: 'card' });
  return methods.data.find((m) => m.id === paymentMethodId) || null;
}

app.get('/saved-cards', async (req, res) => {
  if (!requireStripe(req, res)) return;
  const user = await requireUser(req, res);
  if (!user) return;
  try {
    const customer = await stripeCustomerFor(req, user);
    const methods = await req.tenant.stripe.paymentMethods.list({ customer: customer.id, type: 'card' });
    const defaultId = customer.invoice_settings?.default_payment_method || null;
    res.json({ cards: methods.data.map((m) => cardJson(m, defaultId)) });
  } catch (e) {
    res.status(400).json({ error: String(e.message || e) });
  }
});

app.post('/setup-intent', async (req, res) => {
  if (!requireStripe(req, res)) return;
  const user = await requireUser(req, res);
  if (!user) return;
  try {
    const customer = await stripeCustomerFor(req, user);
    const si = await req.tenant.stripe.setupIntents.create({
      customer: customer.id,
      usage: 'off_session',
      payment_method_types: ['card'],
    });
    res.json({ client_secret: si.client_secret });
  } catch (e) {
    res.status(400).json({ error: String(e.message || e) });
  }
});

app.post('/saved-cards/default', async (req, res) => {
  if (!requireStripe(req, res)) return;
  const user = await requireUser(req, res);
  if (!user) return;
  try {
    const customer = await stripeCustomerFor(req, user);
    const card = await ownedCard(req, customer, req.body?.paymentMethodId);
    if (!card) return res.status(404).json({ error: 'Card not found.' });
    await req.tenant.stripe.customers.update(customer.id, {
      invoice_settings: { default_payment_method: card.id },
    });
    return res.json({ ok: true });
  } catch (e) {
    return res.status(400).json({ error: String(e.message || e) });
  }
});

app.delete('/saved-cards/:id', async (req, res) => {
  if (!requireStripe(req, res)) return;
  const user = await requireUser(req, res);
  if (!user) return;
  try {
    const customer = await stripeCustomerFor(req, user);
    const card = await ownedCard(req, customer, req.params.id);
    if (!card) return res.status(404).json({ error: 'Card not found.' });
    await req.tenant.stripe.paymentMethods.detach(card.id);
    return res.json({ ok: true });
  } catch (e) {
    return res.status(400).json({ error: String(e.message || e) });
  }
});

// --- Admin payments / refunds: manager/admin only ---
app.get('/admin/payments', async (req, res) => {
  if (!requireStripe(req, res)) return;
  const user = await requireManager(req, res);
  if (!user) return;
  try {
    const range = String(req.query.range || '7d');
    const now = new Date();
    let from;
    if (range === 'today') from = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    else if (range === 'month') from = new Date(now.getFullYear(), now.getMonth(), 1);
    else from = new Date(now.getTime() - 7 * 86400000);
    const [balance, payouts, charges, refunds, account] = await Promise.all([
      req.tenant.stripe.balance.retrieve(),
      req.tenant.stripe.payouts.list({ limit: 10 }),
      req.tenant.stripe.charges.list({ limit: 50, expand: ['data.balance_transaction'] }),
      req.tenant.stripe.refunds.list({ limit: 20 }),
      req.tenant.stripe.accounts.retrieve().catch(() => null),
    ]);
    const sum = (arr) => arr.reduce((a, b) => a + (b.amount || 0), 0);
    const inRange = charges.data.filter(
      (c) => c.created * 1000 >= from.getTime() && c.status === 'succeeded',
    );
    const gross = sum(inRange);
    const fees = inRange.reduce((a, c) => a + (c.balance_transaction?.fee || 0), 0);
    const refunded = inRange.reduce((a, c) => a + (c.amount_refunded || 0), 0);
    res.json({
      mode: 'test',
      currency: 'aud',
      available: sum(balance.available.filter((b) => b.currency === 'aud')),
      pending: sum(balance.pending.filter((b) => b.currency === 'aud')),
      payoutSchedule: account?.settings?.payouts?.schedule || null,
      summary: { gross, fees, refunds: refunded, net: gross - fees - refunded, count: inRange.length },
      payouts: payouts.data.map((p) => ({
        id: p.id, amount: p.amount, status: p.status,
        arrivalDate: p.arrival_date, created: p.created,
      })),
      charges: charges.data.map((c) => ({
        id: c.id, amount: c.amount, amountRefunded: c.amount_refunded,
        fee: c.balance_transaction?.fee ?? null,
        net: c.balance_transaction?.net ?? null,
        status: c.status, created: c.created,
        email: c.billing_details?.email || c.receipt_email || '',
        name: c.billing_details?.name || '',
        brand: c.payment_method_details?.card?.brand || '',
        last4: c.payment_method_details?.card?.last4 || '',
        country: c.payment_method_details?.card?.country || '',
        reference: c.metadata?.orderId || c.metadata?.reservationId || c.metadata?.giftCardCode || '',
      })),
      refunds: refunds.data.map((r) => ({
        id: r.id, amount: r.amount, status: r.status,
        created: r.created, chargeId: r.charge, reason: r.reason || '',
      })),
    });
  } catch (e) {
    res.status(400).json({ error: String(e.message || e) });
  }
});

app.post('/admin/refunds', async (req, res) => {
  if (!requireStripe(req, res)) return;
  const user = await requireManager(req, res);
  if (!user) return;
  try {
    const { chargeId, paymentIntentId, amountCents, reason, idempotencyKey } = req.body || {};
    if (!chargeId && !paymentIntentId) {
      return res.status(400).json({ error: 'Charge or PaymentIntent required.' });
    }
    const charge = chargeId
      ? await req.tenant.stripe.charges.retrieve(chargeId)
      : (await req.tenant.stripe.charges.list({
          payment_intent: paymentIntentId,
          limit: 1,
        })).data[0];
    if (!charge) return res.status(404).json({ error: 'Charge not found.' });
    const refundable = charge.amount - charge.amount_refunded;
    const amount = amountCents ? Math.round(amountCents) : refundable;
    if (amount <= 0 || amount > refundable) {
      return res.status(400).json({
        error: 'Refund amount must be between A$0.01 and A$' + (refundable / 100).toFixed(2) + '.',
      });
    }
    const allowedReasons = ['duplicate', 'fraudulent', 'requested_by_customer'];
    const refund = await req.tenant.stripe.refunds.create(
      {
        charge: charge.id,
        amount,
        reason: allowedReasons.includes(reason) ? reason : 'requested_by_customer',
        metadata: { refundedBy: user.uid, tenant: req.tenant.id },
      },
      idempotencyKey ? { idempotencyKey: String(idempotencyKey).slice(0, 255) } : undefined,
    );
    return res.json({
      id: refund.id, amount: refund.amount, status: refund.status,
      reference: charge.metadata?.orderId || '',
    });
  } catch (e) {
    return res.status(400).json({ error: String(e.message || e) });
  }
});

// --- Google Places reviews (latest 5), best-effort in-memory cache ---
let googleReviewsCache = { at: 0, data: null };
app.get('/google-reviews', async (req, res) => {
  if (req.tenant.id !== 'delhi') return res.status(404).json({ error: 'Google reviews are Delhi only.' });
  const apiKey = process.env.GOOGLE_PLACES_API_KEY || '';
  const placeId = process.env.GOOGLE_PLACE_ID || '';
  if (!apiKey || !placeId) {
    return res.json({
      configured: false, rating: null, total: 0, reviews: [], photos: [],
      message: 'Google reviews not configured yet. Add GOOGLE_PLACES_API_KEY and ' +
        'GOOGLE_PLACE_ID in Vercel Environment Variables and redeploy.',
    });
  }
  if (googleReviewsCache.data && Date.now() - googleReviewsCache.at < 6 * 3600000) {
    return res.json(googleReviewsCache.data);
  }
  try {
    const url = 'https://places.googleapis.com/v1/places/' + encodeURIComponent(placeId);
    const r = await fetch(url, {
      headers: {
        'X-Goog-Api-Key': apiKey,
        'X-Goog-FieldMask': 'displayName,rating,userRatingCount,reviews,googleMapsUri,photos',
      },
    });
    const data = await r.json();
    if (!r.ok) {
      return res.status(502).json({
        configured: true,
        error: data.error?.message || 'Google reviews unavailable.',
      });
    }
    const out = {
      configured: true,
      name: data.displayName?.text || 'Delhi Nights',
      rating: data.rating || null,
      total: data.userRatingCount || 0,
      googleMapsUri: data.googleMapsUri || '',
      photos: (data.photos || []).slice(0, 5).map((ph) => ph.name),
      reviews: (data.reviews || []).slice(0, 5).map((rev) => ({
        author: rev.authorAttribution?.displayName || 'Google user',
        photo: rev.authorAttribution?.photoUri || '',
        rating: rev.rating || 0,
        text: rev.text?.text || rev.originalText?.text || '',
        relativeTime: rev.relativePublishTimeDescription || '',
      })),
    };
    googleReviewsCache = { at: Date.now(), data: out };
    return res.json(out);
  } catch (e) {
    return res.status(502).json({ configured: true, error: 'Google reviews unavailable.' });
  }
});

const googlePhotoCache = new Map();
app.get('/google-photo', async (req, res) => {
  if (req.tenant.id !== 'delhi') return res.status(404).end();
  const apiKey = process.env.GOOGLE_PLACES_API_KEY || '';
  const name = String(req.query.name || '');
  if (!apiKey || !name.startsWith('places/') || !name.includes('/photos/')) {
    return res.status(400).end();
  }
  const cached = googlePhotoCache.get(name);
  if (cached && Date.now() - cached.at < 6 * 3600000) {
    res.set('Content-Type', cached.type);
    res.set('Cache-Control', 'public, max-age=3600');
    return res.send(cached.body);
  }
  try {
    const url = 'https://places.googleapis.com/v1/' + name +
      '/media?maxWidthPx=800&key=' + encodeURIComponent(apiKey);
    const r = await fetch(url);
    if (!r.ok) return res.status(502).end();
    const body = Buffer.from(await r.arrayBuffer());
    const type = r.headers.get('content-type') || 'image/jpeg';
    googlePhotoCache.set(name, { at: Date.now(), body, type });
    res.set('Content-Type', type);
    res.set('Cache-Control', 'public, max-age=3600');
    return res.send(body);
  } catch (e) {
    return res.status(502).end();
  }
});

// --- Payment intents ---
function validAmount(amount) {
  // AUD cents. A$0.50 minimum, A$5,000 test-mode safety cap.
  return Number.isInteger(amount) && amount >= 50 && amount <= 500000;
}
function cleanMetadata(req, body) {
  const out = { tenant: req.tenant.id };
  for (const key of ['orderId', 'reservationId', 'giftCardCode', 'branchId']) {
    if (body?.[key]) out[key] = String(body[key]).slice(0, 200);
  }
  if (body?.metadata && typeof body.metadata === 'object') {
    for (const [k, v] of Object.entries(body.metadata).slice(0, 10)) {
      out[String(k).slice(0, 40)] = String(v).slice(0, 500);
    }
  }
  return out;
}
function idempotencyOptions(req) {
  const key = req.headers['idempotency-key'] || req.body?.idempotencyKey;
  return key ? { idempotencyKey: String(key).slice(0, 255) } : undefined;
}

app.post('/payment-intents', async (req, res) => {
  if (!requireStripe(req, res)) return;
  try {
    const {
      amount, currency, customer_email, customer_name, paymentMethodId, saveCard,
    } = req.body || {};
    if (!validAmount(amount)) {
      return res.status(400).json({ error: 'Amount must be AUD cents between 50 and 500000.' });
    }
    if (String(currency || 'aud').toLowerCase() !== 'aud') {
      return res.status(400).json({ error: 'Only AUD payments are supported.' });
    }
    let customer = null;
    const authUser = await verifyFirebaseUser(req).catch(() => null);
    if (authUser) customer = await stripeCustomerFor(req, authUser);
    else if (paymentMethodId || saveCard) {
      return res.status(401).json({ error: 'Sign in to use or save a card.' });
    } else {
      customer = await req.tenant.stripe.customers.create({
        email: customer_email || undefined,
        name: customer_name || undefined,
      });
    }
    const params = {
      amount,
      currency: 'aud',
      automatic_payment_methods: { enabled: true, allow_redirects: 'never' },
      customer: customer.id,
      metadata: cleanMetadata(req, req.body),
    };
    const receiptEmail = (authUser?.email || customer_email || '').trim();
    if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(receiptEmail)) {
      params.receipt_email = receiptEmail;
    }
    if (paymentMethodId) {
      const card = await ownedCard(req, customer, paymentMethodId);
      if (!card) return res.status(404).json({ error: 'Saved card not found.' });
      params.payment_method = card.id;
      params.payment_method_types = ['card'];
      delete params.automatic_payment_methods;
    } else if (saveCard) {
      params.setup_future_usage = 'off_session';
    }
    if (req.tenant.connectAccount) params.transfer_data = { destination: req.tenant.connectAccount };
    const pi = await req.tenant.stripe.paymentIntents.create(params, idempotencyOptions(req));
    return res.json({ id: pi.id, client_secret: pi.client_secret, customer: customer.id });
  } catch (e) {
    return res.status(400).json({ error: String(e.message || e) });
  }
});

app.post('/create-payment-sheet', async (req, res) => {
  if (!requireStripe(req, res)) return;
  try {
    const { amount, currency, customer_email, customer_name } = req.body || {};
    if (!validAmount(amount)) {
      return res.status(400).json({ error: 'Amount must be AUD cents between 50 and 500000.' });
    }
    if (String(currency || 'aud').toLowerCase() !== 'aud') {
      return res.status(400).json({ error: 'Only AUD payments are supported.' });
    }
    const authUser = await verifyFirebaseUser(req).catch(() => null);
    const customer = authUser
      ? await stripeCustomerFor(req, authUser)
      : await req.tenant.stripe.customers.create({
          email: customer_email || undefined,
          name: customer_name || undefined,
        });
    const ephemeralKey = await req.tenant.stripe.ephemeralKeys.create(
      { customer: customer.id },
      { apiVersion: '2024-06-20' },
    );
    const params = {
      amount,
      currency: 'aud',
      automatic_payment_methods: { enabled: true, allow_redirects: 'never' },
      customer: customer.id,
      metadata: cleanMetadata(req, req.body),
    };
    const receiptEmail = (authUser?.email || customer_email || '').trim();
    if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(receiptEmail)) {
      params.receipt_email = receiptEmail;
    }
    if (req.tenant.connectAccount) params.transfer_data = { destination: req.tenant.connectAccount };
    const paymentIntent = await req.tenant.stripe.paymentIntents.create(params, idempotencyOptions(req));
    return res.json({
      paymentIntent: paymentIntent.client_secret,
      ephemeralKey: ephemeralKey.secret,
      customer: customer.id,
    });
  } catch (e) {
    return res.status(400).json({ error: String(e.message || e) });
  }
});

// Embedded Stripe Payment Element (Kisaan website; Delhi may use it
// too). The card form is Stripe's iframe inside the tenant website,
// so card numbers never touch Flutter, Firestore or this server. The
// client confirms with Stripe.js, then asks this server to verify the
// PaymentIntent before any order is marked paid.
app.post('/create-embedded-payment-intent', async (req, res) => {
  if (!requireStripe(req, res)) return;
  let user = null;
  try {
    user = await verifyFirebaseUser(req);
  } catch (e) {
    return res.status(401).json({ error: String(e.message || e) });
  }
  const amountCents = Math.round(Number(req.body?.amountCents || 0));
  const orderId = String(req.body?.orderId || '').trim().slice(0, 80);
  const branchId = String(req.body?.branchId || '').trim().slice(0, 40);
  const customerEmail = String(
    user?.email || req.body?.customerEmail || '',
  ).trim().slice(0, 120);
  const customerName = String(
    user?.name || req.body?.customerName || '',
  ).trim().slice(0, 120);
  if (!validAmount(amountCents)) {
    return res.status(400).json({ error: 'Amount must be A$0.50 to A$5,000.' });
  }
  if (!orderId) {
    return res.status(400).json({ error: 'Missing order reference.' });
  }
  const metadata = {
    tenant: req.tenant.id,
    orderId,
    branchId,
    firebaseUid: user?.uid || 'guest',
    source: 'embedded_payment_element',
  };
  try {
    let customer = null;
    if (user) {
      customer = await stripeCustomerFor(req, user);
    } else if (customerEmail || customerName) {
      customer = await req.tenant.stripe.customers.create({
        email: customerEmail || undefined,
        name: customerName || undefined,
        metadata: { tenant: req.tenant.id, source: 'embedded_guest' },
      });
    }
    const params = {
      amount: amountCents,
      currency: 'aud',
      payment_method_types: ['card'],
      description: req.tenant.label + ' pickup order',
      metadata,
    };
    if (customer) params.customer = customer.id;
    if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(customerEmail)) {
      params.receipt_email = customerEmail;
    }
    if (req.tenant.connectAccount) {
      params.transfer_data = { destination: req.tenant.connectAccount };
    }
    const intent = await req.tenant.stripe.paymentIntents.create(
      params,
      idempotencyOptions(req),
    );
    return res.json({
      paymentIntentId: intent.id,
      clientSecret: intent.client_secret,
      publishableKey: req.tenant.publishableKey,
      amountTotal: intent.amount,
      currency: intent.currency,
      orderId,
      branchId,
      mode: 'test',
      tenant: req.tenant.id,
    });
  } catch (e) {
    return res.status(502).json({
      error: 'Stripe could not start embedded payment: ' +
        String(e.message || e),
    });
  }
});

app.get('/payment-intent/:id', async (req, res) => {
  if (!requireStripe(req, res)) return;
  try {
    const intent = await req.tenant.stripe.paymentIntents.retrieve(
      req.params.id,
    );
    if (intent.metadata?.tenant && intent.metadata.tenant !== req.tenant.id) {
      return res.status(404).json({
        error: 'Payment not found for this tenant.',
      });
    }
    return res.json({
      paymentIntentId: intent.id,
      status: intent.status,
      paid: intent.status === 'succeeded',
      amountTotal: intent.amount,
      amountReceived: intent.amount_received,
      currency: intent.currency,
      orderId: intent.metadata?.orderId || null,
      branchId: intent.metadata?.branchId || null,
      mode: 'test',
      tenant: req.tenant.id,
    });
  } catch (e) {
    return res.status(404).json({
      error: 'Payment not found: ' + String(e.message || e),
    });
  }
});

// Stripe hosted Checkout remains the native-app fallback. Card entry
// happens on Stripe. Return URLs must belong to the tenant origin list.
function allowedReturnUrl(req, value) {
  try {
    const url = new URL(String(value || ''));
    return req.tenant.origins.has(url.origin) ? url.toString() : null;
  } catch (_) {
    return null;
  }
}

app.post('/create-checkout-session', async (req, res) => {
  if (!requireStripe(req, res)) return;
  let user = null;
  try {
    user = await verifyFirebaseUser(req);
  } catch (e) {
    return res.status(401).json({ error: String(e.message || e) });
  }
  const amountCents = Math.round(Number(req.body?.amountCents || 0));
  const orderId = String(req.body?.orderId || '').trim().slice(0, 80);
  const branchId = String(req.body?.branchId || '').trim().slice(0, 40);
  const successUrl = allowedReturnUrl(req, req.body?.successUrl);
  const cancelUrl = allowedReturnUrl(req, req.body?.cancelUrl);
  if (!validAmount(amountCents)) {
    return res.status(400).json({ error: 'Amount must be A$0.50 to A$5,000.' });
  }
  if (!orderId || !successUrl || !cancelUrl) {
    return res.status(400).json({ error: 'Missing order or return URL.' });
  }
  const metadata = {
    tenant: req.tenant.id,
    orderId,
    branchId,
    firebaseUid: user?.uid || 'guest',
  };
  try {
    const session = await req.tenant.stripe.checkout.sessions.create(
      {
        mode: 'payment',
        payment_method_types: ['card'],
        customer_email:
          user?.email || String(req.body?.customerEmail || '').trim().slice(0, 120) || undefined,
        line_items: [
          {
            quantity: 1,
            price_data: {
              currency: 'aud',
              unit_amount: amountCents,
              product_data: {
                name: req.tenant.label + ' pickup order',
                description: 'Pickup - ' + branchId,
              },
            },
          },
        ],
        metadata,
        payment_intent_data: { metadata },
        success_url: successUrl,
        cancel_url: cancelUrl,
      },
      idempotencyOptions(req),
    );
    return res.json({ sessionId: session.id, url: session.url, mode: 'test', tenant: req.tenant.id });
  } catch (e) {
    return res.status(502).json({
      error: 'Stripe could not create the checkout session: ' + String(e.message || e),
    });
  }
});

app.get('/checkout-session/:id', async (req, res) => {
  if (!requireStripe(req, res)) return;
  try {
    const session = await req.tenant.stripe.checkout.sessions.retrieve(req.params.id, {
      expand: ['payment_intent'],
    });
    if (session.metadata?.tenant && session.metadata.tenant !== req.tenant.id) {
      return res.status(404).json({ error: 'Checkout session not found for this tenant.' });
    }
    const intent =
      session.payment_intent && typeof session.payment_intent === 'object'
        ? session.payment_intent
        : null;
    return res.json({
      sessionId: session.id,
      status: session.status,
      paymentStatus: session.payment_status,
      paid: session.payment_status === 'paid' && intent?.status === 'succeeded',
      paymentIntentId: intent?.id || session.payment_intent || null,
      amountTotal: session.amount_total,
      currency: session.currency,
      orderId: session.metadata?.orderId || null,
      branchId: session.metadata?.branchId || null,
      mode: 'test',
      tenant: req.tenant.id,
    });
  } catch (e) {
    return res.status(404).json({ error: 'Checkout session not found: ' + String(e.message || e) });
  }
});

// Legacy lookup endpoints: signed-in user only, own email only.
app.get('/payments', async (req, res) => {
  if (!requireStripe(req, res)) return;
  const user = await requireUser(req, res);
  if (!user) return;
  try {
    const customer = await stripeCustomerFor(req, user);
    const intents = await req.tenant.stripe.paymentIntents.list({ customer: customer.id, limit: 10 });
    res.json({
      payments: intents.data.map((i) => ({
        id: i.id, amount: i.amount, currency: i.currency,
        status: i.status, created: i.created,
      })),
    });
  } catch (e) {
    res.status(400).json({ error: String(e.message || e) });
  }
});

app.get('/payment-methods', async (req, res) => {
  if (!requireStripe(req, res)) return;
  const user = await requireUser(req, res);
  if (!user) return;
  try {
    const customer = await stripeCustomerFor(req, user);
    const methods = await req.tenant.stripe.paymentMethods.list({ customer: customer.id, type: 'card' });
    const now = new Date();
    res.json({
      methods: methods.data.map((m) => ({
        id: m.id,
        brand: m.card?.brand || 'card',
        last4: m.card?.last4 || '',
        exp_month: m.card?.exp_month || 0,
        exp_year: m.card?.exp_year || 0,
        name: m.billing_details?.name || user.email,
        status: (m.card?.exp_year || 0) < now.getFullYear() ||
          ((m.card?.exp_year || 0) === now.getFullYear() &&
            (m.card?.exp_month || 0) < now.getMonth() + 1)
          ? 'expired'
          : 'active',
      })),
    });
  } catch (e) {
    res.status(400).json({ error: String(e.message || e) });
  }
});

app.use((req, res) => res.status(404).json({ error: 'Payment server route not found.' }));
app.use((err, req, res, next) => {
  if (err?.message === 'Origin not allowed') {
    return res.status(403).json({ error: 'Origin not allowed.' });
  }
  console.error('Payment server error:', err?.message || err);
  return res.status(500).json({ error: 'Payment server error.' });
});

export default app;
