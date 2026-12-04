#pragma once

#include "room_session.h"

#include <QWidget>

class QLabel;
class QLineEdit;
class QPushButton;

class MainWindow final : public QWidget {
    Q_OBJECT

public:
    explicit MainWindow(RoomSession &session);

private:
    void updateState(RoomSession::State state, const QString &detail);
    void updateJoinButton();

    QLineEdit *displayName_ = nullptr;
    QLineEdit *inviteCode_ = nullptr;
    QPushButton *join_ = nullptr;
    QPushButton *leave_ = nullptr;
    QPushButton *microphone_ = nullptr;
    QLabel *status_ = nullptr;
    QLabel *audioStatus_ = nullptr;
    RoomSession::State state_ = RoomSession::State::Idle;
    bool microphoneEnabled_ = false;
    bool microphonePending_ = false;
};
