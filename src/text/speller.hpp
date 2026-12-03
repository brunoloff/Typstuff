#pragma once

#include <QHash>
#include <QString>
#include <QStringList>
#include <QStringView>

#include <memory>

namespace typstuff::text {

// A Hunspell dictionary, for spell checking. Not safe to use from two threads at once.
class Speller {
  public:
    // The dictionary whose .aff and .dic files are at base (findDictionary's path); nullptr when
    // they cannot be read, or typstuff was built without Hunspell.
    [[nodiscard]] static std::unique_ptr<Speller> open(const QString &base);
    // Whether typstuff was built with Hunspell.
    [[nodiscard]] static bool available();
    ~Speller();
    Speller(const Speller &) = delete;
    Speller &operator=(const Speller &) = delete;

    // Whether the dictionary (or the words added) has the word; answers are kept.
    [[nodiscard]] bool correct(QStringView word);
    // Hunspell's suggestions for a word, the likeliest first, at most `most`.
    [[nodiscard]] QStringList suggestions(const QString &word, int most = 6);
    // A word taken as correct from now on (a name, a term), as long as this lasts.
    void add(const QString &word);

  private:
    struct Dictionary;
    explicit Speller(std::unique_ptr<Dictionary> dictionary);
    std::unique_ptr<Dictionary> dictionary_;
    QHash<QString, bool> known_;
};

} // namespace typstuff::text
