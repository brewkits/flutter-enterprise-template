# flutter_base_purchases

Subscriptions through the App Store and Google Play for a flutter_base app: a
paywall, and `SubscriptionCubit`, which says whether the signed-in user has
paid. Only the backend's answer unlocks anything; what it has to do is in
[doc/architecture/subscriptions.md](https://github.com/brewkits/flutter-enterprise-template/blob/main/doc/architecture/subscriptions.md).

```dart
runFlutterBase(
  extensions: AppExtensions(
    integrations: [
      PurchasesIntegration(
        PurchasesConfig(
          productIds: const ['pro_month', 'pro_year'],
          termsUrl: 'https://…',
          privacyUrl: 'https://…',
          header: (context) => const ProFeatures(),
        ),
      ),
    ],
    routes: purchasesRoutes,
  ),
);
```

Open the paywall with `context.push(paywallPath)`. Unlock with:

```dart
BlocBuilder<SubscriptionCubit, SubscriptionState>(
  bloc: di<SubscriptionCubit>(),
  builder: (context, state) => state.isActive ? const Report() : const Teaser(),
)
```

That is for what the app shows. Whatever the server serves to subscribers, the
server must check itself.

## Set up the stores

- **App Store Connect:** the paid-apps agreement, a subscription group with the
  products, the In-App Purchase capability, and the terms link in the app's
  description. Put all plans in one group: Apple then lets a user hold only
  one.
- **Play Console:** a subscription per product id, each base plan active.
  Test with an app installed from a testing track and a licence tester.

## Limits

- Auto-renewing subscriptions only: no consumables or one-time products.
- Free trials and introductory offers are not shown on Google Play; on iOS
  Apple applies an introductory offer by itself, and the paywall shows only
  the normal price. Say so in `header` if you have one.
- Changing plan happens in the store ("Manage subscription"), not in the app.

## What is tested

The whole flow with a fake store against the mock backend: payment lost,
answer lost, app killed, another account, pending, restore, offline. A real
purchase needs your products: buy one in the App Store sandbox and one as a
Play licence tester before release.
