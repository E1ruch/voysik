#include "account_panel.h"
#include "account_session.h"

#include <QFormLayout>
#include <QHBoxLayout>
#include <QJsonObject>
#include <QLabel>
#include <QLineEdit>
#include <QPushButton>
#include <QVBoxLayout>

AccountPanel::AccountPanel(AccountSession &account, QWidget *parent) : QWidget(parent) {
    auto *layout = new QVBoxLayout(this);
    layout->setContentsMargins(24, 24, 24, 24);
    layout->setSpacing(12);

    editor_ = new QWidget(this);
    auto *form = new QFormLayout(editor_);
    form->setContentsMargins(0, 0, 0, 0);
    name_ = new QLineEdit(editor_);
    handle_ = new QLineEdit(editor_);
    bio_ = new QLineEdit(editor_);
    email_ = new QLabel(editor_);
    email_->setTextFormat(Qt::PlainText);
    name_->setMaxLength(80);
    handle_->setMaxLength(25);
    handle_->setPlaceholderText(tr("3–24 латинские буквы, цифры или _"));
    bio_->setMaxLength(320);
    form->addRow(tr("&Имя"), name_);
    form->addRow(tr("&Ник"), handle_);
    form->addRow(tr("&О себе"), bio_);
    form->addRow(tr("Почта аккаунта"), email_);
    layout->addWidget(editor_);

    auto *actions = new QHBoxLayout;
    save_ = new QPushButton(tr("Сохранить"), this);
    reload_ = new QPushButton(tr("Загрузить с сервера"), this);
    signOut_ = new QPushButton(tr("Выйти из аккаунта"), this);
    actions->addWidget(save_);
    actions->addWidget(reload_);
    actions->addStretch();
    actions->addWidget(signOut_);
    layout->addLayout(actions);

    status_ = new QLabel(this);
    status_->setTextFormat(Qt::PlainText);
    status_->setWordWrap(true);
    layout->addWidget(status_);
    layout->addStretch();

    connect(signOut_, &QPushButton::clicked, &account, &AccountSession::signOut);
    connect(reload_, &QPushButton::clicked, &account, &AccountSession::loadProfile);
    connect(save_, &QPushButton::clicked, this, [this, &account] {
        account.saveProfile(name_->text(), handle_->text(), bio_->text(), version_);
    });
    for (auto *field : {name_, handle_, bio_}) {
        connect(field, &QLineEdit::textChanged, this, &AccountPanel::updateControls);
    }
    connect(&account, &AccountSession::profileChanged, this, &AccountPanel::showProfile);
    connect(&account, &AccountSession::statusChanged, status_, &QLabel::setText);
    connect(&account, &AccountSession::busyChanged, this, [this](bool busy) {
        busy_ = busy;
        updateControls();
    });
    connect(&account, &AccountSession::authenticatedChanged, this, [this](bool authenticated) {
        authenticated_ = authenticated;
        if (!authenticated) {
            showProfile({});
        }
        updateControls();
    });
    updateControls();
}

void AccountPanel::showProfile(const QJsonObject &profile) {
    version_ = profile.value(QStringLiteral("version")).toInteger();
    savedName_ = profile.value(QStringLiteral("displayName")).toString();
    savedHandle_ = profile.value(QStringLiteral("handle")).toString();
    savedBio_ = profile.value(QStringLiteral("bio")).toString();
    name_->setText(savedName_);
    handle_->setText(savedHandle_);
    bio_->setText(savedBio_);
    const auto email = profile.value(QStringLiteral("email")).toString();
    email_->setText(email.isEmpty() ? tr("—") : email);
    updateControls();
}

void AccountPanel::updateControls() {
    const auto ready = authenticated_ && version_ > 0;
    const auto changed = name_->text() != savedName_ || handle_->text() != savedHandle_ || bio_->text() != savedBio_;
    editor_->setVisible(ready);
    editor_->setEnabled(!busy_);
    save_->setVisible(ready);
    save_->setEnabled(!busy_ && changed && !name_->text().trimmed().isEmpty());
    reload_->setVisible(authenticated_);
    reload_->setEnabled(!busy_);
    signOut_->setVisible(authenticated_);
    signOut_->setEnabled(!busy_);
}
