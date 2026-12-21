#!/usr/bin/env bash
set -euo pipefail

CERT_NAME="Notch Hub Dev"
KEYCHAIN="${KEYCHAIN:-$HOME/Library/Keychains/login.keychain-db}"
P12_PASSWORD="${P12_PASSWORD:-notch-hub-dev}"
TRUST_DEV_CERT="${TRUST_DEV_CERT:-0}"
TMP_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

valid_identity_exists() {
  security find-identity -v -p codesigning "$KEYCHAIN" 2>/dev/null | grep -Fq "$CERT_NAME"
}

print_completion_status() {
  if valid_identity_exists; then
    echo "Code signing identity is ready: $CERT_NAME"
    return
  fi

  cat <<MESSAGE
Certificate is installed, but it is not listed as a valid code-signing identity yet.
The build script will continue to ad-hoc sign until macOS trusts this certificate.

To finish setup, trust "$CERT_NAME" for code signing in Keychain Access, or rerun:
  TRUST_DEV_CERT=1 KEYCHAIN_PASSWORD='<login keychain password>' $0
MESSAGE
}

if valid_identity_exists; then
  echo "Code signing identity already exists: $CERT_NAME"
  exit 0
fi

OPENSSL_CONFIG="$TMP_DIR/code-signing.cnf"
PRIVATE_KEY="$TMP_DIR/dev.key"
CERTIFICATE="$TMP_DIR/dev.crt"
P12="$TMP_DIR/dev.p12"

if security find-certificate -c "$CERT_NAME" "$KEYCHAIN" >/dev/null 2>&1; then
  security find-certificate -c "$CERT_NAME" -p "$KEYCHAIN" >"$CERTIFICATE"
  echo "Certificate already exists in keychain: $CERT_NAME"
else
  # Create a minimal certificate profile with the Code Signing extended key usage.
  cat >"$OPENSSL_CONFIG" <<CONFIG
[req]
distinguished_name = req_distinguished_name
x509_extensions = v3_req
prompt = no

[req_distinguished_name]
CN = $CERT_NAME

[v3_req]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = codeSigning
CONFIG

  # Generate a private key and self-signed certificate for local development builds.
  openssl req \
    -x509 \
    -newkey rsa:2048 \
    -nodes \
    -days 3650 \
    -keyout "$PRIVATE_KEY" \
    -out "$CERTIFICATE" \
    -config "$OPENSSL_CONFIG" >/dev/null 2>&1

  # Package the keypair and import it into the login keychain for codesign.
  openssl pkcs12 \
    -export \
    -legacy \
    -inkey "$PRIVATE_KEY" \
    -in "$CERTIFICATE" \
    -out "$P12" \
    -passout "pass:$P12_PASSWORD" >/dev/null 2>&1

  security import "$P12" -k "$KEYCHAIN" -P "$P12_PASSWORD" -T /usr/bin/codesign
  echo "Imported certificate into keychain: $CERT_NAME"
fi

if [[ -n "${KEYCHAIN_PASSWORD:-}" ]]; then
  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
else
  echo "Skipping private-key ACL setup because KEYCHAIN_PASSWORD is not set."
fi

if [[ "$TRUST_DEV_CERT" == "1" ]]; then
  security add-trusted-cert -d -r trustRoot -p codeSign -k "$KEYCHAIN" "$CERTIFICATE"
else
  echo "Skipping trust setup. Set TRUST_DEV_CERT=1 to run security add-trusted-cert."
fi

print_completion_status
