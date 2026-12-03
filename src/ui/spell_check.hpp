#pragma once

#include <QObject>
#include <QStringList>
#include <QThreadPool>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <functional>
#include <map>
#include <memory>

namespace peertype::ui {

// Spell checking for the source and the pages (Workspace.spelling in QML): the words of a
// text's prose that the dictionary lacks, found off the interface thread. The dictionary is the
// language's the text sets (`#set text(lang: "de")`, in the file itself or else in the main
// file) when one is installed, else en_US (missing then says which was wanted). Words added go to
// the user's word list (words.txt in the data folder) and count in every project. Whether to check at all is the settings'
// (spellCheck).
class SpellCheck : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("The workspace has one")
    // Whether there is anything to check with: PeerType built with Hunspell, and a dictionary.
    Q_PROPERTY(bool available READ available CONSTANT)
    // The dictionary of the latest check ("en_US"); "" before any.
    Q_PROPERTY(QString language READ language NOTIFY languageChanged)
    // The language the latest checked text sets ("en_GB") when no dictionary of it is installed
    // (language is the one used instead); "" when it has one, or sets none.
    Q_PROPERTY(QString missing READ missing NOTIFY languageChanged)

  public:
    // wordList: the user's own words (a file, made when the first is added); mainText: the
    // main file's text, for its language.
    SpellCheck(QString wordList, std::function<QString()> mainText, QObject *parent = nullptr);
    ~SpellCheck() override;

    [[nodiscard]] bool available() const { return available_; }
    [[nodiscard]] QString language() const { return language_; }
    [[nodiscard]] QString missing() const { return missing_; }

    // Checks a file's text; the misspelt words arrive through checked. A newer check of the
    // same file makes an older one's answer go unsaid.
    Q_INVOKABLE void check(const QString &path, const QString &text);
    // Suggestions for a word, in the latest check's dictionary.
    Q_INVOKABLE QStringList suggestions(const QString &word);
    // A word taken as correct from now on, kept in the user's word list; false when it cannot be
    // kept (an empty word, the list not writable).
    Q_INVOKABLE bool addWord(const QString &word);

    // Where dictionaries are looked for: beside the app (an AppImage's), the user's own
    // (hunspell in the data folder, ~/.local/share/hunspell), then the system's.
    [[nodiscard]] static QStringList dictionaryFolders(const QString &dataFolder);

  signals:
    // The misspelt words of a file's text as it was checked: [{start, end}] in UTF-16.
    void checked(const QString &path, const QVariantList &misspelt);
    void languageChanged();
    // A word was added: the texts are worth checking again.
    void wordsChanged();

  private:
    struct Dictionaries;
    // A check's answer, back on the interface thread.
    void take(const QString &path, int request, const QString &used, const QString &wanted,
              const QVariantList &misspelt);
    QString wordList_;
    std::function<QString()> mainText_;
    std::shared_ptr<Dictionaries> dictionaries_;
    QThreadPool pool_; // one thread: checks run in order, one dictionary use at a time
    std::map<QString, int> requests_;
    QString language_;
    QString missing_;
    bool available_{false};
};

} // namespace peertype::ui
