#pragma once

#include "media_worker.h"

#include <QNetworkAccessManager>
#include <QPointer>
#include <QThread>
#include <QUrl>

class QNetworkReply;
class QJsonObject;

class RoomSession final : public QObject {
    Q_OBJECT

public:
    enum class State { Idle, Authorizing, Connecting, Connected, Reconnecting, Failed };
    Q_ENUM(State)

    explicit RoomSession(QUrl apiUrl);
    ~RoomSession() override;

    void join(const QString &displayName, const QString &inviteCode);
    quint64 beginChannelJoin();
    void finishChannelJoin(quint64 attempt, int status, const QJsonObject &access);
    void leave();
    void setMicrophoneEnabled(bool enabled);

signals:
    void stateChanged(RoomSession::State state, const QString &detail);
    void microphoneChanged(bool enabled, const QString &error);
    void audioError(const QString &error);

private:
    void requestMicrophoneFromWorker(quint64 attempt, bool enabled);
    void finishGuestJoin(quint64 attempt, QNetworkReply *reply);
    void connectWithAccess(quint64 attempt, const QJsonObject &access);
    void handleMediaEvent(quint64 attempt, MediaWorker::Event event);
    void setState(State state, const QString &detail = {});

    QUrl apiUrl_;
    QNetworkAccessManager network_;
    QPointer<QNetworkReply> reply_;
    QThread mediaThread_;
    MediaWorker *media_ = nullptr;
    State state_ = State::Idle;
    quint64 attempt_ = 0;
    QString roomName_;
};
