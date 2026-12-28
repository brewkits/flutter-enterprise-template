# Changelog

## 1.1.0

- New: `OutboxPurposes` turns off everything sent for one purpose; requests
  name it with `OfflineWriteInterceptor.purposeExtra`
  ([ADR-025](https://github.com/brewkits/flutter-enterprise-template/blob/main/doc/adr/025-turning-a-purpose-off.md)).
- Fixed: a refused row no longer cancels another account's rows that use the
  same dependency group key.
- Needs `core_storage` 1.1.0.

## 1.0.0

First release of `core_network`: code that was in `flutter_base_core`, unchanged
([ADR-022](https://github.com/brewkits/flutter-enterprise-template/blob/main/doc/adr/022-flutter-base-core-is-split.md)).
The old import paths in `flutter_base_core` still work. Its public API is
recorded in `api/core_network.txt`.
