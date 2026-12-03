// Workspace: labels as the compiled document has them, and what an article's inserts need
// (the project's theorems, equation numbering, its bibliography and new entries for it).
#include "text/article.hpp"
#include "text/bibtex.hpp"
#include "ui/workspace.hpp"

#include <peertype_typst.h>

#include <algorithm>
#include <map>

namespace peertype::ui {

void Workspace::requestLabels() {
    project_->compiler().withWorld(
        [](typst::World &world, const typst::Result *latest) { return world.labels(latest); },
        [this](const std::vector<typst::LabelReading> &labels) {
            QVariantList list;
            for (const typst::LabelReading &label : labels)
                list.append(QVariantMap{{QStringLiteral("name"), label.name},
                                        {QStringLiteral("reading"), label.reading},
                                        {QStringLiteral("text"), label.text}});
            emit labelsReady(list);
        });
}

bool Workspace::offersLabels(const typst::Completions &completions) {
    return std::any_of(completions.items.begin(), completions.items.end(),
                       [](const typst::Completion &c) { return c.kind == PT_COMPLETION_LABEL; });
}

QVariantList Workspace::completionItems(const typst::Completions &completions,
                                        const std::vector<typst::LabelReading> &readings) const {
    std::map<QString, QString> reads;
    for (const typst::LabelReading &label : readings)
        reads[label.name] = label.reading;
    if (offersLabels(completions))
        for (const QVariant &entry : bibEntries())
            reads[entry.toMap().value(QStringLiteral("key")).toString()] = QStringLiteral("Citation");
    QVariantList items;
    for (const typst::Completion &item : completions.items) {
        const auto read = reads.find(item.label);
        const bool label = item.kind == PT_COMPLETION_LABEL && read != reads.end();
        items.append(QVariantMap{{QStringLiteral("label"), item.label},
                                 {QStringLiteral("apply"), item.apply},
                                 {QStringLiteral("detail"), item.detail},
                                 {QStringLiteral("kind"), item.kind},
                                 {QStringLiteral("reading"), label ? read->second : QString()}});
    }
    return items;
}

QVariantMap Workspace::articleSetup() const {
    const text::ArticleSetup setup = text::articleSetup(project_->doc().texts());
    QVariantMap helpers;
    for (const auto &[name, helper] : setup.helpers)
        helpers.insert(name, QVariantMap{{QStringLiteral("before"), helper.before},
                                         {QStringLiteral("kind"), helper.kind},
                                         {QStringLiteral("capitalKind"), helper.capitalKind},
                                         {QStringLiteral("referable"), helper.referable}});
    return {{QStringLiteral("theorems"), setup.theorems},
            {QStringLiteral("helpers"), helpers},
            {QStringLiteral("equationNumbering"), setup.equationNumbering},
            {QStringLiteral("bibliography"), setup.bibliography},
            {QStringLiteral("bibFiles"), setup.bibFiles}};
}

void Workspace::editOrReturn(const QString &path, qsizetype at, const QString &text,
                             const QString &editorPath, QVariantList &returned) {
    if (path == editorPath)
        returned.append(QVariantMap{{QStringLiteral("start"), static_cast<int>(at)},
                                    {QStringLiteral("end"), static_cast<int>(at)},
                                    {QStringLiteral("text"), text}});
    else
        project_->edit(path, at, 0, text);
}

namespace {

text::BibEntry entryOf(const QVariantMap &entry) {
    const auto field = [&entry](const char *name) {
        return entry.value(QLatin1StringView(name)).toString().trimmed();
    };
    return {field("key"),     field("type"),      field("title"),     field("author"),
            field("year"),    field("journal"),   field("booktitle"), field("publisher"),
            field("pages")};
}

// Why an entry cannot be added to these texts, or "" when it can.
QString refusal(const text::BibEntry &entry, const doc::Texts &texts, const QString &target) {
    if (!text::isBibKey(entry.key))
        return QStringLiteral("“%1” cannot be a key: use letters, digits, -, _ and :, no spaces.")
            .arg(entry.key);
    for (const auto &[path, text] : texts)
        if (path.endsWith(QStringLiteral(".bib")))
            for (const text::BibEntry &known : text::bibEntries(text))
                if (known.key == entry.key)
                    return QStringLiteral("The key “%1” is in %2 already.").arg(entry.key, path);
    if (!target.endsWith(QStringLiteral(".bib")))
        return QStringLiteral("Choose a .bib file for the entry.");
    return {};
}

} // namespace

QVariantMap Workspace::addBibEntry(const QVariantMap &entry, const QString &file,
                                   const QString &editorPath) {
    const text::BibEntry bib = entryOf(entry);
    const doc::Texts texts = project_->doc().texts();
    const text::ArticleSetup setup = text::articleSetup(texts);
    const QString target = setup.bibliography.isEmpty() ? file.trimmed() : setup.bibliography;
    if (const QString why = refusal(bib, texts, target); !why.isEmpty()) {
        showMessage(why);
        return {};
    }
    QVariantList edits;
    const auto old = texts.find(target);
    if (old == texts.end() && !project_->addFile(target, text::bibtexOf(bib))) {
        showMessage(QStringLiteral("“%1” cannot be made.").arg(target));
        return {};
    }
    if (old != texts.end()) {
        const QString &text = old->second;
        const QString gap = text.isEmpty() || text.endsWith(QStringLiteral("\n\n")) ? QString()
                            : text.endsWith(QLatin1Char('\n'))                     ? QStringLiteral("\n")
                                                                                    : QStringLiteral("\n\n");
        editOrReturn(target, text.size(), gap + text::bibtexOf(bib), editorPath, edits);
    }
    // No list of references yet: one at the end of the main file, as LaTeX's \bibliography.
    const auto main = texts.find(project_->mainFile());
    if (setup.bibliography.isEmpty() && main != texts.end()) {
        const QString named = project_->mainFile().contains(QLatin1Char('/')) ? QLatin1Char('/') + target : target;
        const QString gap = main->second.endsWith(QLatin1Char('\n')) ? QStringLiteral("\n") : QStringLiteral("\n\n");
        editOrReturn(main->first, main->second.size(),
                     gap + QStringLiteral("#bibliography(\"%1\")\n").arg(named), editorPath, edits);
    }
    return {{QStringLiteral("path"), target}, {QStringLiteral("edits"), edits}};
}

} // namespace peertype::ui
