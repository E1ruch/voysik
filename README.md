# Voysik

Десктопный клиент для общения и голосовых комнат в играх. Нативный экран Qt Quick принимает почту и пароль. Go API проверяет вход и сохраняет профиль. PostgreSQL хранит аккаунты, профили, комнаты и приглашения. LiveKit передаёт голос, а Qt Multimedia работает с микрофоном и устройством вывода.

[Дорожная карта продукта и дизайна](ROADMAP.md)

## Локальный запуск

Понадобятся Docker Compose, CMake 3.25+, Qt 6.12.1 с Qt Quick и Qt Multimedia, Xcode с Ninja на macOS или Visual Studio 2022 с пакетом C++ на Windows. Локальный пресет macOS собирает клиент для macOS 14.4 и новее. CMake скачивает LiveKit C++ SDK 1.13.2 и проверяет SHA-256 архива. Готовую распакованную копию можно указать через `-DVOYSIK_LIVEKIT_SDK_ROOT=<путь>`.

Запустите локальный стек из корня проекта.

```sh
docker compose -f infra/compose.yaml up --detach --build --wait
```

На macOS задайте путь к каталогу Qt из вашего установщика.

```sh
cmake --preset macos-debug -DCMAKE_PREFIX_PATH="$HOME/Qt/6.12.1/macos"
cmake --build --preset macos-debug
ctest --preset macos-debug
open build/macos-debug/desktop/Voysik.app
```

На Windows x64, пример для PowerShell.

```powershell
$env:PATH = "C:/Qt/6.12.1/msvc2022_64/bin;$env:PATH"
cmake --preset windows-debug "-DCMAKE_PREFIX_PATH=C:/Qt/6.12.1/msvc2022_64"
cmake --build --preset windows-debug
ctest --preset windows-debug
& .\build\windows-debug\desktop\RelWithDebInfo\Voysik.exe
```

### Проверка аккаунта

На стартовом экране введите `player@example.test` и пароль `voysik-local-password`. Для своей локальной учётки нажмите «Создать аккаунт». Пароль при регистрации должен содержать минимум 15 символов. После входа откроется «Мой профиль». Профиль хранится в PostgreSQL, а сессия восстанавливается из macOS Keychain или Windows Credential Manager.

Демонстрационный аккаунт и регистрация включены в локальном Compose. Для внешнего окружения используйте HTTPS, приватный PostgreSQL и отдельные секреты. Подтверждение почты, восстановление пароля и публичная регистрация входят в подготовку к бете.

### Проверка голоса

Во вкладке «Тест голоса» введите имя и локальный код `voysik-local`. Для проверки запустите два клиента на той же машине. Микрофон включается кнопкой после входа. Для разговора через два клиента на одной машине используйте гарнитуру, чтобы избежать акустической обратной связи.

Текущий аудиотракт использует PCM 48 кГц, 16 бит. Для устройств с другими форматами потребуется преобразование формата.

Адрес API по умолчанию — `http://127.0.0.1:8080`. Его можно сменить флагом `--api-url`. Локальные настройки Compose привязаны к loopback. Для проверки с разных устройств потребуется отдельный тестовый сервер с HTTPS, WSS и TURN.

## Проверки

Серверные проверки из каталога `server/`.

```sh
go vet ./...
go test -race ./...
```

Проверка локального входа, прав токена, сохранения профиля и конфликта версий на запущенном стеке.

```sh
python3 infra/profile_smoke.py
```

Проверка входа клиента в комнату без открытия окна и доступа к микрофону.

```sh
QT_QPA_PLATFORM=offscreen VOYSIK_SMOKE_INVITE=voysik-local \
  build/macos-debug/desktop/Voysik.app/Contents/MacOS/Voysik --smoke-room
```

Остановка локальных контейнеров с сохранением базы.

```sh
docker compose -f infra/compose.yaml down
```
