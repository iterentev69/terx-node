# TerX Node

Текущий выпуск — **0.7.1**. Установщик для Ubuntu 24.04 предлагает установку и обновление.

```bash
curl -fsSLo terx-node-install.sh https://github.com/iterentev69/terx-node/releases/latest/download/install-terx.sh && bash terx-node-install.sh
```

## Обновление работающей Node

```bash
read -r -p 'HTTPS-адрес регистрации Node API: ' terx_node_origin
if [[ -n "$terx_node_origin" ]]; then
  curl -fsSLo terx-node-install.sh https://github.com/iterentev69/terx-node/releases/latest/download/install-terx.sh &&
    bash terx-node-install.sh --update "$terx_node_origin"
fi
```

При обновлении с 0.7.0 укажите HTTPS-адрес регистрации Node API из команды добавления ноды. Это закрепляет ключ подписи Panel для операций с ядрами.

[Заметки к выпуску](https://github.com/iterentev69/terx-node/releases/tag/v0.7.1)
