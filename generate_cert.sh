#!/usr/bin/env bash
set -euo pipefail

CN="${1:?Common Name (CN) is required}"
DAYS="${2:-365}"
SAN_LIST="${3:-DNS:${CN}}"
OUT_DIR="output"

mkdir -p "$OUT_DIR"

KEY_FILE="${OUT_DIR}/${CN}.key"
CSR_FILE="${OUT_DIR}/${CN}.csr"
CRT_FILE="${OUT_DIR}/${CN}.crt"
P12_FILE="${OUT_DIR}/${CN}.p12"
PRINT_FILE="${OUT_DIR}/${CN}_details.txt"

# 1. Generate 2048-bit RSA Private Key & CSR with SANs
# 1. Generate 2048-bit RSA Private Key & CSR with SANs
MSYS_NO_PATHCONV=1 openssl req -new -newkey rsa:2048 -nodes \
  -keyout "$KEY_FILE" \
  -out "$CSR_FILE" \
  -subj "/C=IN/ST=Karnataka/O=MercenaryOps/CN=${CN}" \
  -addext "subjectAltName=${SAN_LIST}"


# 2. Sign the certificate (Uses CA from secrets if present, otherwise self-signs)
if [[ -n "${CA_CRT:-}" && -n "${CA_KEY:-}" ]]; then
  echo "$CA_CRT" > /tmp/ca.crt
  echo "$CA_KEY" > /tmp/ca.key
  openssl x509 -req -in "$CSR_FILE" \
    -CA /tmp/ca.crt -CAkey /tmp/ca.key -CAcreateserial \
    -out "$CRT_FILE" -days "$DAYS" -sha256 \
    -copy_extensions copy
  rm -f /tmp/ca.crt /tmp/ca.key
else
  openssl x509 -req -in "$CSR_FILE" \
    -signkey "$KEY_FILE" \
    -out "$CRT_FILE" -days "$DAYS" -sha256 \
    -copy_extensions copy
fi

# 3. Package into PKCS#12 (.p12) if a password was supplied
if [[ -n "${P12_PASS:-}" ]]; then
  openssl pkcs12 -export \
    -out "$P12_FILE" \
    -inkey "$KEY_FILE" \
    -in "$CRT_FILE" \
    -passout env:P12_PASS
fi

# 4. Print decoded certificate details to stdout (workflow logs) and file
{
  echo "=========================================="
  echo "X.509 CERTIFICATE SUMMARY: ${CN}"
  echo "=========================================="
  openssl x509 -in "$CRT_FILE" -noout -subject -issuer -dates -fingerprint -sha256
  echo "--- Extensions & SANs ---"
  openssl x509 -in "$CRT_FILE" -noout -ext subjectAltName,basicConstraints,keyUsage,extendedKeyUsage
  echo "--- Full Text Dump ---"
  openssl x509 -in "$CRT_FILE" -noout -text
} | tee "$PRINT_FILE"