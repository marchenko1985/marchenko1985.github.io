# Verify a UPC card payment response in PHP

My 2010 Visa and Mastercard integration used a hosted Ukrainian Processing Center checkout. The two details worth keeping are the exact order of the signed fields and what the gateway response actually proves. The old success page printed `good` for a valid signature. That alone didn’t establish that the bank authorized the order.

## Sandbox setup

I registered a test merchant and terminal, configured success and failure URLs under Terminals and sent UPC the merchant’s public certificate. UPC supplied its own test server certificate for verifying responses. The merchant private key stayed on the server for signing outgoing requests.

The examples below document that historical interface. For a live integration, confirm the protocol version, certificates, algorithms and callback rules with the provider. The old test account, screenshots and card numbers are omitted.

## Build the request

I posted the form to the test gateway at `https://secure.upc.ua/ecgtest/enter`. The amount was an integer in minor units. For example, `12345` with currency `980` means UAH 123.45. `OrderID` had a 20-byte limit. The PHP example used `date("ymdHis")` for `PurchaseTime`.

The request also carried `Version`, `Signature` and optionally `locale` (en, ru or uk) and a UTF-8 `PurchaseDesc`. The signed text had its own layout.

```text
MerchantId;TerminalId;PurchaseTime;OrderId,Delay;CurrencyId,AltCurrencyId;Amount,AltAmount;SessionData;
```

An absent semicolon-delimited field keeps its place. An absent comma suffix takes the comma away with it. In my case there was no delayed authorization, alternate currency or session data. The last two semicolons mattered.

```php
$request = implode(';', [
    $merchantId, $terminalId, $purchaseTime, $orderId,
    $currency, $totalAmount, ''
]) . ';';
```

The old PHP code signed those bytes with the merchant key and Base64-encoded the signature for the form. `TotalAmount` and `Currency` were the actual form field names. The optional alternate fields were `AltTotalAmount` and `AltCurrency`.

## Check the response

The reply added the gateway transaction identifier `XID` after the order and appended `TranCode` and `ApprovalCode` after the session data. For the same simple case, the signed bytes were built as follows.

```php
$response = implode(';', [
    $merchantId, $terminalId, $purchaseTime, $orderId, $xid,
    $currency, $totalAmount, $sd, $tranCode, $approvalCode
]) . ';';
```

The gateway also sent reconciliation fields such as `Rrn` and `ProxyPan`. They weren’t part of this signature string.

1. Verify the decoded signature against the gateway certificate. Only a strict `openssl_verify(...) === 1` means verification succeeded.
2. Match the verified merchant, terminal, order, amount and currency to the stored request. Check the gateway result separately, preserving leading zeros.
3. Record a given transaction once. A browser redirect to either page is insufficient to mark an order paid or cancel it. The old failure handler trusted `OrderID` alone, which I wouldn’t repeat.

## Response codes from the test documentation

| Code | Meaning |
| --- | --- |
| 000 | Authorized |
| 105 | Issuer declined the transaction |
| 116 | Insufficient funds |
| 111 | Unknown card |
| 108 | Lost or stolen card |
| 101 | Invalid expiration date |
| 130 | Spending limit exceeded |
| 290 | Issuer unavailable |
| 291 | Technical or communication failure |
| 401 | Format error |
| 402 | Acquirer or merchant parameter error |
| 403 | Payment system directory service connection failed |
| 404 | Cardholder authentication failed |
| 405 | Signature error |
| 501 | User canceled |
| 502 | Browser session expired |

These are UPC transaction codes, independent of HTTP status. An authorization can still require a separate capture when preauthorization is used.
