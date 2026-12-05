// Workspace: labels as the compiled document has them, and what an article's inserts need
// (the project's theorems, equation numbering, its bibliography and new entries for it).
#include "latex/latex_article.hpp"
#include "latex/latex_editing.hpp"
#include "latex/latex_ide.hpp"
#include "text/article.hpp"
#include "text/bibtex.hpp"
#include "ui/workspace.hpp"

#include <QFileInfo>

#include <algorithm>
#include <map>

namespace typstuff::ui {

void Workspace::requestLabels() {
    if (!project_->capabilities().labelReadings) {
        emit labelsReady({});
        return;
    }
    const auto send = [this](const std::vector<document::LabelReading> &labels) {
        QVariantList list;
        for (const document::LabelReading &label : labels)
            list.append(QVariantMap{{QStringLiteral("name"), label.name},
                                    {QStringLiteral("reading"), label.reading},
                                    {QStringLiteral("text"), label.text}});
        emit labelsReady(list);
    };
    if (latexDocument()) { // the syntax tree's, over the texts as they are now
        send(latex::labelReadings(project_->doc().texts(), project_->mainFile()));
        return;
    }
    project_->compiler().withWorld(
        [](document::DocumentWorld &world, const document::CompiledDocument *latest) {
            return world.labels(latest);
        },
        send);
}

bool Workspace::offersLabels(const document::Completions &completions) {
    return std::any_of(completions.items.begin(), completions.items.end(),
                       [](const document::Completion &c) { return c.isLabel; });
}

QVariantList Workspace::completionItems(const document::Completions &completions,
                                        const std::vector<document::LabelReading> &readings) const {
    std::map<QString, QString> reads;
    std::map<QString, QString> titles; // a .bib key's title, its completion's detail
    for (const document::LabelReading &label : readings)
        reads[label.name] = label.reading;
    if (offersLabels(completions))
        for (const QVariant &entry : bibEntries()) {
            const QVariantMap e = entry.toMap();
            const QString key = e.value(QStringLiteral("key")).toString();
            const QString read = text::citationReading(e.value(QStringLiteral("author")).toString(),
                                                       e.value(QStringLiteral("year")).toString());
            reads[key] = read.isEmpty() ? QStringLiteral("Citation") : read;
            titles[key] = e.value(QStringLiteral("title")).toString();
        }
    QVariantList items;
    for (const document::Completion &item : completions.items) {
        const auto read = reads.find(item.label);
        const bool label = item.isLabel && read != reads.end();
        const auto title = titles.find(item.label);
        const bool titled = label && title != titles.end() && !title->second.isEmpty();
        items.append(QVariantMap{{QStringLiteral("label"), item.label},
                                 {QStringLiteral("apply"), item.apply},
                                 {QStringLiteral("detail"), titled ? title->second : item.detail},
                                 {QStringLiteral("kind"), item.kind},
                                 {QStringLiteral("reading"), label ? read->second : QString()}});
    }
    return items;
}

bool Workspace::provideLatexAiPackage() {
    const QString folder = QFileInfo(project_->mainFile()).path();
    const QString path = folder == QStringLiteral(".") ? QStringLiteral("typstuff.sty")
                                                       : folder + QStringLiteral("/typstuff.sty");
    return project_->doc().text(path).has_value() || project_->addFile(path, latex::aiPackage());
}

bool Workspace::latexDocument() const {
    return project_->documentLanguage().id() == QStringLiteral("latex");
}

QVariantMap Workspace::articleSetup() const {
    if (latexDocument()) {
        const latex::ArticleSetup setup =
            latex::articleSetup(project_->doc().texts(), project_->mainFile());
        return {{QStringLiteral("theorems"), setup.theorems},
                {QStringLiteral("helpers"), QVariantMap()},
                {QStringLiteral("equationNumbering"), true},
                {QStringLiteral("bibliography"), setup.bibliography},
                {QStringLiteral("bibFiles"), setup.bibFiles},
                {QStringLiteral("amsthm"), setup.amsthm},
                {QStringLiteral("graphicx"), setup.graphicx},
                {QStringLiteral("biblatex"), setup.biblatex}};
    }
    const text::ArticleSetup setup =
        text::articleSetup(project_->doc().texts(), [this](const QString &path) {
            return project_->inDocumentLanguage(path);
        });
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
                             const QString &editorPath, BibEdits &edits) {
    if (path == editorPath) {
        edits.editor.append(QVariantMap{{QStringLiteral("start"), static_cast<int>(at)},
                                        {QStringLiteral("end"), static_cast<int>(at)},
                                        {QStringLiteral("text"), text}});
    } else if (project_->edit(path, at, 0, text)) {
        edits.elsewhere.append(QVariantMap{{QStringLiteral("path"), path},
                                           {QStringLiteral("at"), static_cast<int>(at)},
                                           {QStringLiteral("text"), text}});
    }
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

// Why an entry cannot be added to these texts, with the form's field that is wrong ({error,
// field}), or an empty map when it can.
QVariantMap refusal(const text::BibEntry &entry, const doc::Texts &texts, const QString &target) {
    const auto refused = [](const QString &field, const QString &error) {
        return QVariantMap{{QStringLiteral("field"), field}, {QStringLiteral("error"), error}};
    };
    if (entry.key.isEmpty())
        return refused(entry.author.isEmpty() ? QStringLiteral("author") : QStringLiteral("key"),
                       entry.author.isEmpty() ? QStringLiteral("An author (or a key) is needed.")
                                              : QStringLiteral("A key is needed."));
    if (!text::isBibKey(entry.key))
        return refused(QStringLiteral("key"),
                       QStringLiteral("Letters, digits, -, _ and : only, no spaces."));
    for (const auto &[path, text] : texts)
        if (path.endsWith(QStringLiteral(".bib")))
            for (const text::BibEntry &known : text::bibEntries(text))
                if (known.key == entry.key)
                    return refused(QStringLiteral("key"), QStringLiteral("In %1 already.").arg(path));
    if (!target.endsWith(QStringLiteral(".bib")))
        return refused(QStringLiteral("file"), QStringLiteral("Choose a .bib file."));
    return {};
}

// What goes before a new entry at the end of a .bib text: a blank line after the last.
QString gapBefore(const QString &text) {
    return text.isEmpty() || text.endsWith(QStringLiteral("\n\n")) ? QString()
           : text.endsWith(QLatin1Char('\n'))                     ? QStringLiteral("\n")
                                                                    : QStringLiteral("\n\n");
}

} // namespace

QVariantMap Workspace::addBibEntry(const QVariantMap &entry, const QString &file,
                                   const QString &editorPath) {
    const text::BibEntry bib = entryOf(entry);
    const doc::Texts texts = project_->doc().texts();
    const QString bibliography = latexDocument()
                                     ? latex::articleSetup(texts, project_->mainFile()).bibliography
                                     : text::articleSetup(texts, [this](const QString &path) {
                                           return project_->inDocumentLanguage(path);
                                       }).bibliography;
    const QString target = bibliography.isEmpty() ? file.trimmed() : bibliography;
    if (QVariantMap why = refusal(bib, texts, target); !why.isEmpty())
        return why;
    BibEdits edits;
    const auto old = texts.find(target);
    if (old == texts.end() && !project_->addFile(target, text::bibtexOf(bib)))
        return {{QStringLiteral("field"), QStringLiteral("file")},
                {QStringLiteral("error"), QStringLiteral("“%1” cannot be made.").arg(target)}};
    if (old == texts.end())
        edits.elsewhere.append(QVariantMap{{QStringLiteral("path"), target},
                                           {QStringLiteral("made"), true}});
    else
        editOrReturn(target, old->second.size(), gapBefore(old->second) + text::bibtexOf(bib),
                     editorPath, edits);
    if (bibliography.isEmpty())
        addBibliography(texts, target, editorPath, edits);
    return {{QStringLiteral("path"), target},
            {QStringLiteral("edits"), edits.editor},
            {QStringLiteral("elsewhere"), edits.elsewhere}};
}

void Workspace::addBibliography(const doc::Texts &texts, const QString &target,
                                const QString &editorPath, BibEdits &edits) {
    const auto main = texts.find(project_->mainFile());
    if (main == texts.end())
        return;
    if (latexDocument()) {
        const latex::ArticleSetup setup = latex::articleSetup(texts, main->first);
        for (const latex::Insertion &insertion :
             latex::bibliographyInsertions(setup, main->first, target))
            editOrReturn(main->first, insertion.at, insertion.text, editorPath, edits);
        return;
    }
    // At the end of the main file, as LaTeX's \bibliography.
    const QString named =
        project_->mainFile().contains(QLatin1Char('/')) ? QLatin1Char('/') + target : target;
    const QString gap =
        main->second.endsWith(QLatin1Char('\n')) ? QStringLiteral("\n") : QStringLiteral("\n\n");
    editOrReturn(main->first, main->second.size(),
                 gap + QStringLiteral("#bibliography(\"%1\")\n").arg(named), editorPath, edits);
}

bool Workspace::takeBack(const QVariantList &elsewhere) {
    bool all = true;
    for (auto it = elsewhere.crbegin(); it != elsewhere.crend(); ++it) {
        const QVariantMap edit = it->toMap();
        const QString path = edit.value(QStringLiteral("path")).toString();
        const std::optional<QString> now = project_->doc().text(path);
        const QString text = edit.value(QStringLiteral("text")).toString();
        const qsizetype at = edit.value(QStringLiteral("at")).toInt();
        if (edit.value(QStringLiteral("made")).toBool())
            all = now.has_value() && project_->removeFile(path) && all;
        else if (now && now->mid(at, text.size()) == text)
            all = project_->edit(path, at, text.size(), QString()) && all;
        else
            all = false;
    }
    return all;
}

} // namespace typstuff::ui
