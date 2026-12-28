# flutter_base

A base for Flutter apps on Android and iOS. It brings the parts that are easy
to get wrong and expensive to fix later, so that an app starts with them.

- **Works offline.** Writes wait on the phone and are sent in order, once,
  also after the app was killed.
- **Keeps users signed in, and apart.** One refresh for many requests, and
  nothing of one account left for the next.
- **Asks first.** No analytics and no crash reports before the user agrees.
- **Only what you use.** Firebase, Sentry, device checks, Google and Apple
  sign-in and subscriptions are separate packages.
- **Tested against a server.** A mock backend that loses answers, expires
  sessions and refuses signatures comes with it.

Start with [Build a new app](../../doc/guides/new_app_on_base.md), or read
[how it works](../../doc/architecture/architecture_deep_dive.md).
[The decisions](../../doc/adr/README.md) say why it is the way it is.
