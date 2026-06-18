import Stripe from 'stripe';
import dotenv from 'dotenv';

dotenv.config();

const stripe = new Stripe(process.env.STRIPE_SECRET_KEY || '');

async function run() {
  const customer = await stripe.customers.create({ email: 'customer@example.com', name: 'Test Customer' });
  const pi = await stripe.paymentIntents.create({
    amount: 1000,
    currency: 'usd',
    automatic_payment_methods: { enabled: true, allow_redirects: 'never' },
    receipt_email: 'customer@example.com',
    customer: customer.id,
    payment_method: 'pm_card_visa',
    confirm: true
  });
  const confirmed = await stripe.paymentIntents.retrieve(pi.id);
  console.log(JSON.stringify({ status: confirmed.status, id: confirmed.id }));
}

run().catch((e) => {
  console.error(e);
  process.exit(1);
});
