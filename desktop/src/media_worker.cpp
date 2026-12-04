#include "media_worker.h"
#include "audio_io.h"

#include <livekit/livekit.h>

#include <chrono>
#include <exception>
#include <map>
#include <stdexcept>
#include <utility>

struct MediaWorker::Connection final : livekit::RoomDelegate {
    Connection(MediaWorker &owner, quint64 attempt)
        : owner(owner), attempt(attempt) {
        room.setDelegate(this);
    }

    ~Connection() override {
        microphone.stop();
        playback.clear();
        room.setDelegate(nullptr);
    }

    void onReconnecting(livekit::Room &, const livekit::ReconnectingEvent &) override {
        emit owner.eventReceived(attempt, Event::Reconnecting);
    }

    void onReconnected(livekit::Room &, const livekit::ReconnectedEvent &) override {
        emit owner.eventReceived(attempt, Event::Reconnected);
    }

    void onDisconnected(livekit::Room &, const livekit::DisconnectedEvent &) override {
        emit owner.eventReceived(attempt, Event::Disconnected);
    }

    void onTrackSubscribed(livekit::Room &, const livekit::TrackSubscribedEvent &event) override {
        if (!event.track || event.track->kind() != livekit::TrackKind::KIND_AUDIO) {
            return;
        }
        auto *worker = &owner;
        QMetaObject::invokeMethod(worker, [worker, id = attempt, track = event.track] {
            if (auto &current = worker->connection_; current && current->attempt == id) {
                try {
                    if (!current->playback.contains(track->sid())) {
                        current->playback.emplace(track->sid(), std::make_unique<RemotePlayback>(track));
                    }
                } catch (const std::exception &) {
                    emit worker->playbackFailed(id);
                }
            }
        }, Qt::QueuedConnection);
    }

    void onTrackUnsubscribed(livekit::Room &, const livekit::TrackUnsubscribedEvent &event) override {
        if (!event.track) {
            return;
        }
        auto *worker = &owner;
        QMetaObject::invokeMethod(worker, [worker, id = attempt, sid = event.track->sid()] {
            if (auto &current = worker->connection_; current && current->attempt == id) {
                current->playback.erase(sid);
            }
        }, Qt::QueuedConnection);
    }

    MediaWorker &owner;
    quint64 attempt;
    Microphone microphone;
    std::shared_ptr<livekit::AudioSource> source;
    std::shared_ptr<livekit::LocalAudioTrack> track;
    std::map<std::string, std::unique_ptr<RemotePlayback>> playback;
    livekit::Room room;
};

MediaWorker::MediaWorker() = default;

MediaWorker::~MediaWorker() {
    disconnectRoom();
    if (initialized_) {
        livekit::shutdown();
    }
}

void MediaWorker::connectRoom(quint64 attempt, QString url, QString token) {
    disconnectRoom();
    try {
        if (!initialized_) {
            initialized_ = livekit::initialize(livekit::LogLevel::Warn);
            if (!initialized_) {
                throw std::runtime_error("Unable to initialize LiveKit");
            }
        }
        connection_ = std::make_unique<Connection>(*this, attempt);
        livekit::RoomOptions options;
        options.join_retries = 0;
        options.connect_timeout = std::chrono::seconds(8);
        const auto connected = connection_->room.connect(url.toStdString(), token.toStdString(), options);
        if (connected) {
            emit eventReceived(attempt, Event::Connected);
            return;
        }
    } catch (const std::exception &) {
        // The SDK may include the endpoint or credentials in its exceptions.
    }
    emit eventReceived(attempt, Event::Failed);
    disconnectRoom();
}

void MediaWorker::disconnectRoom() {
    connection_.reset();
}

void MediaWorker::setMicrophoneEnabled(quint64 attempt, bool enabled) {
    if (!connection_ || connection_->attempt != attempt) {
        return;
    }
    auto &call = *connection_;
    try {
        if (!enabled) {
            call.microphone.stop();
            if (call.track) {
                call.track->mute();
            }
            emit microphoneChanged(attempt, false, {});
            return;
        }
        if (!call.track) {
            const auto participant = call.room.localParticipant().lock();
            if (!participant) {
                throw std::runtime_error("No local participant");
            }
            call.source = std::make_shared<livekit::AudioSource>(48000, 1);
            call.track = participant->publishAudioTrack("microphone", call.source, livekit::TrackSource::SOURCE_MICROPHONE);
        }
        call.microphone.start(call.source, [this, attempt] {
            QMetaObject::invokeMethod(this, [this, attempt] {
                if (connection_ && connection_->attempt == attempt) {
                    setMicrophoneEnabled(attempt, false);
                    emit microphoneChanged(attempt, false, tr("Микрофон отключился. Проверьте устройство."));
                }
            }, Qt::QueuedConnection);
        });
        call.track->unmute();
        emit microphoneChanged(attempt, true, {});
    } catch (const std::exception &) {
        call.microphone.stop();
        emit microphoneChanged(attempt, false, tr("Не удалось запустить микрофон. Проверьте устройство и разрешения."));
    }
}
