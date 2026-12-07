#include "chat_session.h"
#include "account_session.h"
#include "community_session.h"

#include <QJsonArray>
#include <QLocale>
#include <QUrlQuery>
#include <QUuid>

#include <algorithm>
#include <optional>
#include <utility>

namespace {
constexpr int messageLimit = 2000;

QString messagesPath(const QString &channelId) {
    return QStringLiteral("/v1/channels/") + channelId + QStringLiteral("/messages");
}

std::optional<ChatMessage> readMessage(const QJsonObject &object) {
    ChatMessage message{
        object.value(QStringLiteral("id")).toString(),
        object.value(QStringLiteral("authorId")).toString(),
        object.value(QStringLiteral("authorName")).toString(),
        object.value(QStringLiteral("text")).toString(),
        QDateTime::fromString(object.value(QStringLiteral("createdAt")).toString(), Qt::ISODateWithMs),
    };
    if (message.id.isEmpty() || message.authorId.isEmpty() || message.text.isEmpty() || !message.createdAt.isValid()) {
        return std::nullopt;
    }
    return message;
}

struct MessagePage {
    QList<ChatMessage> messages;
    QString nextBefore;
};

std::optional<MessagePage> readPage(const QJsonObject &object) {
    const auto messages = object.value(QStringLiteral("messages"));
    const auto nextBefore = object.value(QStringLiteral("nextBefore"));
    if (!messages.isArray() || !nextBefore.isString()) {
        return std::nullopt;
    }
    MessagePage page{{}, nextBefore.toString()};
    QSet<QString> ids;
    const auto entries = messages.toArray();
    page.messages.reserve(entries.size());
    for (const auto &entry : entries) {
        auto message = readMessage(entry.toObject());
        if (!message) {
            return std::nullopt;
        }
        if (!ids.contains(message->id)) {
            ids.insert(message->id);
            page.messages.append(std::move(*message));
        }
    }
    return page;
}

bool accessDenied(int status) {
    return status == 403 || status == 404;
}
}

int ChatMessageList::rowCount(const QModelIndex &parent) const {
    return parent.isValid() ? 0 : static_cast<int>(rows_.size());
}

QVariant ChatMessageList::data(const QModelIndex &index, int role) const {
    if (!checkIndex(index, CheckIndexOption::IndexIsValid)) {
        return {};
    }
    const auto &message = rows_.at(index.row());
    switch (role) {
    case MessageId: return message.id;
    case AuthorName: return message.authorName;
    case MessageText: return message.text;
    case CreatedAt: return QLocale().toString(message.createdAt.toLocalTime().time(), QLocale::ShortFormat);
    case OwnMessage: return message.authorId == accountId_;
    default: return {};
    }
}

QHash<int, QByteArray> ChatMessageList::roleNames() const {
    return {{MessageId, "messageId"}, {AuthorName, "authorName"}, {MessageText, "messageText"},
        {CreatedAt, "createdAt"}, {OwnMessage, "ownMessage"}};
}

void ChatMessageList::showLatest(QList<ChatMessage> rows) {
    verifiedRows_ = rows.size();
    const auto start = rowCount();
    if (rows.size() >= start && std::equal(rows_.cbegin(), rows_.cend(), rows.cbegin())) {
        if (rows.size() == start) {
            return;
        }
        beginInsertRows({}, start, static_cast<int>(rows.size()) - 1);
        for (auto i = start; i < rows.size(); ++i) {
            ids_.insert(rows.at(i).id);
        }
        rows_ = std::move(rows);
        endInsertRows();
        return;
    }
    beginResetModel();
    ids_.clear();
    for (const auto &row : rows) {
        ids_.insert(row.id);
    }
    rows_ = std::move(rows);
    endResetModel();
}

bool ChatMessageList::refresh(QList<ChatMessage> rows) {
    if (verifiedRows_ > 0) {
        // A send can skip other new messages. Only history can establish that the pages overlap.
        const auto &lastVerifiedId = rows_.at(verifiedRows_ - 1).id;
        const auto overlap = std::find_if(rows.cbegin(), rows.cend(), [&lastVerifiedId](const ChatMessage &message) {
            return message.id == lastVerifiedId;
        });
        if (overlap != rows.cend()) {
            auto history = rows_.first(verifiedRows_);
            history.append(rows.sliced(overlap - rows.cbegin() + 1));
            showLatest(std::move(history));
            return true;
        }
    }
    showLatest(std::move(rows));
    return false;
}

void ChatMessageList::prepend(QList<ChatMessage> rows) {
    rows.removeIf([this](const ChatMessage &row) { return contains(row.id); });
    if (rows.isEmpty()) {
        return;
    }
    beginInsertRows({}, 0, static_cast<int>(rows.size()) - 1);
    verifiedRows_ += rows.size();
    for (const auto &row : rows) {
        ids_.insert(row.id);
    }
    rows.append(std::move(rows_));
    rows_ = std::move(rows);
    endInsertRows();
}

void ChatMessageList::append(ChatMessage row) {
    if (contains(row.id)) {
        return;
    }
    const auto index = rowCount();
    beginInsertRows({}, index, index);
    ids_.insert(row.id);
    rows_.append(std::move(row));
    endInsertRows();
}

void ChatMessageList::setAccountId(const QString &id) {
    if (accountId_ == id) {
        return;
    }
    accountId_ = id;
    if (!rows_.isEmpty()) {
        emit dataChanged(index(0), index(rowCount() - 1), {OwnMessage});
    }
}

ChatSession::ChatSession(AccountSession &account, CommunitySession &communities) : account_(account) {
    connect(&communities, &CommunitySession::channelChanged, this, [this, &communities] {
        selectChannel(communities.channelType() == QStringLiteral("text") ? communities.channelId() : QString{});
    });
    connect(&account_, &AccountSession::profileChanged, this, [this](const QJsonObject &profile) {
        messages_.setAccountId(profile.value(QStringLiteral("id")).toString());
    });
    connect(&account_, &AccountSession::signedOut, this, [this] {
        composers_.clear();
        messages_.setAccountId({});
        selectChannel({});
    });
}

const ChatSession::Composer *ChatSession::composer() const {
    const auto entry = composers_.constFind(channelId_);
    return entry == composers_.cend() ? nullptr : &entry.value();
}

QString ChatSession::draft() const {
    const auto *state = composer();
    return state ? state->draft : QString{};
}

void ChatSession::setDraft(const QString &value) {
    if (channelId_.isEmpty() || value == draft()) {
        return;
    }
    auto &state = composers_[channelId_];
    state.draft = value;
    const bool clearError = state.pendingId.isEmpty() && !state.error.isEmpty();
    if (clearError) {
        state.error.clear();
    }
    emit draftChanged();
    if (clearError) {
        emit composerChanged();
    }
}

bool ChatSession::sending() const {
    const auto *state = composer();
    return state && state->sending;
}

bool ChatSession::sendFailed() const {
    const auto *state = composer();
    return state && !state->pendingId.isEmpty() && !state->error.isEmpty();
}

QString ChatSession::sendError() const {
    const auto *state = composer();
    return state ? state->error : QString{};
}

void ChatSession::selectChannel(const QString &channelId) {
    if (channelId_ == channelId) {
        return;
    }
    ++historyGeneration_;
    channelId_ = channelId;
    nextBefore_.clear();
    historyError_.clear();
    loading_ = false;
    loadingOlder_ = false;
    messages_.showLatest({});
    emit channelIdChanged();
    emit draftChanged();
    emit composerChanged();
    if (channelId_.isEmpty()) {
        emit historyChanged();
    } else {
        reload();
    }
}

void ChatSession::reload() {
    loadHistory(false);
}

void ChatSession::loadOlder() {
    loadHistory(true);
}

void ChatSession::loadHistory(bool older) {
    if (channelId_.isEmpty() || loading_ || loadingOlder_ || (older && !hasOlder())) {
        return;
    }
    QUrl url(messagesPath(channelId_));
    QUrlQuery query;
    query.addQueryItem(QStringLiteral("limit"), QStringLiteral("50"));
    if (older) {
        query.addQueryItem(QStringLiteral("before"), nextBefore_);
    }
    url.setQuery(query);
    const auto generation = historyGeneration_;
    loading_ = !older;
    loadingOlder_ = older;
    historyError_.clear();
    emit historyChanged();
    account_.requestAuthenticated("GET", url.toString(QUrl::FullyEncoded), {},
        [this, generation, older](int status, const QJsonDocument &data) {
            if (generation != historyGeneration_) {
                return;
            }
            auto page = status == 200 ? readPage(data.object()) : std::nullopt;
            if (page) {
                if (older) {
                    nextBefore_ = std::move(page->nextBefore);
                    messages_.prepend(std::move(page->messages));
                } else if (!messages_.refresh(std::move(page->messages))) {
                    nextBefore_ = std::move(page->nextBefore);
                }
            } else if (accessDenied(status)) {
                nextBefore_.clear();
                historyError_ = tr("Канал недоступен.");
                messages_.showLatest({});
            } else {
                historyError_ = tr("Не удалось загрузить сообщения. Попробуйте ещё раз.");
            }
            loading_ = false;
            loadingOlder_ = false;
            emit historyChanged();
        });
}

void ChatSession::send() {
    auto state = composers_.find(channelId_);
    if (state == composers_.end() || state->sending || state->draft.trimmed().isEmpty()) {
        return;
    }
    if (state->draft.toUcs4().size() > messageLimit) {
        state->error = tr("Сообщение должно содержать не более %1 символов.").arg(messageLimit);
        emit composerChanged();
        return;
    }
    if (state->pendingId.isEmpty() || state->pendingText != state->draft) {
        state->pendingId = QUuid::createUuid().toString(QUuid::WithoutBraces);
        state->pendingText = state->draft;
    }
    sendPending(channelId_, state.value());
}

void ChatSession::retrySend() {
    if (sendFailed()) {
        sendPending(channelId_, composers_[channelId_]);
    }
}

void ChatSession::sendPending(QString channelId, Composer &composer) {
    const auto id = composer.pendingId;
    const auto text = composer.pendingText;
    composer.sending = true;
    composer.error.clear();
    emit composerChanged();
    account_.requestAuthenticated("POST", messagesPath(channelId), {
        {QStringLiteral("clientMessageId"), id}, {QStringLiteral("text"), text},
    }, [this, channelId, id, text](int status, const QJsonDocument &data) {
        auto state = composers_.find(channelId);
        if (state == composers_.end() || state->pendingId != id) {
            return;
        }
        state->sending = false;
        auto message = status == 200 || status == 201 ? readMessage(data.object()) : std::nullopt;
        bool draftCleared = false;
        if (message) {
            draftCleared = state->draft == text;
            if (draftCleared) {
                state->draft.clear();
            }
            state->pendingId.clear();
            state->pendingText.clear();
            if (state->draft.isEmpty()) {
                composers_.erase(state);
            }
        } else if (status == 400) {
            state->pendingId.clear();
            state->pendingText.clear();
            state->error = tr("Проверьте текст сообщения и отправьте его снова.");
        } else if (accessDenied(status)) {
            state->error = tr("У вас нет доступа к отправке сообщений в этот канал.");
        } else {
            state->error = tr("Не удалось подтвердить отправку. Попробуйте ещё раз.");
        }
        if (channelId != channelId_) {
            return;
        }
        const bool reloadAfterRetry = message && status == 200 && !messages_.contains(message->id);
        if (message && status == 201) {
            messages_.append(std::move(*message));
        } else if (accessDenied(status)) {
            nextBefore_.clear();
            historyError_ = tr("Канал недоступен.");
            messages_.showLatest({});
            emit historyChanged();
        }
        if (draftCleared) {
            emit draftChanged();
        }
        emit composerChanged();
        if (reloadAfterRetry && channelId == channelId_ && !loading_) {
            // The queued request may be for older messages. Fetch the latest page.
            ++historyGeneration_;
            loadingOlder_ = false;
            reload();
        }
    });
}
