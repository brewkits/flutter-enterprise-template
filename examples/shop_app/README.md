# shop_app: a shop that can be browsed before signing in

A small app on the base, to show a whole product shape without editing
`packages/`. Everything it plugs in is in
[`lib/shop_extensions.dart`](lib/shop_extensions.dart).

| What the shop needs | How |
|---|---|
| Guests look around and fill a cart; only the checkout asks who they are | `guestLocation`, `openRoutes` |
| Its own home, with tabs | `homeRoutes` |
| Its own sign-up, next to the base's sign-in page | `loginFooter`, a route, and `ISessionStarter` |
| A cart that outlives a restart, and is cleared when its owner signs out | `storageKeys` with a `StorageKey.app` |
| Its backend's error codes in its own words | `errorText` |
| An order sent twice is placed once, also after a lost answer and a restart | an `idempotency_key` kept with the cart |

After signing in or signing up the customer lands on the checkout they were
going to, with the cart they filled as a guest.

```sh
bash tools/run_demo.sh shop_app   # with the mock server, from the repository root
```

The first run makes the `android/` and `ios/` folders (not in git). The tests
(`flutter test` here) run the whole app against the mock server.

It is an example, not a shop to ship: texts are English only, and there is no
payment.
