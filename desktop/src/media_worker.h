#pragma once

#include <QObject>
#include <QString>

#include <memory>

class MediaWorker final : public QObject {
    Q_OBJECT

public:
    enum class Event {
        Connected,
        Reconnecting,
        Reconnected,
        Disconnected,
        Failed,
    };
    Q_ENUM(Event)

    MediaWorker();
    ~MediaWorker() override;

    void connectRoom(quint64 attempt, QString url, QString token);
    void disconnectRoom();
    void setMicrophoneEnabled(quint64 attempt, bool enabled);

signals:
    void eventReceived(quint64 attempt, MediaWorker::Event event);
    void microphoneChanged(quint64 attempt, bool enabled, const QString &error);
    void playbackFailed(quint64 attempt);

private:
    struct Connection;
    std::unique_ptr<Connection> connection_;
    bool initialized_ = false;
};
