#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QHash>
#include <QSet>

class AccountSession;
class CommunitySession;

struct ChatMessage {
    QString id;
    QString authorId;
    QString authorName;
    QString text;
    QDateTime createdAt;

    bool operator==(const ChatMessage &) const = default;
};

class ChatMessageList final : public QAbstractListModel {
public:
    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    void showLatest(QList<ChatMessage> rows);
    bool refresh(QList<ChatMessage> rows);
    void prepend(QList<ChatMessage> rows);
    void append(ChatMessage row);
    bool contains(const QString &id) const { return ids_.contains(id); }
    void setAccountId(const QString &id);

private:
    enum Role { MessageId = Qt::UserRole + 1, AuthorName, MessageText, CreatedAt, OwnMessage };

    QList<ChatMessage> rows_;
    QSet<QString> ids_;
    QString accountId_;
    qsizetype verifiedRows_ = 0;
};

class ChatSession final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QAbstractItemModel* messages READ messages CONSTANT)
    Q_PROPERTY(QString channelId READ channelId NOTIFY channelIdChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY historyChanged)
    Q_PROPERTY(bool loadingOlder READ loadingOlder NOTIFY historyChanged)
    Q_PROPERTY(bool hasOlder READ hasOlder NOTIFY historyChanged)
    Q_PROPERTY(QString historyError READ historyError NOTIFY historyChanged)
    Q_PROPERTY(QString draft READ draft WRITE setDraft NOTIFY draftChanged)
    Q_PROPERTY(bool sending READ sending NOTIFY composerChanged)
    Q_PROPERTY(bool sendFailed READ sendFailed NOTIFY composerChanged)
    Q_PROPERTY(QString sendError READ sendError NOTIFY composerChanged)

public:
    ChatSession(AccountSession &account, CommunitySession &communities);

    QAbstractItemModel *messages() { return &messages_; }
    QString channelId() const { return channelId_; }
    bool loading() const { return loading_; }
    bool loadingOlder() const { return loadingOlder_; }
    bool hasOlder() const { return !nextBefore_.isEmpty(); }
    QString historyError() const { return historyError_; }
    QString draft() const;
    void setDraft(const QString &value);
    bool sending() const;
    bool sendFailed() const;
    QString sendError() const;

    Q_INVOKABLE void reload();
    Q_INVOKABLE void loadOlder();
    Q_INVOKABLE void send();
    Q_INVOKABLE void retrySend();

signals:
    void channelIdChanged();
    void historyChanged();
    void draftChanged();
    void composerChanged();

private:
    struct Composer {
        QString draft;
        QString pendingId;
        QString pendingText;
        QString error;
        bool sending = false;
    };

    const Composer *composer() const;
    void selectChannel(const QString &channelId);
    void loadHistory(bool older);
    void sendPending(QString channelId, Composer &composer);

    AccountSession &account_;
    ChatMessageList messages_;
    QHash<QString, Composer> composers_;
    QString channelId_;
    QString nextBefore_;
    QString historyError_;
    quint64 historyGeneration_ = 0;
    bool loading_ = false;
    bool loadingOlder_ = false;
};
