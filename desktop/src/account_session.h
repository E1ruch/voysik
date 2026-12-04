#pragma once

#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QUrl>

#include <functional>

class AccountSession final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool registrationOpen READ registrationOpen NOTIFY registrationOpenChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)

public:
    explicit AccountSession(QUrl apiUrl);

    bool busy() const { return busy_; }
    bool registrationOpen() const { return registrationOpen_; }
    QString status() const { return status_; }

    Q_INVOKABLE void signIn(const QString &email, const QString &password);
    Q_INVOKABLE void createAccount(const QString &email, const QString &password);
    void restore();
    void signOut();
    void loadProfile();
    void saveProfile(const QString &name, const QString &handle, const QString &bio, qint64 version);

signals:
    void busyChanged(bool busy);
    void authenticatedChanged(bool authenticated);
    void registrationOpenChanged();
    void profileChanged(const QJsonObject &profile);
    void signedOut();
    void statusChanged(const QString &message);

private:
    using Response = std::function<void(int, QJsonObject)>;

    void passwordAccess(const QString &email, const QString &password, bool registration);
    void refresh(std::function<void()> resume);
    bool acceptTokens(const QJsonObject &data);
    void profileRequest(QJsonObject changes, bool canRefresh = true);
    void request(const QByteArray &method, const QString &path, const QJsonObject &body,
        const QByteArray &bearer, Response respond);
    void setStatus(QString message);
    void finish(const QString &message = {});
    void clearTokens();
    void begin();

    QUrl apiUrl_;
    QNetworkAccessManager network_;
    QByteArray accessToken_;
    QByteArray refreshToken_;
    QString credentialKey_;
    QString status_;
    qint64 accessExpiry_ = 0;
    bool busy_ = false;
    bool registrationOpen_ = false;
    bool authenticated_ = false;
    bool saveWarning_ = false;
};
