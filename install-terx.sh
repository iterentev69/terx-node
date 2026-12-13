#!/usr/bin/env bash
set -euo pipefail
umask 077

readonly version=0.7.3
readonly fingerprint=a0375657bac805be1d9867ed92b30aacab2794b6e7dd6dcb62406671c74b792f
readonly repo=iterentev69/terx-node

if [[ $# -eq 0 ]]; then
  [[ -t 0 ]] || { echo 'Запустите установщик в интерактивном SSH-сеансе.' >&2; exit 2; }
  printf '1 — установить Node\n2 — обновить Node\n'
  read -r -p 'Выберите действие [1/2]: ' choice
  case "$choice" in 1) set -- --install ;; 2) set -- --update ;; *) exit 2 ;; esac
fi

update=false
case "$1" in
  -h|--help) printf 'Usage: %s [--install [HTTPS_ORIGIN TLS_DOMAIN] | --update [HTTPS_ORIGIN]]\n' "${0##*/}"; exit 0 ;;
  --update) [[ $# -le 2 ]] || exit 2; update=true; shift ;;
  --install) shift ;;
  https://*) ;;
  *) exit 2 ;;
esac
[[ $# -le 2 ]] || exit 2
origin=${1:-}
tls_domain=${2:-}
if ! $update && [[ -z $origin ]]; then
  read -r -p 'Домен регистрации Node API (например api.example.org): ' domain
  origin=https://${domain#https://}
fi
if [[ -n $origin && ! $origin =~ ^https://[a-zA-Z0-9.-]+(:[0-9]+)?$ ]]; then
  echo 'Некорректный адрес регистрации Node API' >&2; exit 2;
fi
if ! $update; then
  if [[ -z $tls_domain ]]; then
    read -r -p 'TLS-домен ноды, указанный в Panel: ' tls_domain
  fi
  tls_domain=${tls_domain,,}
  label='[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?'
  [[ ${#tls_domain} -le 253 && $tls_domain =~ ^($label\.)+[a-z]([a-z0-9-]{0,61}[a-z0-9])?$ ]] ||
    { echo 'Укажите DNS-имя для TLS.' >&2; exit 2; }
fi

case "$(uname -m)" in
  x86_64) arch=amd64; expected=571f8063e1976e026047109f43a368553354e4e4c91b0bcc888c70f8f22626a9 ;;
  aarch64) arch=arm64; expected=639ce7d1b0b8935c07cd5340493139265d289c5a5e05f48276afd394e5d6facc ;;
  *) echo 'Unsupported CPU architecture' >&2; exit 1 ;;
esac
elevate=()
if (( EUID != 0 )); then elevate=(sudo --); sudo -v; fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
package="terx-$version-linux-$arch"
archive=$package.tar.gz
manifest=$package.manifest.json
for asset in "$archive" "$archive.sig" "$manifest" release.pub; do
  curl -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 10 --max-time 180 \
    "https://github.com/$repo/releases/download/v$version/$asset" -o "$work/$asset"
done
(
  cd -- "$work"
  printf '%s  %s\n' "$expected" "$archive" "$fingerprint" release.pub | sha256sum --strict -c -
  { printf '\x30\x2a\x30\x05\x06\x03\x2b\x65\x70\x03\x21\x00'; cat release.pub; } > release-key.der
  openssl pkeyutl -verify -pubin -inkey release-key.der -keyform DER \
    -rawin -in "$archive" -sigfile "$archive.sig"
  tar -xzf "$archive"
)

if $update; then
  status=$("${elevate[@]}" /opt/terx/node/terx-node release-check \
    -manifest "$work/$manifest" -binary "$work/$package/terx-node")
  [[ $status == candidate || $status == current ]] || { echo 'Node release preflight did not approve this package.' >&2; exit 1; }
  args=(update-node "$work/$manifest" "$work/release.pub" "$fingerprint" reserved)
  if [[ -n $origin ]]; then args+=("$origin"); fi
  "${elevate[@]}" bash "$work/$package/install.sh" "${args[@]}"
  exit
fi
if systemctl is-active --quiet terx-agent.service || [[ -e /var/lib/terx/core-operations/.installed ]]; then
  echo 'Node уже установлена. Выберите обновление.' >&2
  exit 1
fi
if [[ -f /var/lib/terx/node/agent-config.json && ! -d /var/lib/terx/core-operations ]]; then
  echo 'Обнаружена прежняя установка Node. Для нового режима используйте чистую VPS.' >&2
  exit 1
fi

printf '%s\n' 'Токен подключит VPS к Panel и разрешит управление Xray и sing-box, TLS и клиентскими TCP/UDP-портами 443–65535.'
read -r -s -p 'Одноразовый токен ноды: ' token
printf '\n'
[[ $token =~ ^[0-9a-f]{64}$ ]] || { echo 'Некорректный токен ноды' >&2; exit 1; }
printf '%s\n' "$token" | "${elevate[@]}" bash "$work/$package/install.sh" managed-node \
  "$work/$manifest" "$work/release.pub" "$fingerprint" "$origin" skip panel-managed panel "$tls_domain"
unset token
