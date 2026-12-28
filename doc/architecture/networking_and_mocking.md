# Networking and Mock Responses

The shared network implementation is in `packages/core/core_network/lib`. `RestClient` builds the Dio clients and configures connectivity handling, offline cache/write support, request deduplication, idempotency keys, headers, HMAC signing, retries, token refresh, and debug logging. The exact interceptor order is defined in `rest_client.dart`; consult that file when changing behavior.

## Connectivity behavior

`ConnectivityInterceptor` checks connectivity before sending a request. When offline, it waits two seconds and checks again for `GET` requests. Other methods fail without that wait. A successful connectivity check does not guarantee that the server is reachable; normal network errors and timeouts still apply.

`RestClient` applies different TLS behavior by flavor. Development flavors may allow proxy certificates for debugging, while production uses configured certificate fingerprints. Do not release production builds until the fingerprints are valid and the rotation path has been reviewed. See [Security and privacy](../audits/security_and_privacy.md) and the [SSL rotation runbook](../processes/ssl_rotation_runbook.md).

## Mock responses

`MockInterceptor` maps a request to an asset path in this form:

```text
assets/mock_responses/{HTTP_METHOD}/{path}.json
```

For example, `GET /v1/user` maps to `assets/mock_responses/GET/v1/user.json`. The interceptor is registered for the development configuration in the network client. Check `mock_interceptor.dart` and the active flavor setup before relying on a mock in a particular build.

To add a mock, create the JSON asset at the corresponding path and include it in the Flutter asset configuration. Keep mock data synthetic; do not copy production customer data into the repository.

## Error fixtures

Mock response formats are interpreted by `MockInterceptor`. Review that implementation before adding custom status-code fields or assumptions about error payloads. Unit tests for the interceptor are the source of truth for supported fixture behavior.

## Operational guidance

- Use the shared `RestClient` for application API traffic.
- Use a dedicated client only when a different host, TLS policy, or upload/download behavior is required.
- Make retry behavior safe for the HTTP operation; retries can repeat a request.
- Do not treat client-side connectivity state as proof that a request will succeed.
- Add tests when changing interceptor order, offline behavior, token refresh, or mock mapping.
