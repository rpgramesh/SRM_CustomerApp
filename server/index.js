import express from 'express';
import cors from 'cors';
import bodyParser from 'body-parser';
import morgan from 'morgan';
import fs from 'fs';
import path from 'path';
import dotenv from 'dotenv';
import Stripe from 'stripe';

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
    const { amount, currency, customer_email, customer_name } = req.body;
    const customer = await stripe.customers.create({ email: customer_email, name: customer_name });
    const params = {
      amount,
      currency,
      automatic_payment_methods: { enabled: true, allow_redirects: 'never' },
      receipt_email: customer_email,
      customer: customer.id,
    };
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
      receipt_email: customer_email,
      customer: customer.id,
    };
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

const port = process.env.PORT || 4242;
app.listen(port, () => {});
