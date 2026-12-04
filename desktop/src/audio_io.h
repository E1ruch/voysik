#pragma once

#include <QAudioSink>
#include <QAudioSource>
#include <QByteArray>
#include <QIODevice>
#include <QMutex>

#include <functional>
#include <memory>
#include <thread>

namespace livekit {
class AudioSource;
class AudioStream;
class Track;
}

class Microphone final {
public:
    Microphone();
    ~Microphone();

    void start(std::shared_ptr<livekit::AudioSource> source, std::function<void()> failed);
    void stop();

private:
    void capture(QIODevice &device);

    std::unique_ptr<QAudioSource> input_;
    std::shared_ptr<livekit::AudioSource> source_;
    std::function<void()> failed_;
    QByteArray pending_;
    int channelCount_ = 0;
};

class RemotePlayback final : public QIODevice {
public:
    explicit RemotePlayback(const std::shared_ptr<livekit::Track> &track);
    ~RemotePlayback() override;

    bool isSequential() const override { return true; }
    qint64 bytesAvailable() const override;

protected:
    qint64 readData(char *data, qint64 length) override;
    qint64 writeData(const char *, qint64) override { return -1; }

private:
    void receive();

    QMutex mutex_;
    QByteArray pending_;
    std::shared_ptr<livekit::AudioStream> stream_;
    std::unique_ptr<QAudioSink> output_;
    std::jthread reader_;
};
