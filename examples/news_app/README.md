# news_app: a newspaper with paid articles

A small app on the base, to show a whole product shape without editing
`packages/`. Everything it plugs in is in
[`lib/news_extensions.dart`](lib/news_extensions.dart).

| What the newspaper needs | How |
|---|---|
| Anyone reads the free articles | `guestLocation`, `openRoutes` |
| No passwords: sign in with a code sent by email | `authRoutes` in place of the base's, and `ISessionStarter` |
| A subscription that opens the premium articles | `PurchasesIntegration`, `purchasesRoutes` |
| The server decides who may read, not the app | the article request answers 403 `news.001`; the page then offers the paywall |

```sh
bash tools/run_demo.sh news_app   # with the mock server, from the repository root
```

Sign in with any email; the code is always `123456`, since the mock server
sends no email. The first run makes the `android/` and `ios/` folders (not in
git). The tests (`flutter test` here) run the whole app against the mock
server.

**No real store is involved.** [`lib/demo_store.dart`](lib/demo_store.dart)
stands in for the App Store and Google Play, and only the mock server accepts
what it sells. A real app leaves the `store:` line out and follows the
[setup](../../packages/integrations/flutter_base_purchases/README.md).
