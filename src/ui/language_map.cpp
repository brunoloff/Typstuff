#include "ui/language_map.hpp"

namespace typstuff::ui {

QVariantMap languageMap(const language::Language &language) {
    const language::Features f = language.features();
    return {{QStringLiteral("id"), language.id()},
            {QStringLiteral("extension"), language.extension()},
            {QStringLiteral("commentMarker"), language.commentMarker()},
            {QStringLiteral("bracketPairs"), language.bracketPairs()},
            {QStringLiteral("completionTriggers"), language.completionTriggers()},
            {QStringLiteral("formatBar"), f.formatBar},
            {QStringLiteral("cards"), f.cards},
            {QStringLiteral("slides"), f.slides},
            {QStringLiteral("pageTyping"), f.pageTyping},
            {QStringLiteral("labels"), f.labels},
            {QStringLiteral("sectionMoves"), f.sectionMoves}};
}

QVariantMap languageMap(const language::Language &language, const project::Capabilities &engine) {
    QVariantMap map = languageMap(language);
    map.insert(QStringLiteral("completion"), engine.completion);
    map.insert(QStringLiteral("definitions"), engine.definitions);
    map.insert(QStringLiteral("labelReadings"), engine.labelReadings);
    map.insert(QStringLiteral("jumpFromClick"), engine.jumpFromClick);
    return map;
}

} // namespace typstuff::ui
