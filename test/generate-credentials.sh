#!/usr/bin/env bash
# Creates a throw-away, passphrase-protected GPG key and a deploy password for the action test.
# Results go to $GITHUB_OUTPUT. The key lives in a temporary GNUPGHOME that is deleted again, so
# the runner keyring does not contain it when the action imports it.
set -euo pipefail
: "${GPG_UID:?}" "${GITHUB_OUTPUT:?}"

home="$(mktemp -d /tmp/gnupg-gen.XXXXXX)"
export GNUPGHOME="$home"
trap 'gpgconf --kill all >/dev/null 2>&1 || true; rm -rf "$home"' EXIT

passphrase="$(openssl rand -hex 16)"
deploy_password="$(openssl rand -hex 16)"
echo "::add-mask::${passphrase}"
echo "::add-mask::${deploy_password}"

# the passphrase is passed on fd 3, not on the command line
with_passphrase() { gpg --batch --pinentry-mode loopback --passphrase-fd 3 "$@" 3<<<"$passphrase"; }

with_passphrase --quick-generate-key "$GPG_UID" rsa3072 sign never
keys="$(gpg --batch --with-colons --list-secret-keys "$GPG_UID")"
fpr="$(awk -F: '$1 == "fpr" { print $10; exit }' <<<"$keys")"
if [[ -z "$fpr" ]]; then
  echo "::error::the generated key was not found"
  exit 1
fi

secret="$(with_passphrase --armor --export-secret-keys "$fpr")"
public="$(gpg --batch --armor --export "$fpr")"

# the runner masks secrets line by line when they are printed, so mask every line of the key
while IFS= read -r line; do
  if [[ -n "$line" ]]; then echo "::add-mask::${line}"; fi
done <<<"$secret"

delim="EOF_$(openssl rand -hex 16)"
{
  echo "uid=${GPG_UID}"
  echo "fingerprint=${fpr}"
  echo "passphrase=${passphrase}"
  echo "deploy-user=ci-user"
  echo "deploy-password=${deploy_password}"
  printf 'public-key<<%s\n%s\n%s\n' "$delim" "$public" "$delim"
  printf 'private-key<<%s\n%s\n%s\n' "$delim" "$secret" "$delim"
} >>"$GITHUB_OUTPUT"
