# Partner Demo Feature

This package contains a sample feature used to demonstrate partner-facing UI and integration patterns. Treat it as example code: review endpoint, authentication, data handling, and error behavior before adapting it for production.

## Structure

- `lib/presentation/` contains the demo page and Cubit.
- `lib/router/` contains the feature routes.
- `lib/di/` contains generated dependency-injection registration.
- `test/` contains presentation tests.

## Integration

The app shell registers the feature's routes and DI module. For a new feature, follow the [feature creation guide](../../../doc/architecture/modular_feature_creation_guide.md) and adapt only the required parts of this sample.
