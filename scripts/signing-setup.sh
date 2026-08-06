#!/usr/bin/env bash
# Create a stable, self-signed code-signing identity for the binary.
#
# Without it the binary is ad-hoc (linker-)signed and macOS pins its
# Accessibility grant to an exact cdhash, so every rebuild silently revokes the
# permission and the light sits red until you re-grant it by hand. A real
# certificate makes the stored code requirement reference the certificate
# instead, which survives rebuilds.
#
# This is a one-time step and is deliberately not part of `mise run install`:
# it writes to your login keychain and macOS will prompt you to authorise it.
set -euo pipefail

cd "$(dirname "$0")/.."
source scripts/lib.sh

if [[ -n "$(find_signing_identity)" ]]; then
  echo "Signing identity '$signing_cn' already exists — nothing to do."
  exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "Generating a self-signed code-signing certificate..."
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
  -keyout "$tmp/key.pem" -out "$tmp/cert.pem" \
  -subj "/CN=$signing_cn" \
  -addext "basicConstraints=critical,CA:false" \
  -addext "keyUsage=critical,digitalSignature" \
  -addext "extendedKeyUsage=critical,codeSigning" 2>/dev/null

# The PKCS#12 bundle only exists to hand the key to the keychain, and is deleted
# on exit — but it still needs a non-empty password, because Apple's importer
# rejects an empty-password MAC ("MAC verification failed during PKCS12
# import"). -legacy is required for the same reason: OpenSSL 3's default
# algorithms produce a bundle Security.framework can't read. Both are needed;
# either one alone still fails.
transport_password=$(openssl rand -hex 16)
openssl pkcs12 -export -legacy -out "$tmp/identity.p12" \
  -inkey "$tmp/key.pem" -in "$tmp/cert.pem" \
  -passout "pass:$transport_password" 2>/dev/null

keychain="$HOME/Library/Keychains/login.keychain-db"

echo "Importing it into the login keychain..."
security import "$tmp/identity.p12" -k "$keychain" -P "$transport_password" \
  -T /usr/bin/codesign -T /usr/bin/security >/dev/null

# Let codesign use the private key without a confirmation dialog on every
# build. Best-effort: this needs the login keychain password, so when it fails
# codesign simply prompts the first time and you can choose "Always Allow".
security set-key-partition-list -S apple-tool:,apple:,codesign: \
  -k "" "$keychain" >/dev/null 2>&1 || true

# Trust the certificate for code signing. This is not cosmetic: an untrusted
# self-signed certificate is not a *valid* identity, so codesign refuses it
# with "no identity found" and the whole exercise is pointless.
echo "Marking it as trusted for code signing (macOS will ask you to confirm)..."
security add-trusted-cert -r trustRoot -p codeSign -k "$keychain" "$tmp/cert.pem"

identity=$(find_signing_identity)
if [[ -z "$identity" ]]; then
  echo "ERROR: the identity was created but is not usable for code signing." >&2
  echo "       Check 'security find-identity -v -p codesigning'." >&2
  exit 1
fi

# Prove the point of the exercise rather than assuming it: sign a throwaway
# copy and confirm its designated requirement names the certificate instead of
# pinning a cdhash. A cdhash requirement here means rebuilds would still revoke
# Accessibility, so it is worth failing loudly over.
echo "Verifying that signing produces a rebuild-stable requirement..."
probe="$tmp/probe-binary"
cp "$built" "$probe"
chmod 755 "$probe"
codesign --force --sign "$identity" --identifier "$label" --timestamp=none "$probe"
requirement=$(codesign -d -r- "$probe" 2>&1 | grep '^designated =>' || true)

if [[ "$requirement" == *cdhash* || -z "$requirement" ]]; then
  cat >&2 <<EOF
ERROR: signing did not produce a certificate-based requirement.
       Got: ${requirement:-<none>}

       The Accessibility grant would still be revoked on every rebuild, so the
       identity is not worth keeping. Remove it (-t also drops the trust
       settings this script added) with:

         security delete-identity -t -c "$signing_cn"
EOF
  exit 1
fi

cat <<EOF

Verified — signed binaries now carry:
    $requirement

That requirement is stable across rebuilds. Deploy with it:

    mise run install

The change of signature invalidates the current Accessibility grant one last
time, so afterwards remove any old zoom-blink entry from
System Settings > Privacy & Security > Accessibility, add $installed,
and run 'mise run restart'. Later rebuilds keep the permission.
EOF
