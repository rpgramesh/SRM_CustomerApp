import express from 'express';
import cors from 'cors';
import bodyParser from 'body-parser';
import morgan from 'morgan';
import fs from 'fs';
import path from 'path';
import dotenv from 'dotenv';
import Stripe from 'stripe';
import crypto from 'crypto';

dotenv.config();

const app = express();
const logDir = path.join(process.cwd(), 'server', 'logs');
fs.mkdirSync(logDir, { recursive: true });
const accessLogStream = fs.createWriteStream(path.join(logDir, 'payments.log'), { flags: 'a' });

app.use(cors());
app.use(bodyParser.json({ type: '*/*' }));
app.use(morgan('combined', { stream: accessLogStream }));
app.use(express.static(path.join(process.cwd(), 'server', 'public')));

const secretKey = process.env.STRIPE_SECRET_KEY || '';
const publishableKey = process.env.STRIPE_PUBLISHABLE_KEY || '';
const webhookSecret = process.env.STRIPE_WEBHOOK_SECRET || '';
const connectAccount = process.env.STRIPE_CONNECT_ACCOUNT || '';

const stripe = new Stripe(secretKey);


// --- Saved cards: verify Firebase ID token, never trust client uid ---
const FIREBASE_PROJECT_ID = process.env.FIREBASE_PROJECT_ID || 'delhinightsapps';
let _certCache = { at: 0, certs: null };
async function firebaseCerts() {
  if (_certCache.certs && Date.now() - _certCache.at < 3600000) return _certCache.certs;
  const r = await fetch('https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com');
  if (!r.ok) throw new Error('Could not fetch Firebase certs');
  _certCache = { at: Date.now(), certs: await r.json() };
  return _certCache.certs;
}
function b64urlJson(part) {
  return JSON.parse(Buffer.from(part.replace(/-/g, '+').replace(/_/g, '/'), 'base64').toString('utf8'));
}
async function verifyFirebaseUser(req) {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) return null;
  const token = header.slice(7);
  const parts = token.split('.');
  if (parts.length !== 3) throw new Error('Invalid sign-in token');
  const head = b64urlJson(parts[0]);
  const payload = b64urlJson(parts[1]);
  const now = Math.floor(Date.now() / 1000);
  if (payload.aud !== FIREBASE_PROJECT_ID) throw new Error('Invalid sign-in token audience');
  if (payload.iss !== 'https://securetoken.google.com/' + FIREBASE_PROJECT_ID) throw new Error('Invalid sign-in token issuer');
  if (!payload.sub || payload.exp <= now || payload.iat > now + 300) throw new Error('Sign-in token expired');
  const certs = await firebaseCerts();
  const cert = certs[head.kid];
  if (!cert) throw new Error('Unknown sign-in token key');
  const verifier = crypto.createVerify('RSA-SHA256');
  verifier.update(parts[0] + '.' + parts[1]);
  const ok = verifier.verify(cert, Buffer.from(parts[2].replace(/-/g, '+').replace(/_/g, '/'), 'base64'));
  if (!ok) throw new Error('Invalid sign-in token signature');
  return { uid: payload.sub, email: payload.email || '', name: payload.name || '' };
}
async function requireUser(req, res) {
  try {
    const user = await verifyFirebaseUser(req);
    if (!user) { res.status(401).json({ error: 'Sign in to use saved cards.' }); return null; }
    return user;
  } catch (e) { res.status(401).json({ error: String(e.message || e) }); return null; }
}
async function stripeCustomerFor(user) {
  const found = await stripe.customers.search({ query: "metadata['firebaseUid']:'" + user.uid + "'", limit: 1 });
  if (found.data.length) return found.data[0];
  return stripe.customers.create({
    email: user.email || undefined,
    name: user.name || undefined,
    metadata: { firebaseUid: user.uid },
  });
}
function cardJson(m, defaultId) {
  return { id: m.id, brand: m.card?.brand || 'card', last4: m.card?.last4 || '',
    expMonth: m.card?.exp_month || 0, expYear: m.card?.exp_year || 0,
    isDefault: m.id === defaultId };
}
async function ownedCard(customer, paymentMethodId) {
  const methods = await stripe.paymentMethods.list({ customer: customer.id, type: 'card' });
  return methods.data.find((m) => m.id === paymentMethodId) || null;
}

app.get('/saved-cards', async (req, res) => {
  const user = await requireUser(req, res); if (!user) return;
  try {
    const customer = await stripeCustomerFor(user);
    const methods = await stripe.paymentMethods.list({ customer: customer.id, type: 'card' });
    const defaultId = customer.invoice_settings?.default_payment_method || null;
    res.json({ cards: methods.data.map((m) => cardJson(m, defaultId)) });
  } catch (e) { res.status(400).json({ error: String(e.message || e) }); }
});

app.post('/setup-intent', async (req, res) => {
  const user = await requireUser(req, res); if (!user) return;
  try {
    const customer = await stripeCustomerFor(user);
    const si = await stripe.setupIntents.create({
      customer: customer.id, usage: 'off_session', payment_method_types: ['card'],
    });
    res.json({ client_secret: si.client_secret });
  } catch (e) { res.status(400).json({ error: String(e.message || e) }); }
});

app.post('/saved-cards/default', async (req, res) => {
  const user = await requireUser(req, res); if (!user) return;
  try {
    const customer = await stripeCustomerFor(user);
    const card = await ownedCard(customer, req.body.paymentMethodId);
    if (!card) { res.status(404).json({ error: 'Card not found.' }); return; }
    await stripe.customers.update(customer.id, {
      invoice_settings: { default_payment_method: card.id },
    });
    res.json({ ok: true });
  } catch (e) { res.status(400).json({ error: String(e.message || e) }); }
});

app.delete('/saved-cards/:id', async (req, res) => {
  const user = await requireUser(req, res); if (!user) return;
  try {
    const customer = await stripeCustomerFor(user);
    const card = await ownedCard(customer, req.params.id);
    if (!card) { res.status(404).json({ error: 'Card not found.' }); return; }
    await stripe.paymentMethods.detach(card.id);
    res.json({ ok: true });
  } catch (e) { res.status(400).json({ error: String(e.message || e) }); }
});


// --- Admin Phase 5 Payments: manager/admin only ---
async function requireManager(req, res) {
  const user = await requireUser(req, res);
  if (!user) return null;
  try {
    const token = (req.headers.authorization || '').slice(7);
    const r = await fetch(
      'https://firestore.googleapis.com/v1/projects/' + FIREBASE_PROJECT_ID +
      '/databases/(default)/documents/staff/' + encodeURIComponent(user.uid),
      { headers: { Authorization: 'Bearer ' + token } });
    if (!r.ok) { res.status(403).json({ error: 'Manager access required.' }); return null; }
    const doc = await r.json();
    const role = doc.fields?.role?.stringValue || '';
    if (role !== 'manager' && role !== 'admin') {
      res.status(403).json({ error: 'Manager access required.' }); return null;
    }
    return { ...user, role };
  } catch (e) { res.status(403).json({ error: 'Could not verify manager access.' }); return null; }
}

app.get('/admin/payments', async (req, res) => {
  const user = await requireManager(req, res); if (!user) return;
  try {
    const range = String(req.query.range || '7d');
    const now = new Date();
    let from;
    if (range === 'today') from = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    else if (range === 'month') from = new Date(now.getFullYear(), now.getMonth(), 1);
    else from = new Date(now.getTime() - 7 * 86400000);
    const [balance, payouts, charges, refunds, account] = await Promise.all([
      stripe.balance.retrieve(),
      stripe.payouts.list({ limit: 10 }),
      stripe.charges.list({ limit: 50, expand: ['data.balance_transaction'] }),
      stripe.refunds.list({ limit: 20 }),
      stripe.accounts.retrieve().catch(() => null),
    ]);
    const sum = (arr) => arr.reduce((a, b) => a + (b.amount || 0), 0);
    const inRange = charges.data.filter((c) => c.created * 1000 >= from.getTime() && c.status === 'succeeded');
    const gross = sum(inRange);
    const fees = inRange.reduce((a, c) => a + (c.balance_transaction?.fee || 0), 0);
    const refunded = inRange.reduce((a, c) => a + (c.amount_refunded || 0), 0);
    res.json({
      mode: secretKey.startsWith('sk_live') ? 'live' : 'test',
      currency: 'aud',
      available: sum(balance.available.filter((b) => b.currency === 'aud')),
      pending: sum(balance.pending.filter((b) => b.currency === 'aud')),
      payoutSchedule: account?.settings?.payouts?.schedule || null,
      summary: { gross, fees, refunds: refunded, net: gross - fees - refunded, count: inRange.length },
      payouts: payouts.data.map((p) => ({ id: p.id, amount: p.amount, status: p.status,
        arrivalDate: p.arrival_date, created: p.created })),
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
      refunds: refunds.data.map((r) => ({ id: r.id, amount: r.amount, status: r.status,
        created: r.created, chargeId: r.charge, reason: r.reason || '' })),
    });
  } catch (e) { res.status(400).json({ error: String(e.message || e) }); }
});

app.post('/admin/refunds', async (req, res) => {
  const user = await requireManager(req, res); if (!user) return;
  try {
    const { chargeId, amountCents, reason, idempotencyKey } = req.body;
    if (!chargeId) { res.status(400).json({ error: 'Charge required.' }); return; }
    const charge = await stripe.charges.retrieve(chargeId);
    const refundable = charge.amount - charge.amount_refunded;
    const amount = amountCents ? Math.round(amountCents) : refundable;
    if (amount <= 0 || amount > refundable) {
      res.status(400).json({ error: 'Refund amount must be between A$0.01 and A$' + (refundable / 100).toFixed(2) + '.' });
      return;
    }
    const refund = await stripe.refunds.create(
      { charge: chargeId, amount, reason: reason || 'requested_by_customer',
        metadata: { refundedBy: user.uid } },
      idempotencyKey ? { idempotencyKey } : undefined);
    res.json({ id: refund.id, amount: refund.amount, status: refund.status,
      reference: charge.metadata?.orderId || '' });
  } catch (e) { res.status(400).json({ error: String(e.message || e) }); }
});


// --- Google Places reviews (latest 5), cached ---
let _googleReviewsCache = { at: 0, data: null };
app.get('/google-reviews', async (req, res) => {
  const apiKey = process.env.GOOGLE_PLACES_API_KEY || '';
  const placeId = process.env.GOOGLE_PLACE_ID || '';
  if (!apiKey || !placeId) {
    res.json({ configured: false, rating: null, total: 0, reviews: [],
      message: 'Google reviews not configured yet. Add GOOGLE_PLACES_API_KEY and GOOGLE_PLACE_ID to server .env and restart.' });
    return;
  }
  if (_googleReviewsCache.data && Date.now() - _googleReviewsCache.at < 6 * 3600000) {
    res.json(_googleReviewsCache.data); return;
  }
  try {
    const url = 'https://places.googleapis.com/v1/places/' + encodeURIComponent(placeId);
    const r = await fetch(url, { headers: {
      'X-Goog-Api-Key': apiKey,
      'X-Goog-FieldMask': 'displayName,rating,userRatingCount,reviews,googleMapsUri,photos',
    }});
    const data = await r.json();
    if (!r.ok) { res.status(502).json({ configured: true, error: data.error?.message || 'Google reviews unavailable.' }); return; }
    const out = { configured: true,
      name: data.displayName?.text || 'Delhi Nights',
      rating: data.rating || null, total: data.userRatingCount || 0,
      googleMapsUri: data.googleMapsUri || '',
      photos: (data.photos || []).slice(0, 5).map((ph) => ph.name),
      reviews: (data.reviews || []).slice(0, 5).map((rev) => ({
        author: rev.authorAttribution?.displayName || 'Google user',
        photo: rev.authorAttribution?.photoUri || '',
        rating: rev.rating || 0,
        text: rev.text?.text || rev.originalText?.text || '',
        relativeTime: rev.relativePublishTimeDescription || '',
      })) };
    _googleReviewsCache = { at: Date.now(), data: out };
    res.json(out);
  } catch (e) { res.status(502).json({ configured: true, error: 'Google reviews unavailable.' }); }
});


// Proxy Google place photo so API key stays server-side.
const _googlePhotoCache = new Map();
app.get('/google-photo', async (req, res) => {
  const apiKey = process.env.GOOGLE_PLACES_API_KEY || '';
  const name = String(req.query.name || '');
  if (!apiKey || !name.startsWith('places/') || !name.includes('/photos/')) { res.status(400).end(); return; }
  const cached = _googlePhotoCache.get(name);
  if (cached && Date.now() - cached.at < 6 * 3600000) {
    res.set('Content-Type', cached.type); res.send(cached.body); return;
  }
  try {
    const url = 'https://places.googleapis.com/v1/' + name + '/media?maxWidthPx=800&key=' + encodeURIComponent(apiKey);
    const r = await fetch(url);
    if (!r.ok) { res.status(502).end(); return; }
    const body = Buffer.from(await r.arrayBuffer());
    const type = r.headers.get('content-type') || 'image/jpeg';
    _googlePhotoCache.set(name, { at: Date.now(), body, type });
    res.set('Content-Type', type); res.send(body);
  } catch (e) { res.status(502).end(); }
});

app.get('/config', (req, res) => {
  if (!publishableKey) {
    res.status(503).json({
      error: 'Stripe publishable key is not configured. Set STRIPE_PUBLISHABLE_KEY and restart the server.',
    });
    return;
  }
  res.json({ publishableKey });
});

app.get('/checkout', (req, res) => {
  res.sendFile(path.join(process.cwd(), 'server', 'public', 'checkout.html'));
});

app.post('/payment-intents', async (req, res) => {
  if (!secretKey) {
    res.status(503).json({
      error: 'Stripe secret key is not configured. Set STRIPE_SECRET_KEY and restart the server.',
    });
    return;
  }
  try {
    const { amount, currency, customer_email, customer_name, paymentMethodId, saveCard } = req.body;
    let customer = null;
    const authUser = await verifyFirebaseUser(req).catch(() => null);
    if (authUser) customer = await stripeCustomerFor(authUser);
    else if (paymentMethodId || saveCard) {
      res.status(401).json({ error: 'Sign in to use or save a card.' });
      return;
    } else {
      customer = await stripe.customers.create({ email: customer_email, name: customer_name });
    }
    const params = {
      amount,
      currency,
      automatic_payment_methods: { enabled: true, allow_redirects: 'never' },
      customer: customer.id,
    };
    const receiptEmail = (authUser?.email || customer_email || '').trim();
    if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(receiptEmail)) {
      params.receipt_email = receiptEmail;
    }
    if (paymentMethodId) {
      const card = await ownedCard(customer, paymentMethodId);
      if (!card) { res.status(404).json({ error: 'Saved card not found.' }); return; }
      params.payment_method = card.id;
      params.payment_method_types = ['card'];
      delete params.automatic_payment_methods;
    } else if (saveCard) {
      params.setup_future_usage = 'off_session';
    }
    if (connectAccount) {
      params.transfer_data = { destination: connectAccount };
    }
    const pi = await stripe.paymentIntents.create(params);
    res.json({ id: pi.id, client_secret: pi.client_secret, customer: customer.id });
  } catch (e) {
    res.status(400).json({ error: String(e) });
  }
});

app.post('/create-payment-sheet', async (req, res) => {
  if (!secretKey) {
    res.status(503).json({
      error: 'Stripe secret key is not configured. Set STRIPE_SECRET_KEY and restart the server.',
    });
    return;
  }
  try {
    const { amount, currency, customer_email, customer_name } = req.body;
    const customer = await stripe.customers.create({ email: customer_email, name: customer_name });
    const ephemeralKey = await stripe.ephemeralKeys.create(
      { customer: customer.id },
      { apiVersion: '2024-06-20' }
    );
    const params = {
      amount,
      currency,
      automatic_payment_methods: { enabled: true, allow_redirects: 'never' },
      customer: customer.id,
    };
    if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test((customer_email || '').trim())) {
      params.receipt_email = customer_email.trim();
    }
    if (connectAccount) {
      params.transfer_data = { destination: connectAccount };
    }
    const paymentIntent = await stripe.paymentIntents.create(params);
    res.json({ paymentIntent: paymentIntent.client_secret, ephemeralKey: ephemeralKey.secret, customer: customer.id });
  } catch (e) {
    res.status(400).json({ error: String(e) });
  }
});

app.post('/webhook', express.raw({ type: '*/*' }), (req, res) => {
  let event = null;
  if (!webhookSecret) {
    res.status(400).json({ error: 'Missing STRIPE_WEBHOOK_SECRET' });
    return;
  }
  try {
    event = stripe.webhooks.constructEvent(req.body, req.headers['stripe-signature'], webhookSecret);
  } catch (err) {
    res.status(400).send(`Webhook Error: ${err.message}`);
    return;
  }
  fs.appendFileSync(path.join(logDir, 'events.log'), JSON.stringify(event) + '\n');
  switch (event.type) {
    case 'payment_intent.succeeded':
    case 'payment_intent.payment_failed':
    case 'charge.succeeded':
    case 'charge.failed':
      break;
    default:
      break;
  }
  res.json({ received: true });
});

app.get('/payments', async (req, res) => {
  try {
    const email = String(req.query.email || '');
    if (!email) {
      res.status(400).json({ error: 'email required' });
      return;
    }
    const customers = await stripe.customers.list({ email, limit: 1 });
    if (!customers.data.length) {
      res.json({ payments: [] });
      return;
    }
    const customerId = customers.data[0].id;
    const intents = await stripe.paymentIntents.list({ customer: customerId, limit: 10 });
    res.json({ payments: intents.data.map((i) => ({ id: i.id, amount: i.amount, currency: i.currency, status: i.status, created: i.created })) });
  } catch (e) {
    res.status(400).json({ error: String(e) });
  }
});

app.get('/payment-methods', async (req, res) => {
  try {
    const email = String(req.query.email || '');
    if (!email) {
      res.status(400).json({ error: 'email required' });
      return;
    }
    const customers = await stripe.customers.list({ email, limit: 1 });
    if (!customers.data.length) {
      res.json({ methods: [] });
      return;
    }
    const customerId = customers.data[0].id;
    const methods = await stripe.paymentMethods.list({ customer: customerId, type: 'card' });
    const now = new Date();
    res.json({ methods: methods.data.map((m) => ({
      id: m.id,
      brand: m.card?.brand || 'card',
      last4: m.card?.last4 || '',
      exp_month: m.card?.exp_month || 0,
      exp_year: m.card?.exp_year || 0,
      name: m.billing_details?.name || email,
      status: (m.card?.exp_year || 0) < now.getFullYear() || ((m.card?.exp_year || 0) === now.getFullYear() && (m.card?.exp_month || 0) < (now.getMonth()+1)) ? 'expired' : 'active'
    }))});
  } catch (e) {
    res.status(400).json({ error: String(e) });
  }
});

app.use((req, res) => {
  res.status(404).json({ error: 'Payment server route not found. Restart the payment server to load the latest version.' });
});
app.use((err, req, res, next) => {
  res.status(500).json({ error: 'Payment server error.' });
});

const port = process.env.PORT || 4242;
app.listen(port, () => {});
