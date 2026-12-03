#include "text/unknown_names.hpp"

#include <QRegularExpression>

namespace typstuff::text {

QString unknownNameHint(const std::map<QString, QString> &texts, const QString &path,
                        const QString &message) {
    static const QRegularExpression unknown(QStringLiteral("^unknown variable: ([\\w-]+)$"));
    const QRegularExpressionMatch match = unknown.match(message);
    if (!match.hasMatch())
        return {};
    const QString name = match.captured(1);
    const QRegularExpression definition(QStringLiteral("(^|[^\\w-])let\\s+") +
                                        QRegularExpression::escape(name) +
                                        QStringLiteral("(?![\\w-])"));
    for (const auto &[file, text] : texts) {
        if (file == path || !definition.match(text).hasMatch())
            continue;
        return QStringLiteral("`%1` is defined in %2, which this file does not see: an included "
                              "file sees only what it defines or imports. Put the definition in a "
                              "file of its own and `#import \"that-file.typ\": %1` where it is used.")
            .arg(name, file);
    }
    return {};
}

} // namespace typstuff::text
