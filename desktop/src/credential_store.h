#pragma once

#include <QByteArray>
#include <QString>

#include <optional>

namespace credentials {

// An empty value is a missing credential. nullopt indicates an OS error.
std::optional<QByteArray> read(const QString &key);
bool write(const QString &key, const QByteArray &token);
bool remove(const QString &key);

}
