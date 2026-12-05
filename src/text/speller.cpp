#include "text/speller.hpp"

#include <QFile>

#ifdef TYPSTUFF_HAVE_HUNSPELL
#include <hunspell.hxx>
#endif

namespace typstuff::text {

#ifdef TYPSTUFF_HAVE_HUNSPELL

// Dictionaries are in UTF-8 nowadays; the words go in and out as their encoding says.
struct Speller::Dictionary {
    Hunspell hunspell;
    bool utf8;
    Dictionary(const QByteArray &aff, const QByteArray &dic)
        : hunspell(aff.constData(), dic.constData()),
          utf8(QByteArray::fromStdString(hunspell.get_dict_encoding()).toUpper() == "UTF-8") {}
    [[nodiscard]] std::string encode(QStringView word) const {
        return (utf8 ? word.toUtf8() : word.toLatin1()).toStdString();
    }
    [[nodiscard]] QString decode(const std::string &word) const {
        return utf8 ? QString::fromStdString(word) : QString::fromLatin1(word);
    }
};

std::unique_ptr<Speller> Speller::open(const QString &base) {
    const QString aff = base + QStringLiteral(".aff");
    const QString dic = base + QStringLiteral(".dic");
    if (base.isEmpty() || !QFile::exists(aff) || !QFile::exists(dic))
        return nullptr;
    return std::unique_ptr<Speller>(
        new Speller(std::make_unique<Dictionary>(QFile::encodeName(aff), QFile::encodeName(dic))));
}

bool Speller::available() { return true; }

bool Speller::correct(QStringView word) {
    const QString key = word.toString();
    const auto found = known_.constFind(key);
    if (found != known_.cend())
        return *found;
    bool right = dictionary_->hunspell.spell(dictionary_->encode(word));
    // A possessive ("rectangle's", "rectangle’s") of a word the dictionary has: Hunspell's
    // en_US marks only some nouns as taking one.
    if (!right && word.size() > 2 && word.back() == u's' &&
        (word[word.size() - 2] == u'\'' || word[word.size() - 2] == u'\u2019'))
        right = correct(word.first(word.size() - 2));
    known_.insert(key, right);
    return right;
}

QStringList Speller::suggestions(const QString &word, int most) {
    QStringList found;
    for (const std::string &suggestion : dictionary_->hunspell.suggest(dictionary_->encode(word))) {
        if (found.size() >= most)
            break;
        found << dictionary_->decode(suggestion);
    }
    return found;
}

void Speller::add(const QString &word) {
    dictionary_->hunspell.add(dictionary_->encode(word));
    known_.insert(word, true);
}

#else

// Built without Hunspell: no dictionary opens, so no Speller is ever made.
struct Speller::Dictionary {};

std::unique_ptr<Speller> Speller::open(const QString &) { return nullptr; }
bool Speller::available() { return false; }
bool Speller::correct(QStringView) { return true; }
QStringList Speller::suggestions(const QString &, int) { return {}; }
void Speller::add(const QString &) {}

#endif

Speller::Speller(std::unique_ptr<Dictionary> dictionary) : dictionary_(std::move(dictionary)) {}
Speller::~Speller() = default;

} // namespace typstuff::text
