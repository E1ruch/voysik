#include "main_window.h"

#include <QFormLayout>
#include <QLabel>
#include <QLineEdit>
#include <QPushButton>
#include <QVBoxLayout>

MainWindow::MainWindow(RoomSession &session) {
    setWindowTitle(QStringLiteral("Voysik"));
    resize(420, 260);

    displayName_ = new QLineEdit(this);
    displayName_->setMaxLength(80);
    inviteCode_ = new QLineEdit(this);
    inviteCode_->setMaxLength(160);
    inviteCode_->setEchoMode(QLineEdit::Password);

    auto *form = new QFormLayout;
    form->addRow(tr("&Имя в комнате"), displayName_);
    form->addRow(tr("&Код приглашения"), inviteCode_);

    join_ = new QPushButton(tr("Войти в комнату"), this);
    leave_ = new QPushButton(tr("Выйти из комнаты"), this);
    microphone_ = new QPushButton(tr("Включить микрофон"), this);
    status_ = new QLabel(this);
    status_->setWordWrap(true);
    status_->setTextFormat(Qt::PlainText);
    audioStatus_ = new QLabel(this);
    audioStatus_->setWordWrap(true);
    audioStatus_->setTextFormat(Qt::PlainText);
    audioStatus_->hide();

    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(24, 24, 24, 24);
    layout->setSpacing(12);
    layout->addLayout(form);
    layout->addWidget(join_);
    layout->addWidget(microphone_);
    layout->addWidget(leave_);
    layout->addWidget(status_);
    layout->addWidget(audioStatus_);
    layout->addStretch();

    connect(displayName_, &QLineEdit::textChanged, this, &MainWindow::updateJoinButton);
    connect(inviteCode_, &QLineEdit::textChanged, this, &MainWindow::updateJoinButton);
    connect(inviteCode_, &QLineEdit::returnPressed, join_, &QPushButton::click);
    connect(join_, &QPushButton::clicked, this, [this, &session] {
        session.join(displayName_->text(), inviteCode_->text());
    });
    connect(leave_, &QPushButton::clicked, &session, &RoomSession::leave);
    connect(microphone_, &QPushButton::clicked, this, [this, &session] {
        microphonePending_ = true;
        microphone_->setEnabled(false);
        session.setMicrophoneEnabled(!microphoneEnabled_);
    });
    connect(&session, &RoomSession::microphoneChanged, this, [this](bool enabled, const QString &error) {
        microphonePending_ = false;
        microphoneEnabled_ = enabled;
        microphone_->setText(enabled ? tr("Выключить микрофон") : tr("Включить микрофон"));
        microphone_->setEnabled(state_ == RoomSession::State::Connected
            || (state_ == RoomSession::State::Reconnecting && enabled));
        audioStatus_->setText(error);
        audioStatus_->setVisible(!error.isEmpty());
    });
    connect(&session, &RoomSession::audioError, this, [this](const QString &error) {
        audioStatus_->setText(error);
        audioStatus_->show();
    });
    connect(&session, &RoomSession::stateChanged, this, &MainWindow::updateState);
    updateState(RoomSession::State::Idle, {});
}

void MainWindow::updateState(RoomSession::State state, const QString &detail) {
    using State = RoomSession::State;
    state_ = state;
    const auto canJoin = state == State::Idle || state == State::Failed;
    displayName_->setEnabled(canJoin);
    inviteCode_->setEnabled(canJoin);
    join_->setVisible(canJoin);
    leave_->setVisible(!canJoin);
    microphone_->setVisible(state == State::Connected || state == State::Reconnecting);
    microphone_->setEnabled(!microphonePending_ && (state == State::Connected
        || (state == State::Reconnecting && microphoneEnabled_)));
    if (canJoin) {
        audioStatus_->hide();
    }
    leave_->setText(state == State::Connected || state == State::Reconnecting
        ? tr("Выйти из комнаты") : tr("Отменить подключение"));
    updateJoinButton();

    switch (state) {
    case State::Idle:
        status_->clear();
        break;
    case State::Authorizing:
        status_->setText(tr("Проверяем приглашение…"));
        break;
    case State::Connecting:
        status_->setText(tr("Подключаемся к комнате «%1»…").arg(detail));
        break;
    case State::Connected:
        status_->setText(tr("Вы в комнате «%1».").arg(detail));
        break;
    case State::Reconnecting:
        status_->setText(tr("Восстанавливаем связь с комнатой «%1»…").arg(detail));
        break;
    case State::Failed:
        status_->setText(detail);
        break;
    }
}

void MainWindow::updateJoinButton() {
    join_->setEnabled(displayName_->isEnabled() && !displayName_->text().trimmed().isEmpty()
        && !inviteCode_->text().trimmed().isEmpty());
}
