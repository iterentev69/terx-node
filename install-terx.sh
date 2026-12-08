#!/usr/bin/env bash
set -euo pipefail
umask 077

readonly version=0.6.12
readonly fingerprint=a0375657bac805be1d9867ed92b30aacab2794b6e7dd6dcb62406671c74b792f
readonly repo=iterentev69/terx-node

case "${1:-}" in
  -h|--help) printf 'Usage: %s [https://api.example.org | --update]\n' "${0##*/}"; exit 0 ;;
esac
[[ $# -le 1 ]] || exit 2
update=false
if [[ ${1:-} == --update ]]; then
  update=true
elif [[ $# -eq 1 ]]; then
  origin=$1
else
  read -r -p 'Домен регистрации Node API (например api.example.org): ' domain
  origin=https://${domain#https://}
fi
$update || [[ $origin =~ ^https://[a-zA-Z0-9.-]+(:[0-9]+)?$ ]] || {
  echo 'Некорректный адрес регистрации Node API' >&2; exit 2;
}

case "$(uname -m)" in
  x86_64) arch=amd64; expected=6e1acd6dfe7c10aed016f7e39044f04704175fb686971460a400ad4910151f6e ;;
  aarch64) arch=arm64; expected=a8815cc5b98674cdb91656a6f77586cd3399925fe849f50da63460c9ea270495 ;;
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
  if [[ $status == current ]]; then printf '%s\n' 'TerX Node already uses this release.'; exit; fi
  [[ $status == candidate ]] || { echo 'Node release preflight did not approve this package.' >&2; exit 1; }
  "${elevate[@]}" bash "$work/$package/install.sh" update-node \
    "$work/$manifest" "$work/release.pub" "$fingerprint" reserved
  exit
fi
if [[ -x /opt/terx/node/terx-node ]]; then echo 'Node is installed. Use --update.' >&2; exit 1; fi

cores=skip
if [[ -t 0 ]]; then
  while true; do
    read -r -p 'Установить ядра: оба [Enter], 1 — Xray, 2 — sing-box, 0 — пропустить: ' choice
    case "$choice" in
      '') cores=both; break ;;
      1) cores=xray; break ;;
      2) cores=sing-box; break ;;
      0) break ;;
      *) printf '%s\n' 'Нажмите Enter или введите 1, 2 или 0.' >&2 ;;
    esac
  done
fi

mode=()
if [[ -t 0 && $cores != skip ]]; then
  read -r -p 'Разрешить Panel Managed для выбранных ядер (TCP/UDP 443–65535)? [y/N]: ' consent
  if [[ $consent == y || $consent == Y ]]; then
    while true; do
      read -r -p 'Сертификат: Panel Managed Certificate [Enter], 1 — Local ACME, 2 — Existing Certificate: ' choice
      case "$choice" in
        '') source=panel; break ;;
        1) source=local-acme; break ;;
        2) source=existing; break ;;
        *) printf '%s\n' 'Нажмите Enter или введите 1 или 2.' >&2 ;;
      esac
    done
    read -r -p 'Общий TLS-домен ноды (например node.example.org): ' tls_domain
    mode=(panel-managed "$source" "${tls_domain,,}")
    if [[ $source == existing ]]; then
      read -r -p 'Абсолютный путь к локальному TLS-сертификату: ' certificate
      read -r -p 'Абсолютный путь к локальному закрытому ключу TLS: ' key
      mode+=("$certificate" "$key")
    fi
  fi
fi

read -r -s -p 'Одноразовый токен ноды: ' token
printf '\n'
[[ $token =~ ^[0-9a-f]{64}$ ]] || { echo 'Некорректный токен ноды' >&2; exit 1; }
printf '%s\n' "$token" | "${elevate[@]}" bash "$work/$package/install.sh" managed-node \
  "$work/$manifest" "$work/release.pub" "$fingerprint" "$origin" "$cores" "${mode[@]}"
unset token
if [[ -t 0 && ${mode[1]:-local-acme} == local-acme && $cores != skip ]]; then
  if ! "${elevate[@]}" /opt/terx/node/terx-node firewall-http01; then
    printf '%s\n' 'Node зарегистрирован. Не удалось добавить правило HTTP-01. Повторите sudo /opt/terx/node/terx-node firewall-http01.' >&2
  fi
fi
printf '%s\n' 'После применения профиля проверьте клиентский порт командой sudo /opt/terx/node/terx-node firewall-open.'
