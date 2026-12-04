#include "room_session.h"

#include <QCoreApplication>
#include <QHostAddress>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QPermissions>

#include <utility>

RoomSession::RoomSession(QUrl apiUrl) : apiUrl_(std::move(apiUrl)), media_(new MediaWorker) {
    media_->moveToThread(&mediaThread_);
    connect(&mediaThread_, &QThread::finished, media_, &QObject::deleteLater);
    connect(media_, &MediaWorker::eventReceived, this, &RoomSession::handleMediaEvent, Qt::QueuedConnection);
    connect(media_, &MediaWorker::microphoneChanged, this, [this](quint64 attempt, bool enabled, const QString &error) {
        if (attempt == attempt_) {
            emit microphoneChanged(enabled, error);
        }
    }, Qt::QueuedConnection);
    connect(media_, &MediaWorker::playbackFailed, this, [this](quint64 attempt) {
        if (attempt == attempt_) {
            emit audioError(tr("Не удалось воспроизвести звук. Проверьте устройство вывода."));
        }
    }, Qt::QueuedConnection);
    mediaThread_.start();
}

RoomSession::~RoomSession() {
    if (reply_) {
        reply_->disconnect(this);
    }
    mediaThread_.quit();
    mediaThread_.wait();
}

void RoomSession::join(const QString &displayName, const QString &inviteCode) {
    if (state_ != State::Idle && state_ != State::Failed) {
        return;
    }
    const auto attempt = ++attempt_;
    QNetworkRequest request(apiUrl_.resolved(QUrl(QStringLiteral("/v1/voice/join"))));
    request.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    request.setTransferTimeout(8000);
    const QJsonObject data{
        {QStringLiteral("displayName"), displayName.trimmed()},
        {QStringLiteral("inviteCode"), inviteCode.trimmed()},
    };
    auto *reply = network_.post(request, QJsonDocument(data).toJson(QJsonDocument::Compact));
    reply_ = reply;
    connect(reply, &QNetworkReply::finished, this, [this, attempt, reply] { finishGuestJoin(attempt, reply); });
    setState(State::Authorizing);
}

quint64 RoomSession::beginChannelJoin() {
    if (state_ != State::Idle && state_ != State::Failed) {
        return 0;
    }
    const auto attempt = ++attempt_;
    setState(State::Authorizing);
    return attempt;
}

void RoomSession::finishChannelJoin(quint64 attempt, int status, const QJsonObject &access) {
    if (attempt != attempt_ || state_ != State::Authorizing) {
        return;
    }
    if (status == 200) {
        connectWithAccess(attempt, access);
    } else {
        setState(State::Failed, status == 403 || status == 404
            ? tr("Голосовой канал недоступен. Обновите список каналов.")
            : tr("Не удалось войти в голосовой канал. Повторите попытку."));
    }
}

void RoomSession::leave() {
    ++attempt_;
    if (reply_) {
        reply_->abort();
    }
    QMetaObject::invokeMethod(media_, &MediaWorker::disconnectRoom, Qt::QueuedConnection);
    roomName_.clear();
    setState(State::Idle);
    emit microphoneChanged(false, {});
}

void RoomSession::setMicrophoneEnabled(bool enabled) {
    if (state_ != State::Connected && (enabled || state_ != State::Reconnecting)) {
        emit microphoneChanged(false, {});
        return;
    }
    const auto attempt = attempt_;
    auto *app = QCoreApplication::instance();
    const QMicrophonePermission permission;
    if (enabled && app->checkPermission(permission) != Qt::PermissionStatus::Granted) {
        app->requestPermission(permission, this, [this, attempt](const QPermission &result) {
            if (attempt != attempt_) {
                return;
            }
            if (result.status() != Qt::PermissionStatus::Granted) {
                emit microphoneChanged(false, tr("Разрешите Voysik доступ к микрофону в настройках системы."));
            } else if (state_ == State::Connected) {
                requestMicrophoneFromWorker(attempt, true);
            } else {
                emit microphoneChanged(false, {});
            }
        });
        return;
    }
    requestMicrophoneFromWorker(attempt, enabled);
}

void RoomSession::requestMicrophoneFromWorker(quint64 attempt, bool enabled) {
    auto *worker = media_;
    QMetaObject::invokeMethod(worker, [worker, attempt, enabled] {
        worker->setMicrophoneEnabled(attempt, enabled);
    }, Qt::QueuedConnection);
}

void RoomSession::finishGuestJoin(quint64 attempt, QNetworkReply *reply) {
    reply->deleteLater();
    if (reply_ == reply) {
        reply_.clear();
    }
    if (attempt != attempt_) {
        return;
    }
    const auto status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    if (status != 200 || reply->error() != QNetworkReply::NoError) {
        setState(State::Failed, status == 403
            ? tr("Приглашение недействительно или истекло.")
            : tr("Не удалось получить доступ к комнате. Проверьте адрес сервера и повторите попытку."));
        return;
    }
    connectWithAccess(attempt, QJsonDocument::fromJson(reply->readAll()).object());
}

void RoomSession::connectWithAccess(quint64 attempt, const QJsonObject &access) {
    roomName_ = access.value(QStringLiteral("room")).toObject().value(QStringLiteral("name")).toString();
    const auto mediaUrl = access.value(QStringLiteral("livekitUrl")).toString();
    const auto token = access.value(QStringLiteral("accessToken")).toString();
    const QUrl endpoint(mediaUrl);
    const auto loopback = endpoint.host() == QStringLiteral("localhost") || QHostAddress(endpoint.host()).isLoopback();
    const auto allowedScheme = endpoint.scheme() == QStringLiteral("wss")
        || (loopback && endpoint.scheme() == QStringLiteral("ws"));
    if (roomName_.isEmpty() || token.isEmpty() || !endpoint.isValid() || endpoint.host().isEmpty() ||
        !allowedScheme || !endpoint.userInfo().isEmpty()) {
        setState(State::Failed, tr("Сервер вернул неполные данные комнаты."));
        return;
    }
    setState(State::Connecting, roomName_);
    auto *worker = media_;
    QMetaObject::invokeMethod(worker, [worker, attempt, mediaUrl, token] {
        worker->connectRoom(attempt, mediaUrl, token);
    }, Qt::QueuedConnection);
}

void RoomSession::handleMediaEvent(quint64 attempt, MediaWorker::Event event) {
    if (attempt != attempt_) {
        return;
    }
    switch (event) {
    case MediaWorker::Event::Connected:
    case MediaWorker::Event::Reconnected:
        setState(State::Connected, roomName_);
        break;
    case MediaWorker::Event::Reconnecting:
        setState(State::Reconnecting, roomName_);
        break;
    case MediaWorker::Event::Disconnected:
    case MediaWorker::Event::Failed:
        ++attempt_;
        QMetaObject::invokeMethod(media_, &MediaWorker::disconnectRoom, Qt::QueuedConnection);
        setState(State::Failed, tr("Связь с голосовым сервером прервалась. Попробуйте войти снова."));
        emit microphoneChanged(false, {});
        break;
    }
}

void RoomSession::setState(State state, const QString &detail) {
    state_ = state;
    emit stateChanged(state, detail);
}
