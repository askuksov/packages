#!/usr/bin/env bash
# Runs gpgv and accepts only a good signature from a key that is neither
# expired nor revoked. gpgv alone is not enough: for EXPKEYSIG and REVKEYSIG it
# still exits 0 and still prints VALIDSIG.
#
# Usage: verify-sig.sh <keyring> <primary-fpr|any> <gpgv args...>
# With a fingerprint, a good signature must also name it as its primary key,
# so a signing subkey counts and a different key does not. Whatever gpgv
# writes to stdout (e.g. with -o -) passes through.
set -euo pipefail

KEYRING="${1:?usage: verify-sig.sh <keyring> <primary-fpr|any> <gpgv args...>}"
WANT="${2:?usage: verify-sig.sh <keyring> <primary-fpr|any> <gpgv args...>}"
shift 2
[ "$#" -gt 0 ] || { echo "usage: verify-sig.sh <keyring> <primary-fpr|any> <gpgv args...>" >&2; exit 2; }

status=$(mktemp)
trap 'rm -f "$status"' EXIT

gpgv --status-fd 3 --keyring "$KEYRING" "$@" 3>"$status" 2>/dev/null || exit 1

# Any bad, expired or revoked signature fails the whole file, even next to a
# good one. VALIDSIG's last field is the primary key's fingerprint.
awk -v want="$WANT" '
  $2 ~ /^(BADSIG|ERRSIG|EXPSIG|EXPKEYSIG|REVKEYSIG)$/ { print "verify-sig: " $0 > "/dev/stderr"; bad = 1 }
  $2 == "GOODSIG" { good = 1 }
  $2 == "VALIDSIG" && (want == "any" || $NF == want) { named = 1 }
  END { exit !(good && named && !bad) }
' "$status"
