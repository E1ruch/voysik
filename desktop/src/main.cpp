#include "account_panel.h"
#include "account_session.h"
#include "main_window.h"

#include <QApplication>
#include <QCommandLineParser>
#include <QHostAddress>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QTabWidget>
#include <QTimer>
#include <QUrl>

#include <cstdio>

int main(int argc, char **argv) {
    QApplication app(argc, argv);
    QApplication::setApplicationName(QStringLiteral("Voysik"));

    QCommandLineParser parser;
    parser.addHelpOption();
    const QCommandLineOption apiUrlOption(QStringLiteral("api-url"), QStringLiteral("Voysik API endpoint."),
        QStringLiteral("url"), QStringLiteral("http://127.0.0.1:8080"));
    const QCommandLineOption smokeTest(QStringLiteral("smoke-test"), QStringLiteral("Start the desktop window and exit."));
    const QCommandLineOption smokeRoom(QStringLiteral("smoke-room"), QStringLiteral("Join a test room using VOYSIK_SMOKE_INVITE."));
    parser.addOptions({apiUrlOption, smokeTest, smokeRoom});
    parser.process(app);

    const QUrl apiUrl(parser.value(apiUrlOption));
    const auto loopback = apiUrl.host() == QStringLiteral("localhost") || QHostAddress(apiUrl.host()).isLoopback();
    const auto allowedScheme = apiUrl.scheme() == QStringLiteral("https")
        || (loopback && apiUrl.scheme() == QStringLiteral("http"));
    if (!apiUrl.isValid() || apiUrl.host().isEmpty() || !allowedScheme || !apiUrl.userInfo().isEmpty()) {
        std::fputs("Use an HTTPS API endpoint or an HTTP loopback address.\n", stderr);
        return 2;
    }

    RoomSession session(apiUrl);
    if (parser.isSet(smokeRoom)) {
        const auto invite = qEnvironmentVariable("VOYSIK_SMOKE_INVITE");
        if (invite.isEmpty()) {
            std::fputs("VOYSIK_SMOKE_INVITE is required.\n", stderr);
            return 2;
        }
        QObject::connect(&session, &RoomSession::stateChanged, &app,
            [&app](RoomSession::State state, const QString &detail) {
                if (state == RoomSession::State::Connected) {
                    std::puts("Joined a LiveKit room.");
                    app.exit(0);
                } else if (state == RoomSession::State::Failed) {
                    std::fprintf(stderr, "%s\n", qPrintable(detail));
                    app.exit(1);
                }
            });
        QTimer::singleShot(0, &session, [&session, invite] {
            session.join(QStringLiteral("Smoke test"), invite);
        });
        QTimer::singleShot(30000, &app, [&app] {
            std::fputs("Timed out joining the LiveKit room.\n", stderr);
            app.exit(1);
        });
        return app.exec();
    }

    AccountSession account(apiUrl);
    QObject::connect(&account, &AccountSession::signedOut, &session, &RoomSession::leave);
    QTabWidget window;
    window.setWindowTitle(QStringLiteral("Voysik"));
    window.resize(520, 360);
    window.addTab(new AccountPanel(account), QApplication::translate("Main", "Мой профиль"));
    window.addTab(new MainWindow(session), QApplication::translate("Main", "Тест голоса"));

    QQmlApplicationEngine loginEngine;
    loginEngine.setInitialProperties({{QStringLiteral("account"), QVariant::fromValue(&account)}});
    loginEngine.loadFromModule(QStringLiteral("Voysik.UI"), QStringLiteral("SignInWindow"));
    if (loginEngine.rootObjects().isEmpty()) {
        std::fputs("Could not load the Voysik sign-in window.\n", stderr);
        return 1;
    }
    auto *login = qobject_cast<QQuickWindow *>(loginEngine.rootObjects().constFirst());
    if (!login) {
        return 1;
    }
    QObject::connect(&account, &AccountSession::authenticatedChanged, &app, [&window, login](bool authenticated) {
        if (authenticated) {
            window.show();
            window.raise();
            window.activateWindow();
            login->hide();
        } else {
            login->show();
            login->raise();
            login->requestActivate();
            window.hide();
        }
    });
    login->show();
    if (parser.isSet(smokeTest)) {
        QTimer::singleShot(0, &app, &QApplication::quit);
    } else {
        QTimer::singleShot(0, &account, &AccountSession::restore);
    }
    return app.exec();
}
