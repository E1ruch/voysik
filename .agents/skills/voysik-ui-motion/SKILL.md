---
name: voysik-ui-motion
description: Implement or assess Voysik desktop screens and transitions in Qt Quick and QML, including QML models, reduced motion, and frame pacing at a 120 Hz display refresh rate.
---

# Интерфейс и анимации Voysik

- Размещай новые экраны в планируемом QML-модуле `desktop/qml/`. Для прототипа используй своё окно Qt Quick. `QQuickWindow` поддерживает потоковый цикл рендера в подходящей конфигурации. [Qt Quick Scene Graph](https://doc.qt.io/qt-6/qtquick-visualcanvas-scenegraph.html)
- Подключай экран к состоянию C++ через свойства `QObject` и модели Qt. Действия пользователя вызывают методы сессии, сеть и аудио продолжают работать через `RoomSession`, `MediaWorker` и `audio_io`. Обновления уровней микрофона объединяй перед передачей в QML.
- Для частых переходов используй прозрачность и преобразования элементов. Выбирай `Animator`, когда значения промежуточных кадров нужны только рендереру. Для участников используй лёгкие делегаты `ListView`. Оставляй состояние mute, ошибки и фокус различимыми при уменьшенном движении. [Animator](https://doc.qt.io/qt-6/qml-qtquick-animator.html) · [Производительность Qt Quick](https://doc.qt.io/qt-6/qtquick-performance.html)
- Проверяй анимацию на видимом окне в оптимизированной сборке. Используй сценарий, параметры и порог из [ROADMAP.md](../../../ROADMAP.md). Записывай интервалы кадров во время движения и частоту дисплея. Отчёт о 120 FPS опирается на замеры, а успешный CTest подтверждает запуск.
