# Distinguish LiqPay checkout redirects from payment notifications

I used LiqPay’s XML 1.2 interface to accept payments in Ukrainian hryvnia. The merchant ID identified the account and a merchant secret signed the request. This note describes the old `clickNbuy` integration.

## Two ways a response arrived

| Field | Purpose |
|---|---|
| `result_url` | Browser destination after checkout |
| `server_url` | Server notification endpoint |

I originally sent both to the same PHP page. The saved browser response had `action=result_url`, `currency=UAH` and `status=success`. A customer can close the browser or refresh that page, so the redirect alone cannot reliably update an order.

## Reconcile the payment

The form carried Base64-encoded XML in `operation_xml` and a separate signature. Keep the merchant secret server-side. Verify the signature using the provider’s documented procedure for the API version before trusting the fields. Compare the merchant, order ID, amount and currency with the stored order. Record a successful transaction only once even if both paths report it.

For a missing notification I sent a signed `view_transaction` request using `transaction_id` or `transaction_order_id`. My sample returned success at both the request and transaction levels. Inspect the transaction status itself before marking the order paid.

I left the original encoded payloads and payment identifiers out of this translation. Check [LiqPay’s current documentation](https://www.liqpay.ua/en/doc) before implementing a new checkout.
