#!/usr/bin/env bash
# Create a self-signed certificate for Microsoft Graph app-only authentication.
#
# macOS / Linux equivalent of New-SelfSignedCertificate. There is no
# Cert:\CurrentUser\My store outside Windows, so -CertificateName and
# -CertificateThumbprint will not resolve; pass the certificate object instead.
#
# Usage:  ./scripts/New-GraphAutomationCert.sh [subject] [days]

set -euo pipefail

SUBJECT="${1:-GraphAutomation}"
DAYS="${2:-365}"
OUT="$(cd "$(dirname "$0")/.." && pwd)/out"

mkdir -p "$OUT"

echo "Generating a ${DAYS}-day RSA-2048 certificate for CN=${SUBJECT}..."

openssl req -x509 -newkey rsa:2048 -sha256 -days "$DAYS" -nodes \
  -keyout "$OUT/${SUBJECT}.key" \
  -out    "$OUT/${SUBJECT}.cer" \
  -subj   "/CN=${SUBJECT}" 2>/dev/null

# Entra needs the public .cer; PowerShell needs the .pfx (key + cert together).
openssl pkcs12 -export \
  -out    "$OUT/${SUBJECT}.pfx" \
  -inkey  "$OUT/${SUBJECT}.key" \
  -in     "$OUT/${SUBJECT}.cer" \
  -passout pass:

chmod 600 "$OUT/${SUBJECT}.key" "$OUT/${SUBJECT}.pfx"

echo
echo "Written to out/ (gitignored):"
echo "  ${SUBJECT}.cer   <- upload THIS to the app registration"
echo "  ${SUBJECT}.pfx   <- keep local, pass to Get-IdentityBaselineReport.ps1"
echo "  ${SUBJECT}.key   <- private key, never leaves this machine"
echo
echo "Thumbprint (matches what the portal will display):"
openssl x509 -in "$OUT/${SUBJECT}.cer" -noout -fingerprint -sha1 \
  | sed 's/.*=//; s/://g'
echo
echo "Next: Entra admin center > App registrations > GraphAutomation"
echo "      > Certificates & secrets > Certificates > Upload certificate"
