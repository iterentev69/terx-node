#!/usr/bin/env bash
set -euo pipefail
umask 077

readonly version=0.5.3
readonly fingerprint=33aae934bf6fc7c6e5f88012fc14fad3b7f5309baab69fbb86d994a611c3e02b
readonly repo=iterentev69/terx-node

case "${1:-}" in
  -h|--help) printf 'Usage: %s [https://panel.example.org]\n' "${0##*/}"; exit 0 ;;
esac
[[ $# -le 1 ]] || exit 2
if [[ $# -eq 1 ]]; then
  origin=$1
else
  read -r -p 'Домен панели (без https://): ' domain
  origin=https://$domain
fi
[[ $origin =~ ^https://[a-zA-Z0-9.-]+(:[0-9]+)?$ ]] || {
  echo 'Некорректный адрес панели' >&2; exit 2;
}

case "$(uname -m)" in
  x86_64) arch=amd64; expected=dc19cd56f6e40e6e94b673ba556e544a6396e1954f63b23ee0123804d4bc0222 ;;
  aarch64) arch=arm64; expected=1cc6efcbcdec3a974cea965d2d8699870347d9739131c3de072718f6f02b4549 ;;
  *) echo 'Unsupported CPU architecture' >&2; exit 1 ;;
esac
elevate=()
if (( EUID != 0 )); then elevate=(sudo --); sudo -v; fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
package="terx-$version-linux-$arch"
archive=$package.tar.gz
manifest=$package.manifest.json
for asset in "$archive" "$manifest" release.pub; do
  curl -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 10 --max-time 180 \
    "https://github.com/$repo/releases/download/v$version/$asset" -o "$work/$asset"
done
(
  cd -- "$work"
  printf '%s  %s\n' "$expected" "$archive" "$fingerprint" release.pub | sha256sum --strict -c -
  tar -xzf "$archive"
)

read -r -s -p 'Одноразовый токен ноды: ' token
printf '\n'
[[ $token =~ ^[0-9a-f]{64}$ ]] || { echo 'Некорректный токен ноды' >&2; exit 1; }
printf '%s\n' "$token" | "${elevate[@]}" bash "$work/$package/install.sh" managed-node \
  "$work/$manifest" "$work/release.pub" "$fingerprint" "$origin"
