# Установка и запуск

Для быстрого запуска установите Grom из релиза GitHub. Веб-интерфейс встроен в бинарник сервера. Настройки для публичного сервера описаны в разделе [«Конфигурация»](configuration.md).

## Скачать с GitHub Releases {#download-from-github-releases}

Готовые пакеты публикуются с каждым [релизом GitHub](https://github.com/solargate/grom/releases):

| Артефакт | Содержимое |
|----------|------------|
| `grom-<version>-linux-amd64.tar.gz` | Бинарник сервера + `config-examples/` + `grom.service` |
| `grom-<version>-darwin-arm64.zip` | Бинарник сервера + `config-examples/` (Apple Silicon) |
| `grom-<version>-darwin-amd64.zip` | Бинарник сервера + `config-examples/` (Intel Mac) |
| `grom-<version>-windows-amd64.zip` | Бинарник сервера + `config-examples/` |

В том же релизе доступен Android-клиент `grom-<version>.apk`.

## Запуск {#run}

1. Скачайте и распакуйте серверный архив для вашей ОС и архитектуры. Откройте терминал в распакованном каталоге, где находятся бинарник и `config-examples/`.
2. Скопируйте пример для локального HTTP в `config.yaml` и задайте в `auth.jwt_secret` длинный случайный секрет.
3. Запустите сервер с этим файлом.

**Linux и macOS**

```bash
cp config-examples/config.dev.notls.yaml config.yaml
# Перед запуском задайте auth.jwt_secret в config.yaml.
./grom --config config.yaml
```

**Windows PowerShell**

```powershell
Copy-Item config-examples/config.dev.notls.yaml config.yaml
# Перед запуском задайте auth.jwt_secret в config.yaml.
.\grom.exe --config config.yaml
```

Откройте `http://localhost:8080/` в браузере. Зарегистрируйтесь и войдите. Пример использует HTTP и предназначен для локальной проверки. Настройте [TLS](configuration.md#tls-profiles), прежде чем открывать доступ к серверу из интернета.

Без `--config` (или `-c`) Grom ищет `config.yaml` в текущем рабочем каталоге. Относительные пути хранилища отсчитываются от каталога бинарника.

Android-клиент может подключиться к тому же серверу, если устройство имеет к нему доступ. Укажите адрес сервера, доступный с этого устройства. Выбор адреса и вход описаны в [обзоре для пользователя](../user/overview.md). Swagger UI доступен по пути `/api/docs/` на работающем сервере.

## Запуск как служба systemd {#systemd}

В Linux с systemd откройте терминал в распакованном каталоге релиза, где находятся `grom` и `grom.service`. При новой установке создайте системную учётную запись и установите файлы. Если в вашем дистрибутиве `nologin` находится по другому пути, укажите его в команде `useradd`.

```bash
sudo useradd --system --user-group --home-dir /var/lib/grom --no-create-home --shell /usr/sbin/nologin grom
sudo install -o root -g root -m 0755 grom /usr/local/bin/grom
sudo install -o root -g root -m 0644 grom.service /etc/systemd/system/grom.service
sudo install -d -o root -g grom -m 0750 /etc/grom
sudo install -o root -g grom -m 0640 config-examples/config.prod.notls.yaml /etc/grom/config.yaml
sudoedit /etc/grom/config.yaml
```

Задайте в `auth.jwt_secret` длинный случайный секрет и замените раздел `storage`, как показано ниже. systemd создаст для службы каталог `/var/lib/grom`, а Grom создаст подкаталоги.

```yaml
storage:
  driver: bbolt
  location: /var/lib/grom/data
  temp_dir: /var/lib/grom/tmp
```

Конфигурация HTTP подходит для локальной проверки. Grom слушает на всех интерфейсах, поэтому на время проверки ограничьте доступ к порту 8080 и настройте [TLS](configuration.md#tls-profiles), прежде чем открывать сервер в интернет.

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now grom
systemctl status grom
sudo journalctl -u grom -f
```

Нажмите `Ctrl+C`, чтобы выйти из просмотра журнала, и проверьте ответ сервера командой `curl -fsS http://localhost:8080/api/v1/server-info`.

### TLS и порты ниже 1024

Для `autocert` настройте [TLS](configuration.md#tls-profiles), сохраните указанные выше абсолютные пути хранилища и задайте `/var/lib/grom/acme-cache` в `server.tls.autocert.cache_dir`. Встроенный `autocert` использует порт 80 для ACME и по умолчанию порт 443 для HTTPS. Чтобы использовать эти порты или любой другой порт ниже 1024, выполните `sudo systemctl edit grom` и добавьте следующие параметры.

```ini
[Service]
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_BIND_SERVICE
```

После изменения конфигурации или параметров службы выполните `sudo systemctl restart grom`. Для статического TLS предоставьте пользователю `grom` доступ на чтение к сертификату и ключу по указанным в конфигурации абсолютным путям.

### Переход на systemd и обновление

- **Переход с ручного запуска.** Остановите старый процесс и [сделайте резервную копию](backup-restore.md) конфигурации и данных. Установите файлы службы по инструкции выше и поместите действующую конфигурацию в `/etc/grom/config.yaml` с указанными правами. Сохраните драйвер хранилища и секреты. Задайте абсолютные пути для хранилища, временных файлов, базы bbolt при отдельном размещении, файлов TLS или кэша ACME. Прежние относительные пути отсчитывайте от каталога старого бинарника. Скопируйте данные по заданным путям и предоставьте пользователю `grom` доступ к ним. Если службе нужно писать за пределами `/var/lib/grom`, создайте нужные каталоги, дайте `grom` доступ на запись и добавьте их пути через `ReadWritePaths=` в секции `[Service]` с помощью `sudo systemctl edit grom` до запуска.
- **Обновление службы.** Выполните `sudo systemctl stop grom` и [сделайте резервную копию](backup-restore.md). Из каталога нового релиза повторите команды `install` для бинарника и файла службы. Сохраните конфигурацию, переопределения systemd и данные. Выполните `sudo systemctl daemon-reload` и `sudo systemctl start grom`, затем проверьте статус и журнал.

## Дальше {#next-steps}

- Выберите профиль TLS и драйвер хранилища (`bbolt` для обычных установок; `file` в основном для тестов / крошечных инстансов) — [Конфигурация](configuration.md)
- Создайте резервную копию данных сервера и проверьте восстановление — [Резервное копирование и восстановление](backup-restore.md)
- При желании включите email для сброса пароля (`mailer` + `auth.reset.public_base_url`) — [Конфигурация — Mailer и сброс пароля](configuration.md#mailer-and-password-reset)
- При желании включите ALTCHA captcha на регистрацию/вход/«забыли пароль» (`auth.captcha.enabled`) — [Конфигурация — Auth captcha](configuration.md#auth-captcha-altcha)
- Сгенерируйте самоподписанные сертификаты для локального HTTPS — `grom gencerts` (см. раздел TLS в конфигурации)
- Обзор продукта для клиента — [Обзор для пользователя](../user/overview.md)
- Справка API в браузере — `/api/docs/` на работающем сервере

## Сборка из исходников {#build-from-source}

### Требования {#requirements}

- Go 1.26+
- Flutter SDK `>=3.4.0 <4.0.0` (для встроенного веб-UI и сборок Android)
- Python 3 (сайт документации MkDocs и tooling `server-catalog.yaml`; `make web` / `make android-*` пересобирают каталог)
- Make

### Сборка {#build}

Из корня репозитория:

```bash
make grom    # swagger + Flutter web + Go-бинарник → cmd/grom/grom
make test    # тесты Go и Flutter
make cli     # только Go-бинарник (без пересборки Flutter web)
make web     # Flutter web → internal/web/dist
```

Другие полезные цели: `make apidoc` (перегенерация OpenAPI), `make catalog` (Dart-каталог серверов), `make android-apk`, `make clean`.

После сборки перейдите в `cmd/grom` и выполните [шаги запуска](#run), используя бинарник и примеры конфигурации из этого каталога.
