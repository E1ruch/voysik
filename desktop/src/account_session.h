#pragma once

#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QQueue>
#include <QUrl>

#include <functional>

class AccountSession final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool registrationOpen READ registrationOpen NOTIFY registrationOpenChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)

public:
    using Response = std::function<void(int, const QJsonDocument &)>;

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
    void requestAuthenticated(const QByteArray &method, const QString &path, const QJsonObject &body, Response respond);

signals:
    void busyChanged(bool busy);
    void authenticatedChanged(bool authenticated);
    void registrationOpenChanged();
    void profileChanged(const QJsonObject &profile);
    void signedOut();
    void statusChanged(const QString &message);

private:
    struct AuthenticatedRequest {
        QByteArray method;
        QString path;
        QJsonObject body;
        Response respond;
    };

    void passwordAccess(const QString &email, const QString &password, bool registration);
    void refresh(std::function<void(bool)> resume);
    void revoke(const QByteArray &token, Response respond);
    bool acceptTokens(const QJsonObject &data);
    void readProfile(int status, const QJsonObject &profile, bool saving);
    void startAuthenticatedRequest();
    void sendAuthenticatedRequest(bool canRefresh);
    void refreshAuthenticatedRequest();
    void finishAuthenticatedRequest(int status, const QJsonDocument &data);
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
    QQueue<AuthenticatedRequest> authenticatedRequests_;
    QString credentialKey_;
    QString status_;
    qint64 accessExpiry_ = 0;
    quint64 generation_ = 0;
    bool authenticatedRequestActive_ = false;
    bool busy_ = false;
    bool registrationOpen_ = false;
    bool authenticated_ = false;
    bool saveWarning_ = false;
};
