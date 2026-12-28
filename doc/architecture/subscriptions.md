# Subscriptions

The package is `flutter_base_purchases`. Three rules hold it together:

1. **The backend decides.** The store's word on the phone can be forged; it
   never unlocks anything.
2. **Grant first, then finish.** The purchase is finished at the store
   (acknowledged, on Google Play) only after the backend granted it. Until
   then the store reports it again at every start, and Google gives the money
   back after three days. So nothing is paid for and lost.
3. **A purchase belongs to an account**, not to a phone. The store carries
   the account's opaque id (`appAccountToken`, `obfuscatedAccountId`).

| What happens | What the user gets |
|---|---|
| Offline or server down after paying | "Being confirmed"; tried again every 30 s, on return to the app and at the next start. Not sold a second time meanwhile |
| The answer is lost | Sent again; the backend grants once |
| App killed after paying | Delivered at the next start |
| A pays, signs out, B signs in | B gets nothing, the purchase stays unfinished, A gets it on return |
| Pays later (cash, parent's approval) | "Waiting for payment"; delivered when paid |
| Already subscribed, on another phone | Refused before the payment sheet opens |
| Offline later on | What the backend said last, until the paid time ends |

## Backend contract

Both signed and authenticated like any other request, and both answer:

```json
{
  "account_token": "a UUID, the same for this user for ever",
  "active": true,
  "product_id": "pro_month",
  "store": "app_store",
  "expires_at": "2027-01-27T00:00:00Z",
  "will_renew": true
}
```

- `GET /v1/subscription`: the user's subscription now.
- `POST /v1/subscription/purchases` with `store` (`app_store`,
  `google_play`), `product_id`, `purchase_token`: checks the purchase and
  grants it. Must give the same answer for the same purchase sent twice.

`purchase_token` is StoreKit 2's signed transaction (App Store) or the
purchase token (Google Play). The backend:

- **App Store:** verifies the JWS certificate chain up to Apple's root, the
  bundle id and the environment, then asks the App Store Server API for the
  subscription's status.
- **Google Play:** asks `purchases.subscriptionsv2.get`. Never trust the
  token without asking.
- Compares the account id in the purchase with the user's `account_token`.
  One purchase, one account; a renewal keeps the original transaction.
- Listens to App Store Server Notifications V2 and Play's Real-time Developer
  Notifications. Renewals, refunds and cancellations happen while the app is
  closed; without them `active` is wrong.
- Grants the store's grace period by moving `expires_at`.
- Refuses a sandbox purchase in production, except for App Review's account:
  the reviewer buys in the sandbox.

| Status, code | Meaning | The app |
|---|---|---|
| `422` `purc.001` | not a valid purchase | says so, does not finish it |
| `409` `purc.003` | not paid yet | waits |
| `409` `purc.004` | belongs to another account | says so, leaves it for that account |
| anything else | temporary | tries again |

Do not log `purchase_token`; the app's log redaction covers it.

## Deleting the account

Deleting an account does not stop the store from charging, and an app cannot
cancel for the user. The Settings dialog says so when the subscription still
renews (`IStoreSubscription`). The backend keeps the purchase records the law
asks for.

`tools/mock_server` implements both endpoints with a store of its own
(`server.billing`). It does not check real receipts.
