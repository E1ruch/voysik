#include "audio_io.h"

#include <QAudioDevice>
#include <QMediaDevices>
#include <QMutexLocker>

#include <livekit/livekit.h>

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <stdexcept>
#include <utility>
#include <vector>

namespace {
constexpr int voiceRate = 48000;
constexpr int samplesPerFrame = voiceRate / 100;
constexpr int outputChannels = 2;
constexpr auto outputLimit = voiceRate * outputChannels * sizeof(std::int16_t) / 10;

QAudioFormat voiceFormat(int channels) {
    QAudioFormat format;
    format.setSampleRate(voiceRate);
    format.setChannelCount(channels);
    format.setSampleFormat(QAudioFormat::Int16);
    return format;
}
}

Microphone::Microphone() = default;

Microphone::~Microphone() {
    stop();
}

void Microphone::start(std::shared_ptr<livekit::AudioSource> source, std::function<void()> failed) {
    stop();
    const auto device = QMediaDevices::defaultAudioInput();
    auto format = voiceFormat(1);
    if (!device.isFormatSupported(format)) {
        format = voiceFormat(2);
    }
    if (device.isNull() || !device.isFormatSupported(format)) {
        throw std::runtime_error("No audio input supports the voice format");
    }

    channelCount_ = format.channelCount();
    source_ = std::move(source);
    failed_ = std::move(failed);
    input_ = std::make_unique<QAudioSource>(device, format);
    auto *captureDevice = input_->start();
    if (!captureDevice || input_->error() != QtAudio::NoError) {
        stop();
        throw std::runtime_error("Unable to start the audio input");
    }
    QObject::connect(captureDevice, &QIODevice::readyRead, input_.get(), [this, captureDevice] {
        capture(*captureDevice);
    });
    QObject::connect(input_.get(), &QAudioSource::stateChanged, input_.get(), [this](QtAudio::State state) {
        if (state == QtAudio::StoppedState && input_->error() != QtAudio::NoError && failed_) {
            std::exchange(failed_, {})();
        }
    });
}

void Microphone::stop() {
    failed_ = {};
    if (input_) {
        input_->stop();
        input_.reset();
    }
    pending_.clear();
    source_.reset();
}

void Microphone::capture(QIODevice &device) {
    pending_.append(device.readAll());
    const auto frameBytes = qsizetype(samplesPerFrame * channelCount_ * sizeof(std::int16_t));
    constexpr auto maxBufferedFrames = 5;
    if (pending_.size() > maxBufferedFrames * frameBytes) {
        const auto framesToDrop = pending_.size() / frameBytes - maxBufferedFrames;
        pending_.remove(0, framesToDrop * frameBytes);
    }
    if (pending_.size() < frameBytes || !failed_) {
        return;
    }
    try {
        livekit::AudioFrame frame(std::vector<std::int16_t>(samplesPerFrame), voiceRate, 1, samplesPerFrame);
        auto &pcm = frame.data();
        while (pending_.size() >= frameBytes) {
            for (int i = 0; i < samplesPerFrame; ++i) {
                std::int16_t samples[2]{};
                std::memcpy(samples, pending_.constData() + i * channelCount_ * sizeof(std::int16_t),
                    channelCount_ * sizeof(std::int16_t));
                pcm[i] = channelCount_ == 1 ? samples[0] : std::int16_t((int(samples[0]) + samples[1]) / 2);
            }
            pending_.remove(0, frameBytes);
            source_->captureFrame(frame);
        }
    } catch (const std::exception &) {
        if (failed_) {
            std::exchange(failed_, {})();
        }
    }
}

RemotePlayback::RemotePlayback(const std::shared_ptr<livekit::Track> &track) {
    const auto device = QMediaDevices::defaultAudioOutput();
    const auto format = voiceFormat(outputChannels);
    if (device.isNull() || !device.isFormatSupported(format)) {
        throw std::runtime_error("No audio output supports the voice format");
    }
    livekit::AudioStream::Options options;
    options.capacity = 8;
    stream_ = livekit::AudioStream::fromTrack(track, options);
    open(QIODevice::ReadOnly);
    output_ = std::make_unique<QAudioSink>(device, format);
    output_->setBufferSize(format.bytesForDuration(40000));
    output_->start(this);
    if (output_->error() != QtAudio::NoError) {
        throw std::runtime_error("Unable to start the audio output");
    }
    reader_ = std::jthread([this] { receive(); });
}

RemotePlayback::~RemotePlayback() {
    output_->stop();
    stream_->close();
    reader_.join();
}

qint64 RemotePlayback::bytesAvailable() const {
    return outputLimit + QIODevice::bytesAvailable();
}

qint64 RemotePlayback::readData(char *data, qint64 length) {
    QMutexLocker lock(&mutex_);
    const auto count = std::min<qint64>(length, pending_.size());
    std::memcpy(data, pending_.constData(), count);
    pending_.remove(0, count);
    std::memset(data + count, 0, length - count);
    return length;
}

void RemotePlayback::receive() {
    livekit::AudioFrameEvent event;
    while (stream_->read(event)) {
        const auto &frame = event.frame;
        if (frame.sampleRate() != voiceRate || (frame.numChannels() != 1 && frame.numChannels() != 2)) {
            continue;
        }
        const auto &pcm = frame.data();
        QByteArray stereo;
        if (frame.numChannels() == 1) {
            stereo.reserve(qsizetype(pcm.size() * sizeof(std::int16_t) * 2));
            for (const auto sample : pcm) {
                const auto *bytes = reinterpret_cast<const char *>(&sample);
                stereo.append(bytes, sizeof(sample));
                stereo.append(bytes, sizeof(sample));
            }
        } else {
            stereo = QByteArray(reinterpret_cast<const char *>(pcm.data()), qsizetype(pcm.size() * sizeof(pcm[0])));
        }
        QMutexLocker lock(&mutex_);
        pending_.append(stereo);
        if (pending_.size() > qsizetype(outputLimit)) {
            pending_.remove(0, pending_.size() - qsizetype(outputLimit));
        }
    }
}
