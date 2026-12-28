#!/usr/bin/env bash
# Usage: ./tools/get_ssl_fingerprints.sh api.yourapp.com [port]
#        ./tools/get_ssl_fingerprints.sh --key backup_key.pem
#
# Prints the pins that SslConfig.allowedFingerprints and
# AppExtensions.pinnedCertificates take:
#   - the public-key pin (sha256/<base64>, recommended): stays the same when
#     the certificate is renewed with the same key;
#   - the certificate pin (64 hex characters): changes with every renewal.
#
# With --key, prints the public-key pin of a key file, for the backup key you
# keep offline and pin before you ever use it.
#
# Requirements: openssl (pre-installed on macOS/Linux)

set -euo pipefail

if [[ "${1:-}" == "--key" ]]; then
  KEY="${2:-}"
  if [[ -z "$KEY" ]]; then
    echo "Usage: $0 --key <private-or-public-key.pem>"
    exit 1
  fi
  PIN=$( (openssl pkey -in "$KEY" -pubout -outform der 2>/dev/null \
      || openssl pkey -pubin -in "$KEY" -outform der) \
    | openssl dgst -sha256 -binary | base64)
  echo "Public-key pin of $KEY:"
  echo ""
  echo "    'sha256/$PIN',"
  exit 0
fi

HOST="${1:-}"
PORT="${2:-443}"

if [[ -z "$HOST" ]]; then
  echo "Usage: $0 <host> [port]"
  echo "       $0 --key <key.pem>"
  exit 1
fi

echo "Fetching certificate from $HOST:$PORT ..."
echo ""

CERT=$(openssl s_client -connect "$HOST:$PORT" -servername "$HOST" < /dev/null 2>/dev/null \
  | openssl x509 2>/dev/null || true)

if [[ -z "$CERT" ]]; then
  echo "❌  Failed to retrieve certificate. Check host/port and network access."
  exit 1
fi

KEY_PIN=$(printf '%s\n' "$CERT" | openssl x509 -pubkey -noout \
  | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64)
CERT_PIN=$(printf '%s\n' "$CERT" | openssl x509 -fingerprint -sha256 -noout \
  | sed 's/.*=//' | tr -d ':' | tr '[:lower:]' '[:upper:]')

echo "✅  Public-key pin (recommended):"
echo ""
echo "    'sha256/$KEY_PIN',"
echo ""
echo "    Certificate pin (changes at every renewal): '$CERT_PIN'"
echo ""
echo "Add the public-key pin, and the pin of a backup key (--key), to"
echo "SslConfig.allowedFingerprints or AppExtensions.pinnedCertificates."
echo "See doc/processes/ssl_rotation_runbook.md."
