# Changelog

## 1.1.0

- New: `OutboxItems.purpose` and the table of purposes turned off (schema 10),
  with `OutboxDao.turnOffPurpose`, `turnOnPurpose` and `isPurposeOff`
  ([ADR-025](https://github.com/brewkits/flutter-enterprise-template/blob/main/doc/adr/025-turning-a-purpose-off.md)).
- `OutboxDao.insertItem` throws an `OutboxPurposeOffException` for a purpose
  that is turned off.

## 1.0.0

First release of `core_storage`: code that was in `flutter_base_core`, unchanged
([ADR-022](https://github.com/brewkits/flutter-enterprise-template/blob/main/doc/adr/022-flutter-base-core-is-split.md)).
The old import paths in `flutter_base_core` still work. Its public API is
recorded in `api/core_storage.txt`.
