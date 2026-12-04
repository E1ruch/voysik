#pragma once

#include "room_session.h"

#include <QAbstractListModel>
#include <QJsonObject>

#include <functional>

class AccountSession;

struct CommunityEntry {
    QString id;
    QString name;
    QString kind;
};

class CommunityList final : public QAbstractListModel {
public:
    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    void replace(QList<CommunityEntry> rows);
    CommunityEntry find(const QString &id) const;
    CommunityEntry first() const;

private:
    enum Role { ItemId = Qt::UserRole + 1, ItemName, ItemKind };
    QList<CommunityEntry> rows_;
};

class CommunitySession final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QAbstractItemModel* communities READ communities CONSTANT)
    Q_PROPERTY(QAbstractItemModel* channels READ channels CONSTANT)
    Q_PROPERTY(QString communityId READ communityId NOTIFY communityChanged)
    Q_PROPERTY(QString communityName READ communityName NOTIFY communityChanged)
    Q_PROPERTY(bool canManage READ canManage NOTIFY communityChanged)
    Q_PROPERTY(QString channelId READ channelId NOTIFY channelChanged)
    Q_PROPERTY(QString channelName READ channelName NOTIFY channelChanged)
    Q_PROPERTY(QString channelType READ channelType NOTIFY channelChanged)
    Q_PROPERTY(bool communitiesLoading READ communitiesLoading NOTIFY loadingChanged)
    Q_PROPERTY(bool channelsLoading READ channelsLoading NOTIFY loadingChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(bool actionBusy READ actionBusy NOTIFY actionChanged)
    Q_PROPERTY(QString actionError READ actionError NOTIFY actionChanged)
    Q_PROPERTY(bool voiceActive READ voiceActive NOTIFY voiceChanged)
    Q_PROPERTY(QString voiceStatus READ voiceStatus NOTIFY voiceChanged)
    Q_PROPERTY(QString audioError READ audioError NOTIFY voiceChanged)
    Q_PROPERTY(bool canToggleMicrophone READ canToggleMicrophone NOTIFY voiceChanged)
    Q_PROPERTY(bool microphoneEnabled READ microphoneEnabled NOTIFY voiceChanged)

public:
    CommunitySession(AccountSession &account, RoomSession &room);

    QAbstractItemModel *communities() { return &communities_; }
    QAbstractItemModel *channels() { return &channels_; }
    QString communityId() const { return community_.id; }
    QString communityName() const { return community_.name; }
    bool canManage() const;
    QString channelId() const { return channel_.id; }
    QString channelName() const { return channel_.name; }
    QString channelType() const { return channel_.kind; }
    bool communitiesLoading() const { return communitiesLoading_; }
    bool channelsLoading() const { return channelsLoading_; }
    QString status() const { return status_; }
    bool actionBusy() const { return actionBusy_; }
    QString actionError() const { return actionError_; }
    bool voiceActive() const;
    QString voiceStatus() const { return voiceStatus_; }
    QString audioError() const { return audioError_; }
    bool canToggleMicrophone() const;
    bool microphoneEnabled() const { return microphoneEnabled_; }

    Q_INVOKABLE void reload();
    Q_INVOKABLE void selectCommunity(const QString &id);
    Q_INVOKABLE void selectChannel(const QString &id);
    Q_INVOKABLE void createCommunity(const QString &name);
    Q_INVOKABLE void acceptInvite(const QString &code);
    Q_INVOKABLE void createChannel(const QString &name, const QString &type);
    Q_INVOKABLE void createInvite();
    Q_INVOKABLE void copyInvite(const QString &code);
    Q_INVOKABLE void clearActionError();
    Q_INVOKABLE void joinVoice();
    Q_INVOKABLE void leaveVoice();
    Q_INVOKABLE void toggleMicrophone();

signals:
    void communityChanged();
    void channelChanged();
    void loadingChanged();
    void statusChanged();
    void actionChanged();
    void actionSucceeded();
    void inviteCreated(const QString &code);
    void voiceChanged();

private:
    void loadCommunities(const QString &preferred = {});
    void loadChannels(const QString &preferred = {});
    void setCommunity(CommunityEntry selected);
    void setStatus(QString status);
    void reset();
    void submitCommunity(const QString &path, const QJsonObject &body, int expected, const QString &error);
    void submit(const QString &path, const QJsonObject &body, int expected, const QString &error,
        std::function<bool(const QJsonObject &)> onSuccess);
    void setVoiceState(RoomSession::State state, const QString &detail);

    AccountSession &account_;
    RoomSession &room_;
    CommunityList communities_;
    CommunityList channels_;
    CommunityEntry community_;
    CommunityEntry channel_;
    QString status_;
    QString actionError_;
    QString voiceStatus_;
    QString audioError_;
    quint64 channelLoad_ = 0;
    RoomSession::State voiceState_ = RoomSession::State::Idle;
    bool authenticated_ = false;
    bool communitiesLoading_ = false;
    bool channelsLoading_ = false;
    bool actionBusy_ = false;
    bool microphoneEnabled_ = false;
    bool microphonePending_ = false;
};
