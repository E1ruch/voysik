#include "credential_store.h"

#ifdef Q_OS_MACOS
#include <Security/Security.h>
#elif defined(Q_OS_WIN)
#include <windows.h>
#include <wincred.h>
#endif

namespace credentials {

#ifdef Q_OS_MACOS
namespace {
CFMutableDictionaryRef keychainQuery(const QString &key) {
    auto query = CFDictionaryCreateMutable(nullptr, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    auto account = key.toCFString();
    CFDictionarySetValue(query, kSecClass, kSecClassGenericPassword);
    CFDictionarySetValue(query, kSecAttrService, CFSTR("app.voysik.desktop.refresh"));
    CFDictionarySetValue(query, kSecAttrAccount, account);
    CFRelease(account);
    return query;
}
}

std::optional<QByteArray> read(const QString &key) {
    auto query = keychainQuery(key);
    CFDictionarySetValue(query, kSecReturnData, kCFBooleanTrue);
    CFTypeRef result = nullptr;
    const auto status = SecItemCopyMatching(query, &result);
    CFRelease(query);
    if (status == errSecItemNotFound) {
        return QByteArray{};
    }
    if (status != errSecSuccess || !result) {
        return std::nullopt;
    }
    const auto data = static_cast<CFDataRef>(result);
    auto token = QByteArray(reinterpret_cast<const char *>(CFDataGetBytePtr(data)), CFDataGetLength(data));
    CFRelease(result);
    return token;
}

bool write(const QString &key, const QByteArray &token) {
    auto query = keychainQuery(key);
    auto data = token.toCFData();
    const void *keys[]{kSecValueData};
    const void *values[]{data};
    auto changes = CFDictionaryCreate(nullptr, keys, values, 1, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    auto status = SecItemUpdate(query, changes);
    CFRelease(changes);
    if (status == errSecItemNotFound) {
        CFDictionarySetValue(query, kSecValueData, data);
        status = SecItemAdd(query, nullptr);
    }
    CFRelease(data);
    CFRelease(query);
    return status == errSecSuccess;
}

bool remove(const QString &key) {
    auto query = keychainQuery(key);
    const auto status = SecItemDelete(query);
    CFRelease(query);
    return status == errSecSuccess || status == errSecItemNotFound;
}
#elif defined(Q_OS_WIN)
namespace {
std::wstring credentialTarget(const QString &key) {
    return (QStringLiteral("Voysik/refresh/") + key).toStdWString();
}
}

std::optional<QByteArray> read(const QString &key) {
    const auto target = credentialTarget(key);
    PCREDENTIALW item = nullptr;
    if (!CredReadW(target.c_str(), CRED_TYPE_GENERIC, 0, &item)) {
        return GetLastError() == ERROR_NOT_FOUND ? std::optional{QByteArray{}} : std::nullopt;
    }
    const auto token = QByteArray(reinterpret_cast<const char *>(item->CredentialBlob), item->CredentialBlobSize);
    CredFree(item);
    return token;
}

bool write(const QString &key, const QByteArray &token) {
    if (token.size() > CRED_MAX_CREDENTIAL_BLOB_SIZE) {
        return false;
    }
    auto target = credentialTarget(key);
    auto blob = token;
    CREDENTIALW item{};
    item.Type = CRED_TYPE_GENERIC;
    item.TargetName = target.data();
    item.CredentialBlob = reinterpret_cast<LPBYTE>(blob.data());
    item.CredentialBlobSize = static_cast<DWORD>(blob.size());
    item.Persist = CRED_PERSIST_LOCAL_MACHINE;
    return CredWriteW(&item, 0);
}

bool remove(const QString &key) {
    const auto target = credentialTarget(key);
    return CredDeleteW(target.c_str(), CRED_TYPE_GENERIC, 0) || GetLastError() == ERROR_NOT_FOUND;
}
#else
std::optional<QByteArray> read(const QString &) { return QByteArray{}; }
bool write(const QString &, const QByteArray &) { return false; }
bool remove(const QString &) { return true; }
#endif

}
