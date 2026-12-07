# Работа с Voysik

- `desktop/` содержит C++-клиент. `RoomSession` владеет состоянием комнаты. `MediaWorker` работает с LiveKit вне GUI-потока. `audio_io` отвечает за захват и воспроизведение PCM.
- `AccountSession` ведёт вход и синхронизацию профиля в клиенте. `credential_store` хранит refresh token через API операционной системы.
- `CommunitySession` ведёт списки сообществ и каналов для Qt Quick. Запросы с access token проходят через `AccountSession`, а подключением к голосовому каналу управляет `RoomSession`.
- `ChatSession` загружает историю выбранного текстового канала, хранит черновики и повторяет отправку через `AccountSession`. Qt Quick получает сообщения через модель Qt.
- `server/` содержит Go API, выпуск токенов и работу с PostgreSQL. `infra/` содержит локальный стек Docker Compose.
- `server/migrations/` содержит миграции PostgreSQL. Новые изменения схемы добавляются отдельным файлом с новым номером. `desktop/qml/` содержит нативные экраны входа и сообществ.
- [README.md](README.md) описывает текущий запуск и команды проверки. [ROADMAP.md](ROADMAP.md) описывает запланированные этапы и критерии готовности.

## Проектные навыки

- [voysik-change-check](.agents/skills/voysik-change-check/SKILL.md) подбирает проверку для изменения клиента, API или инфраструктуры.
- [voysik-ui-motion](.agents/skills/voysik-ui-motion/SKILL.md) описывает границу C++ и QML, реализацию анимаций и измерение кадров.
