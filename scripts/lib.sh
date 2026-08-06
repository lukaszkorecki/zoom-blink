#!/usr/bin/env bash
# Shared definitions for the deploy scripts. Sourced, never executed directly.

label=com.user.zoomblink
bin_dir="$HOME/.local/bin"
installed="$bin_dir/zoom-blink"
built=".build/release/zoom-blink"
plist="$HOME/Library/LaunchAgents/$label.plist"
error_log="$HOME/Library/Logs/zoom-blink.error.log"

# Common Name of the self-signed code-signing certificate created by
# `mise run signing-setup`. See sign_binary() for why it matters.
signing_cn="zoom-blink self-signed"

# Set by deploy_binary().
binary_changed=0
signed_stable=0

# Prints the SHA-1 of the signing identity in the login keychain, if present.
find_signing_identity() {
  security find-identity -v -p codesigning 2>/dev/null |
    grep -F "\"$signing_cn\"" |
    grep -oE '\b[0-9A-F]{40}\b' |
    head -1
}

# Re-signs the freshly built binary with the stable self-signed identity when
# one exists.
#
# This is what keeps the Accessibility permission across rebuilds. TCC records
# the grant against a code requirement derived from the binary's signature: for
# an ad-hoc (linker-signed) binary that requirement pins an exact cdhash, which
# changes every time the binary is relinked, so the grant silently stops
# applying and the light sits red. Signing with a real certificate makes the
# requirement reference the certificate instead, which is stable across builds.
sign_binary() {
  local target=$1 identity
  identity=$(find_signing_identity)

  if [[ -z "$identity" ]]; then
    signed_stable=0
    return 0
  fi

  # --identifier is pinned so it never drifts with the file name; it forms part
  # of the code requirement TCC stores.
  # No hardened runtime: it buys nothing here and its library-validation rules
  # are a needless risk for a self-signed binary. --timestamp=none because a
  # self-signed certificate can't use Apple's timestamp service.
  if codesign --force --sign "$identity" --identifier "$label" \
    --timestamp=none "$target" 2>/dev/null; then
    signed_stable=1
  else
    signed_stable=0
    echo "WARNING: signing with '$signing_cn' failed; falling back to the ad-hoc signature." >&2
  fi
}

# Copies the built binary into place, but only when it actually differs.
#
# Skipping an identical copy matters beyond saving a write: it leaves the
# installed binary's cdhash untouched, so an ad-hoc-signed install keeps its
# Accessibility grant when nothing was rebuilt.
#
# Signing happens on a staged copy so the build tree is never mutated — writing
# to swift build's own output would make it relink on the next build and undo
# the point of the exercise.
deploy_binary() {
  local staged
  staged=$(mktemp -t zoom-blink)
  # mktemp creates the file 0600 and cp onto an existing file keeps the
  # destination's mode, so the executable bit has to be restored explicitly.
  cp "$built" "$staged"
  chmod 755 "$staged"
  sign_binary "$staged"

  if [[ -f "$installed" ]] && cmp -s "$staged" "$installed"; then
    binary_changed=0
    rm -f "$staged"
    echo "Binary unchanged — skipped the copy."
    return 0
  fi

  install -m 755 "$staged" "$installed"
  rm -f "$staged"
  binary_changed=1
  echo "Installed $installed."
}

write_plist() {
  sed -e "s|##INSTALL_PATH##|$bin_dir|g" -e "s|##HOME##|$HOME|g" \
    com.user.zoomblink.plist.template >"$plist"
}

# Warns when this deploy is likely to have invalidated the Accessibility grant.
report_accessibility_risk() {
  if ((binary_changed == 0)); then
    return 0
  fi

  if ((signed_stable == 1)); then
    echo "Signed with '$signing_cn' — the Accessibility grant carries over."
    return 0
  fi

  cat >&2 <<EOF

WARNING: the binary changed and is only ad-hoc signed, so macOS has just
         invalidated its Accessibility permission. The service will run but sit
         solid red until you re-grant it:

           System Settings > Privacy & Security > Accessibility
           remove the old zoom-blink entry, then add $installed
           mise run restart

         To stop this happening on every build, run once:

           mise run signing-setup
EOF
}

# Reads back the running service's own view of its Accessibility permission,
# which is the only reliable check — TCC can't be queried for another process.
report_accessibility_state() {
  local before after
  before=$(wc -c <"$error_log" 2>/dev/null || echo 0)
  sleep 4
  after=$(tail -c "+$((before + 1))" "$error_log" 2>/dev/null || true)

  if grep -q "Accessibility permission" <<<"$after"; then
    echo "CHECK FAILED: the service reports it has no Accessibility permission." >&2
    return 1
  fi
  if grep -q "running=" <<<"$after"; then
    echo "CHECK OK: the service is polling Zoom with Accessibility granted."
    return 0
  fi
  echo "CHECK INCONCLUSIVE: no new log output; inspect with 'mise run logs'." >&2
  return 0
}
