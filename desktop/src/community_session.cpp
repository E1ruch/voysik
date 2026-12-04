#include "community_session.h"
#include "account_session.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QJsonArray>
#include <QUuid>

#include <algorithm>
#include <optional>
#include <utility>

namespace {
const auto communitiesPath = QStringLiteral("/v1/communities");

QString readId(const QJsonObject &object) {
    const auto id = QUuid::fromString(object.value(QStringLiteral("id")).toString());
    return id.isNull() ? QString{} : id.toString(QUuid::WithoutBraces);
}

std::optional<QList<CommunityEntry>> readEntries(const QJsonDocument &document, const QString &kindKey) {
    if (!document.isArray()) {
        return std::nullopt;
    }
    const auto array = document.array();
    QList<CommunityEntry> rows;
    rows.reserve(array.size());
    for (const auto &value : array) {
        const auto object = value.toObject();
        CommunityEntry entry{readId(object), object.value(QStringLiteral("name")).toString(),
            object.value(kindKey).toString()};
        if (entry.id.isEmpty() || entry.name.isEmpty() || entry.kind.isEmpty()) {
            return std::nullopt;
        }
        rows.append(std::move(entry));
    }
    return rows;
}

bool validName(const QString &name) {
    return !name.isEmpty() && name.toUcs4().size() <= 40 && std::ranges::none_of(name, [](QChar character) {
        return character.category() == QChar::Other_Control;
    });
}
}

int CommunityList::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : static_cast<int>(rows_.size());
}

QVariant CommunityList::data(const QModelIndex &index, int role) const {
    if (!checkIndex(index, CheckIndexOption::IndexIsValid)) {
        return {};
    }
    const auto &entry = rows_.at(index.row());
    switch (role) {
    case ItemId: return entry.id;
    case ItemName: return entry.name;
    case ItemKind: return entry.kind;
    default: return {};
    }
}

QHash<int, QByteArray> CommunityList::roleNames() const {
    return {{ItemId, "itemId"}, {ItemName, "itemName"}, {ItemKind, "itemKind"}};
}

void CommunityList::replace(QList<CommunityEntry> rows) {
    beginResetModel();
    rows_ = std::move(rows);
    endResetModel();
}

CommunityEntry CommunityList::find(const QString &id) const {
    const auto match = std::ranges::find(rows_, id, &CommunityEntry::id);
    return match == rows_.end() ? CommunityEntry{} : *match;
}

CommunityEntry CommunityList::first() const {
    return rows_.isEmpty() ? CommunityEntry{} : rows_.first();
}

CommunitySession::CommunitySession(AccountSession &account, RoomSession &room) : account_(account), room_(room) {
    connect(&account_, &AccountSession::authenticatedChanged, this, [this](bool authenticated) {
        authenticated_ = authenticated;
        if (authenticated) {
            loadCommunities();
        } else {
            reset();
        }
    });
    connect(&room_, &RoomSession::stateChanged, this, &CommunitySession::setVoiceState);
    connect(&room_, &RoomSession::microphoneChanged, this, [this](bool enabled, const QString &error) {
        microphonePending_ = false;
        microphoneEnabled_ = enabled;
        audioError_ = error;
        emit voiceChanged();
    });
    connect(&room_, &RoomSession::audioError, this, [this](const QString &error) {
        audioError_ = error;
        emit voiceChanged();
    });
}

bool CommunitySession::canManage() const {
    return community_.kind == QStringLiteral("owner") || community_.kind == QStringLiteral("admin");
}

void CommunitySession::reload() {
    if (authenticated_ && !communitiesLoading_) {
        loadCommunities();
    }
}

void CommunitySession::loadCommunities(const QString &preferred) {
    communitiesLoading_ = true;
    emit loadingChanged();
    setStatus({});
    account_.requestAuthenticated("GET", communitiesPath, {},
        [this, preferred](int status, const QJsonDocument &data) {
            communitiesLoading_ = false;
            emit loadingChanged();
            auto rows = status == 200 ? readEntries(data, QStringLiteral("role")) : std::nullopt;
            if (!rows) {
                setStatus(tr("Не удалось загрузить сообщества. Обновите список."));
                return;
            }
            communities_.replace(std::move(*rows));
            auto selected = communities_.find(preferred.isEmpty() ? community_.id : preferred);
            setCommunity(selected.id.isEmpty() ? communities_.first() : std::move(selected));
        });
}

void CommunitySession::selectCommunity(const QString &id) {
    auto selected = communities_.find(id);
    if (!selected.id.isEmpty() && selected.id != community_.id) {
        setCommunity(std::move(selected));
    }
}

void CommunitySession::setCommunity(CommunityEntry selected) {
    const auto changed = community_.id != selected.id;
    community_ = std::move(selected);
    emit communityChanged();
    if (changed) {
        channels_.replace({});
        channel_ = {};
        emit channelChanged();
    }
    loadChannels();
}

void CommunitySession::loadChannels(const QString &preferred) {
    const auto load = ++channelLoad_;
    channelsLoading_ = !community_.id.isEmpty();
    emit loadingChanged();
    if (!channelsLoading_) {
        return;
    }
    setStatus({});
    const auto path = communitiesPath + u'/' + community_.id + QStringLiteral("/channels");
    account_.requestAuthenticated("GET", path, {}, [this, load, preferred](int status, const QJsonDocument &data) {
        if (load != channelLoad_) {
            return;
        }
        channelsLoading_ = false;
        emit loadingChanged();
        auto rows = status == 200 ? readEntries(data, QStringLiteral("type")) : std::nullopt;
        if (!rows) {
            if (status == 403 || status == 404) {
                channels_.replace({});
                channel_ = {};
                emit channelChanged();
            }
            setStatus(tr("Не удалось загрузить каналы. Обновите список."));
            return;
        }
        channels_.replace(std::move(*rows));
        auto selected = channels_.find(preferred.isEmpty() ? channel_.id : preferred);
        channel_ = selected.id.isEmpty() ? channels_.first() : std::move(selected);
        emit channelChanged();
    });
}

void CommunitySession::selectChannel(const QString &id) {
    auto selected = channels_.find(id);
    if (!selected.id.isEmpty() && selected.id != channel_.id) {
        channel_ = std::move(selected);
        emit channelChanged();
    }
}

void CommunitySession::createCommunity(const QString &name) {
    const auto trimmed = name.trimmed();
    if (!validName(trimmed)) {
        actionError_ = tr("Введите название длиной до 40 символов.");
        emit actionChanged();
        return;
    }
    submitCommunity(communitiesPath, {{QStringLiteral("name"), trimmed}}, 201, tr("Не удалось создать сообщество."));
}

void CommunitySession::acceptInvite(const QString &code) {
    const auto trimmed = code.trimmed();
    if (trimmed.isEmpty()) {
        actionError_ = tr("Введите код приглашения.");
        emit actionChanged();
        return;
    }
    submitCommunity(QStringLiteral("/v1/invites/accept"), {{QStringLiteral("code"), trimmed}}, 200,
        tr("Не удалось принять приглашение."));
}

void CommunitySession::submitCommunity(const QString &path, const QJsonObject &body, int expected, const QString &error) {
    submit(path, body, expected, error, [this](const QJsonObject &response) {
        const auto id = readId(response);
        if (id.isEmpty()) {
            return false;
        }
        loadCommunities(id);
        return true;
    });
}

void CommunitySession::createChannel(const QString &name, const QString &type) {
    const auto trimmed = name.trimmed();
    if (!validName(trimmed)) {
        actionError_ = tr("Введите название длиной до 40 символов.");
        emit actionChanged();
        return;
    }
    if (!canManage() || (type != QStringLiteral("text") && type != QStringLiteral("voice"))) {
        return;
    }
    const auto id = community_.id;
    submit(communitiesPath + u'/' + id + QStringLiteral("/channels"),
        {{QStringLiteral("name"), trimmed}, {QStringLiteral("type"), type}}, 201,
        tr("Не удалось создать канал."), [this, id](const QJsonObject &response) {
            const auto channelId = readId(response);
            if (channelId.isEmpty()) {
                return false;
            }
            if (community_.id == id) {
                loadChannels(channelId);
            }
            return true;
        });
}

void CommunitySession::createInvite() {
    if (!canManage()) {
        return;
    }
    submit(communitiesPath + u'/' + community_.id + QStringLiteral("/invites"), {{QStringLiteral("maxUses"), 1}},
        201, tr("Не удалось создать приглашение."), [this](const QJsonObject &response) {
            const auto code = response.value(QStringLiteral("code")).toString();
            if (code.isEmpty()) {
                return false;
            }
            emit inviteCreated(code);
            return true;
        });
}

void CommunitySession::copyInvite(const QString &code) {
    if (!code.isEmpty()) {
        QGuiApplication::clipboard()->setText(code);
    }
}

void CommunitySession::clearActionError() {
    if (!actionError_.isEmpty()) {
        actionError_.clear();
        emit actionChanged();
    }
}

void CommunitySession::submit(const QString &path, const QJsonObject &body, int expected, const QString &error,
    std::function<bool(const QJsonObject &)> onSuccess) {
    if (!authenticated_ || actionBusy_) {
        return;
    }
    actionBusy_ = true;
    actionError_.clear();
    emit actionChanged();
    account_.requestAuthenticated("POST", path, body,
        [this, expected, error, onSuccess = std::move(onSuccess)](int status, const QJsonDocument &data) {
            const auto response = data.object();
            const auto code = response.value(QStringLiteral("error")).toString();
            const auto succeeded = status == expected && onSuccess(response);
            actionBusy_ = false;
            if (code == QStringLiteral("invalid_invitation")) {
                actionError_ = tr("Приглашение недействительно, истекло или уже использовано.");
            } else if (status == 403 || status == 404) {
                actionError_ = tr("Действие недоступно. Обновите список сообществ.");
            } else if (!succeeded) {
                actionError_ = error;
            }
            emit actionChanged();
            if (succeeded) {
                emit actionSucceeded();
            }
        });
}

void CommunitySession::setStatus(QString status) {
    if (status_ != status) {
        status_ = std::move(status);
        emit statusChanged();
    }
}

void CommunitySession::reset() {
    ++channelLoad_;
    communitiesLoading_ = false;
    channelsLoading_ = false;
    actionBusy_ = false;
    actionError_.clear();
    communities_.replace({});
    channels_.replace({});
    community_ = {};
    channel_ = {};
    emit communityChanged();
    emit channelChanged();
    emit loadingChanged();
    emit actionChanged();
    setStatus({});
}

bool CommunitySession::voiceActive() const {
    return voiceState_ != RoomSession::State::Idle && voiceState_ != RoomSession::State::Failed;
}

bool CommunitySession::canToggleMicrophone() const {
    using State = RoomSession::State;
    return !microphonePending_ && (voiceState_ == State::Connected ||
        (voiceState_ == State::Reconnecting && microphoneEnabled_));
}

void CommunitySession::joinVoice() {
    if (!authenticated_ || channel_.kind != QStringLiteral("voice") || channel_.id.isEmpty()) {
        return;
    }
    const auto attempt = room_.beginChannelJoin();
    if (attempt != 0) {
        account_.requestAuthenticated("POST", QStringLiteral("/v1/channels/") + channel_.id + QStringLiteral("/voice/join"),
            {}, [this, attempt](int status, const QJsonDocument &data) { room_.finishChannelJoin(attempt, status, data.object()); });
    }
}

void CommunitySession::leaveVoice() {
    room_.leave();
}

void CommunitySession::toggleMicrophone() {
    if (canToggleMicrophone()) {
        microphonePending_ = true;
        emit voiceChanged();
        room_.setMicrophoneEnabled(!microphoneEnabled_);
    }
}

void CommunitySession::setVoiceState(RoomSession::State state, const QString &detail) {
    using State = RoomSession::State;
    voiceState_ = state;
    switch (state) {
    case State::Idle: voiceStatus_.clear(); break;
    case State::Authorizing: voiceStatus_ = tr("Проверяем доступ…"); break;
    case State::Connecting: voiceStatus_ = tr("Подключаемся к комнате «%1»…").arg(detail); break;
    case State::Connected: voiceStatus_ = tr("Вы в комнате «%1».").arg(detail); break;
    case State::Reconnecting: voiceStatus_ = tr("Восстанавливаем связь с комнатой «%1»…").arg(detail); break;
    case State::Failed: voiceStatus_ = detail; break;
    }
    if (!voiceActive()) {
        audioError_.clear();
    }
    emit voiceChanged();
}
