#!/usr/bin/env bash
set -euo pipefail
umask 077

readonly version=0.5.4
readonly fingerprint=33aae934bf6fc7c6e5f88012fc14fad3b7f5309baab69fbb86d994a611c3e02b
readonly repo=iterentev69/terx-node

case "${1:-}" in
  -h|--help) printf 'Usage: %s [https://panel.example.org | --update]\n' "${0##*/}"; exit 0 ;;
esac
[[ $# -le 1 ]] || exit 2
update=false
if [[ ${1:-} == --update ]]; then
  update=true
elif [[ $# -eq 1 ]]; then
  origin=$1
else
  read -r -p 'Домен панели (без https://): ' domain
  origin=https://$domain
fi
$update || [[ $origin =~ ^https://[a-zA-Z0-9.-]+(:[0-9]+)?$ ]] || {
  echo 'Некорректный адрес панели' >&2; exit 2;
}

case "$(uname -m)" in
  x86_64) arch=amd64; expected=1b3df6f56b699ac12776e0dd285408e21cc2280d4989fb048c3ff1a05275b99e ;;
  aarch64) arch=arm64; expected=0699c6dce38493a5bc4ec939e84afe5c5ae338baaab261f38273f4c70d109c95 ;;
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

if $update; then
  "${elevate[@]}" bash "$work/$package/install.sh" update-managed-node \
    "$work/$manifest" "$work/release.pub" "$fingerprint" reserved
  exit
fi

read -r -s -p 'Одноразовый токен ноды: ' token
printf '\n'
[[ $token =~ ^[0-9a-f]{64}$ ]] || { echo 'Некорректный токен ноды' >&2; exit 1; }
printf '%s\n' "$token" | "${elevate[@]}" bash "$work/$package/install.sh" managed-node \
  "$work/$manifest" "$work/release.pub" "$fingerprint" "$origin"
