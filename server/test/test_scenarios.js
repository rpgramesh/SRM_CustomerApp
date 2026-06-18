import Stripe from 'stripe';
import dotenv from 'dotenv';

dotenv.config();

const stripe = new Stripe(process.env.STRIPE_SECRET_KEY || '');

async function runScenario(paymentMethodId, label) {
  try {
    const customer = await stripe.customers.create({ email: `customer+${label}@example.com`, name: `Test ${label}` });
    const pi = await stripe.paymentIntents.create({
      amount: 1999,
      currency: 'usd',
      automatic_payment_methods: { enabled: true, allow_redirects: 'never' },
      receipt_email: `customer+${label}@example.com`,
      customer: customer.id,
      payment_method: paymentMethodId,
      confirm: true,
    });
    console.log(`[${label}] status=${pi.status} id=${pi.id} next_action=${pi.next_action ? 'yes' : 'no'}`);
  } catch (e) {
    console.log(`[${label}] error=${String(e)}`);
  }
}

async function main() {
  await runScenario('pm_card_visa', 'success');
  await runScenario('pm_card_chargeDeclined', 'declined');
  await runScenario('pm_card_threeDSecure2Required', '3ds');
}

main().catch((e) => { console.error(e); process.exit(1); });
