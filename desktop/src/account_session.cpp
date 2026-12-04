#include "account_session.h"
#include "credential_store.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QJsonDocument>
#include <QNetworkReply>

#include <utility>

AccountSession::AccountSession(QUrl apiUrl) : apiUrl_(std::move(apiUrl)) {
    credentialKey_ = QString::fromLatin1(QCryptographicHash::hash(
        "password-v1\n" + apiUrl_.toEncoded(), QCryptographicHash::Sha256).toHex());
}

void AccountSession::restore() {
    if (busy_ || authenticated_) {
        return;
    }
    begin();
    request("GET", QStringLiteral("/v1/account/config"), {}, {}, [this](int status, const QJsonObject &data) {
        if (status != 200) {
            finish(tr("Сервер Voysik недоступен. Попробуйте ещё раз."));
            return;
        }
        registrationOpen_ = data.value(QStringLiteral("registrationOpen")).toBool();
        emit registrationOpenChanged();
        const auto saved = credentials::read(credentialKey_);
        if (!saved) {
            finish(tr("Не удалось открыть хранилище аккаунта. Войдите снова."));
        } else if (saved->isEmpty()) {
            finish();
        } else {
            refreshToken_ = *saved;
            refresh([this] { profileRequest({}, false); });
        }
    });
}

void AccountSession::signIn(const QString &email, const QString &password) {
    passwordAccess(email, password, false);
}

void AccountSession::createAccount(const QString &email, const QString &password) {
    passwordAccess(email, password, true);
}

void AccountSession::passwordAccess(const QString &email, const QString &password, bool registration) {
    if (busy_ || authenticated_) {
        return;
    }
    begin();
    request("POST", registration ? QStringLiteral("/v1/account/register") : QStringLiteral("/v1/account/sign-in"),
        {{QStringLiteral("email"), email.trimmed()}, {QStringLiteral("password"), password}}, {},
        [this, registration](int status, const QJsonObject &data) {
            if (status == 200 && acceptTokens(data)) {
                profileRequest({}, false);
                return;
            }
            const auto code = data.value(QStringLiteral("error")).toString();
            if (status == 401) {
                finish(tr("Не удалось войти. Проверьте почту и пароль."));
            } else if (code == QStringLiteral("email_taken")) {
                finish(tr("Аккаунт с этой почтой уже есть. Войдите в него."));
            } else if (code == QStringLiteral("registration_closed")) {
                finish(tr("Регистрация на этом сервере закрыта."));
            } else if (status == 429) {
                finish(tr("Слишком много попыток. Повторите через минуту."));
            } else if (status == 400 && registration) {
                finish(tr("Укажите почту и пароль длиной от 15 символов."));
            } else {
                finish(tr("Не удалось подключиться к серверу. Попробуйте ещё раз."));
            }
        });
}

void AccountSession::refresh(std::function<void()> resume) {
    if (refreshToken_.isEmpty()) {
        clearTokens();
        finish(tr("Сессия истекла. Войдите снова."));
        return;
    }
    const auto attempted = refreshToken_;
    request("POST", QStringLiteral("/v1/account/refresh"),
        {{QStringLiteral("refreshToken"), QString::fromLatin1(attempted)}}, {},
        [this, attempted, resume = std::move(resume)](int status, const QJsonObject &data) {
            if (status == 200 && acceptTokens(data)) {
                resume();
            } else if (status == 401) {
                if (const auto saved = credentials::read(credentialKey_); saved && *saved == attempted) {
                    credentials::remove(credentialKey_);
                }
                clearTokens();
                finish(tr("Сессия истекла. Войдите снова."));
            } else {
                finish(tr("Не удалось обновить сессию. Проверьте подключение и повторите попытку."));
            }
        });
}

bool AccountSession::acceptTokens(const QJsonObject &data) {
    const auto access = data.value(QStringLiteral("accessToken")).toString().toLatin1();
    const auto refresh = data.value(QStringLiteral("refreshToken")).toString().toLatin1();
    const auto lifetime = data.value(QStringLiteral("expiresIn")).toInteger();
    if (access.size() != 43 || refresh.size() != 43 || lifetime < 1 || lifetime > 86400) {
        return false;
    }
    accessToken_ = access;
    refreshToken_ = refresh;
    accessExpiry_ = QDateTime::currentSecsSinceEpoch() + lifetime;
    saveWarning_ = !credentials::write(credentialKey_, refreshToken_);
    return true;
}

void AccountSession::loadProfile() {
    if (!busy_ && authenticated_) {
        begin();
        profileRequest({});
    }
}

void AccountSession::saveProfile(const QString &name, const QString &handle, const QString &bio, qint64 version) {
    if (!busy_ && authenticated_) {
        begin();
        profileRequest({
            {QStringLiteral("displayName"), name}, {QStringLiteral("handle"), handle},
            {QStringLiteral("bio"), bio}, {QStringLiteral("version"), version},
        });
    }
}

void AccountSession::profileRequest(QJsonObject changes, bool canRefresh) {
    if (canRefresh && accessExpiry_ - QDateTime::currentSecsSinceEpoch() <= 30) {
        refresh([this, changes] { profileRequest(changes, false); });
        return;
    }
    const auto save = !changes.isEmpty();
    request(save ? "PATCH" : "GET", QStringLiteral("/v1/me"), changes, accessToken_,
        [this, changes, save, canRefresh](int status, const QJsonObject &profile) {
            if (status == 401 && canRefresh) {
                refresh([this, changes] { profileRequest(changes, false); });
                return;
            }
            if (status == 401) {
                signOut();
                return;
            }
            if (status == 200 && !profile.value(QStringLiteral("id")).toString().isEmpty() &&
                profile.value(QStringLiteral("version")).toInteger() > 0) {
                if (!authenticated_) {
                    authenticated_ = true;
                    emit authenticatedChanged(true);
                }
                emit profileChanged(profile);
                finish(save ? tr("Профиль сохранён.") : QString{});
                return;
            }
            const auto code = profile.value(QStringLiteral("error")).toString();
            if (code == QStringLiteral("handle_taken")) {
                finish(tr("Этот ник уже занят."));
            } else if (code == QStringLiteral("profile_conflict")) {
                finish(tr("Профиль изменился на другом устройстве. Загрузите актуальную версию."));
            } else if (code == QStringLiteral("invalid_profile")) {
                finish(tr("Проверьте имя, ник и описание."));
            } else if (!authenticated_) {
                finish(tr("Не удалось открыть профиль. Попробуйте войти снова."));
            } else {
                finish(tr("Не удалось сохранить или загрузить профиль. Попробуйте снова."));
            }
        });
}

void AccountSession::signOut() {
    const auto token = refreshToken_;
    const auto removed = credentials::remove(credentialKey_);
    clearTokens();
    finish(removed ? QString{} : tr("Не удалось удалить сохранённую сессию из хранилища системы."));
    if (!token.isEmpty()) {
        request("POST", QStringLiteral("/v1/account/sign-out"),
            {{QStringLiteral("refreshToken"), QString::fromLatin1(token)}}, {},
            [this](int status, const QJsonObject &) {
                if (status != 204 && !busy_ && !authenticated_) {
                    setStatus(tr("Клиент вышел из аккаунта. Сервер не подтвердил отзыв сессии."));
                }
            });
    }
}

void AccountSession::request(const QByteArray &method, const QString &path, const QJsonObject &body,
    const QByteArray &bearer, Response respond) {
    QNetworkRequest request(apiUrl_.resolved(QUrl(path)));
    request.setTransferTimeout(8000);
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    request.setRawHeader("Accept", "application/json");
    if (!body.isEmpty()) {
        request.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    }
    if (!bearer.isEmpty()) {
        request.setRawHeader("Authorization", "Bearer " + bearer);
    }
    auto *reply = method == "GET" ? network_.get(request)
        : network_.sendCustomRequest(request, method, QJsonDocument(body).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [reply, respond = std::move(respond)] {
        reply->deleteLater();
        const auto status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        respond(status, QJsonDocument::fromJson(reply->readAll()).object());
    });
}

void AccountSession::clearTokens() {
    accessToken_.clear();
    refreshToken_.clear();
    accessExpiry_ = 0;
    saveWarning_ = false;
    authenticated_ = false;
    emit authenticatedChanged(false);
    emit signedOut();
}

void AccountSession::setStatus(QString message) {
    status_ = std::move(message);
    emit statusChanged(status_);
}

void AccountSession::begin() {
    busy_ = true;
    setStatus({});
    emit busyChanged(true);
}

void AccountSession::finish(const QString &message) {
    busy_ = false;
    setStatus(saveWarning_
        ? message + (message.isEmpty() ? QString{} : QStringLiteral(" ")) + tr("На этом устройстве вход не сохранён.")
        : message);
    emit busyChanged(false);
}
