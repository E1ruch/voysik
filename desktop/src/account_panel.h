#pragma once

#include <QWidget>

class AccountSession;
class QJsonObject;
class QLabel;
class QLineEdit;
class QPushButton;

class AccountPanel final : public QWidget {
    Q_OBJECT

public:
    explicit AccountPanel(AccountSession &account, QWidget *parent = nullptr);

private:
    void showProfile(const QJsonObject &profile);
    void updateControls();

    QWidget *editor_ = nullptr;
    QLineEdit *name_ = nullptr;
    QLineEdit *handle_ = nullptr;
    QLineEdit *bio_ = nullptr;
    QLabel *email_ = nullptr;
    QLabel *status_ = nullptr;
    QPushButton *signOut_ = nullptr;
    QPushButton *save_ = nullptr;
    QPushButton *reload_ = nullptr;
    qint64 version_ = 0;
    bool authenticated_ = false;
    bool busy_ = false;
    QString savedName_;
    QString savedHandle_;
    QString savedBio_;
};
