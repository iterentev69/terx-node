# TerX Node

Версионный выпуск для приёмки — **0.7.6**. Новый выпуск будет переведён в Latest после приёмки. Команды ниже используют канал Latest. Установщик для Ubuntu 24.04 предлагает установку и обновление.

```bash
curl -fsSLo terx-node-install.sh https://github.com/iterentev69/terx-node/releases/latest/download/install-terx.sh && bash terx-node-install.sh
```

## Обновление работающей Node

```bash
curl -fsSLo terx-node-install.sh https://github.com/iterentev69/terx-node/releases/latest/download/install-terx.sh &&
  bash terx-node-install.sh --update &&
  /opt/terx/node/terx-node version
```

При обновлении с 0.7.0 укажите HTTPS-адрес регистрации Node API из команды добавления ноды. Передайте адрес аргументом после `--update`. Это закрепляет ключ подписи Panel для операций с ядрами.

[Заметки к выпуску](https://github.com/iterentev69/terx-node/releases/tag/v0.7.6)
