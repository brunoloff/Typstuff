#include "ui/spell_check.hpp"

#include "language/language.hpp"
#include "text/speller.hpp"
#include "text/spelling.hpp"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QPointer>
#include <QStandardPaths>
#include <QVariantMap>

#include <mutex>

namespace typstuff::ui {
namespace {

const QString fallbackLanguage = QStringLiteral("en_US");

} // namespace

// The dictionaries opened so far, by path, with the user's words added to each. Used by the
// checks' thread and, for suggestions and added words, the interface's: one at a time.
struct SpellCheck::Dictionaries {
    std::mutex mutex;
    QStringList folders;
    QStringList userWords;
    std::map<QString, std::unique_ptr<text::Speller>> open;
    QString latest; // the dictionary of the latest check

    // The dictionary for a language (or the fallback's), opened when first wanted; nullptr
    // when there is none. Call with the mutex held.
    text::Speller *forLanguage(const QString &language) {
        QString base = text::findDictionary(language, folders);
        if (base.isEmpty())
            base = text::findDictionary(fallbackLanguage, folders);
        if (base.isEmpty())
            return nullptr;
        auto found = open.find(base);
        if (found == open.end()) {
            std::unique_ptr<text::Speller> speller = text::Speller::open(base);
            for (const QString &word : userWords)
                if (speller)
                    speller->add(word);
            found = open.emplace(base, std::move(speller)).first;
        }
        latest = base;
        return found->second.get();
    }
};

SpellCheck::SpellCheck(QString wordList, std::function<QString()> mainText, QObject *parent)
    : QObject(parent), wordList_(std::move(wordList)), mainText_(std::move(mainText)),
      dictionaries_(std::make_shared<Dictionaries>()) {
    pool_.setMaxThreadCount(1);
    dictionaries_->folders = dictionaryFolders(QFileInfo(wordList_).absolutePath());
    dictionaries_->userWords = text::readWordList(wordList_);
    available_ = text::Speller::available() &&
                 !text::findDictionary(fallbackLanguage, dictionaries_->folders).isEmpty();
}

SpellCheck::~SpellCheck() { pool_.waitForDone(); }

QStringList SpellCheck::dictionaryFolders(const QString &dataFolder) {
    const QString app = QCoreApplication::applicationDirPath();
    const QString shared = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    return {QDir(app).filePath(QStringLiteral("../share/hunspell")),
            QDir(dataFolder).filePath(QStringLiteral("hunspell")),
            QDir(shared).filePath(QStringLiteral("hunspell")),
            QStringLiteral("/usr/share/hunspell"), QStringLiteral("/usr/share/myspell"),
            QStringLiteral("/usr/share/myspell/dicts"),
            QStringLiteral("/usr/local/share/hunspell")};
}

void SpellCheck::check(const QString &path, const QString &text) {
    const int request = ++requests_[path];
    if (!available_) {
        emit checked(path, {});
        return;
    }
    const language::Language &kind = language::languageFor(path);
    QString language = kind.writtenIn(text);
    if (language.isEmpty() && mainText_)
        language = kind.writtenIn(mainText_());
    QPointer<SpellCheck> self(this);
    pool_.start([self, dictionaries = dictionaries_, path, text, language, request, &kind] {
        std::vector<text::Span> prose;
        for (const auto &[start, end] : kind.prose(text))
            prose.push_back({start, end});
        QVariantList misspelt;
        QString used;
        {
            const std::lock_guard lock(dictionaries->mutex);
            if (text::Speller *speller = dictionaries->forLanguage(language))
                for (const text::Span &span : text::misspelt(
                         text, prose, [speller](QStringView w) { return speller->correct(w); }))
                    misspelt.append(QVariantMap{{QStringLiteral("start"), span.start},
                                                {QStringLiteral("end"), span.end}});
            used = QFileInfo(dictionaries->latest).fileName();
        }
        QMetaObject::invokeMethod(
            QCoreApplication::instance(),
            [self, path, request, used, language, misspelt] {
                if (self)
                    self->take(path, request, used, language, misspelt);
            },
            Qt::QueuedConnection);
    });
}

void SpellCheck::take(const QString &path, int request, const QString &used,
                      const QString &wanted, const QVariantList &misspelt) {
    if (requests_[path] != request)
        return; // a newer check of the file is on its way
    const QString missing = used.isEmpty() || text::dictionaryCovers(wanted, used) ? QString() : wanted;
    if (language_ != used || missing_ != missing) {
        language_ = used;
        missing_ = missing;
        emit languageChanged();
    }
    emit checked(path, misspelt);
}

QStringList SpellCheck::suggestions(const QString &word) {
    const std::lock_guard lock(dictionaries_->mutex);
    const auto found = dictionaries_->open.find(dictionaries_->latest);
    if (found == dictionaries_->open.end() || !found->second)
        return {};
    return found->second->suggestions(word);
}

bool SpellCheck::addWord(const QString &word) {
    const QString clean = word.trimmed();
    if (clean.isEmpty() || !text::addToWordList(wordList_, clean)) {
        qWarning("typstuff could not add \"%s\" to the word list %s", qPrintable(clean),
                 qPrintable(wordList_));
        return false;
    }
    {
        const std::lock_guard lock(dictionaries_->mutex);
        dictionaries_->userWords << clean;
        for (const auto &[base, speller] : dictionaries_->open)
            if (speller)
                speller->add(clean);
    }
    emit wordsChanged();
    return true;
}

} // namespace typstuff::ui
