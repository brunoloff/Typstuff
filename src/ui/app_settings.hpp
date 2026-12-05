#pragma once

#include "project/settings_store.hpp"

#include <QObject>
#include <QtQml/qqmlregistration.h>

namespace typstuff::ui {

// Settings for the interface: every field of project::Settings as a property. Changes apply
// at once where they can and are saved to the data folder.
class AppSettings : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("The workspace has one")
#define TYPSTUFF_SETTING(type, field)                                                              \
    Q_PROPERTY(type field READ field WRITE set_##field NOTIFY changed)                             \
  public:                                                                                          \
    [[nodiscard]] type field() const { return settings_.field; }                                   \
    void set_##field(const type &value) {                                                          \
        if (settings_.field == value)                                                              \
            return;                                                                                \
        settings_.field = value;                                                                   \
        save();                                                                                    \
    }                                                                                              \
                                                                                                   \
  private:
    TYPSTUFF_SETTING(QString, name)
    TYPSTUFF_SETTING(QString, email)
    TYPSTUFF_SETTING(int, editorFontSize)
    TYPSTUFF_SETTING(int, scrollSpeed)
    TYPSTUFF_SETTING(bool, smoothScrolling)
    TYPSTUFF_SETTING(bool, wrapLines)
    TYPSTUFF_SETTING(bool, closeBrackets)
    TYPSTUFF_SETTING(bool, spellCheck)
    TYPSTUFF_SETTING(bool, authorMargin)
    TYPSTUFF_SETTING(bool, cursorNames)
    TYPSTUFF_SETTING(bool, cursorsInPages)
    TYPSTUFF_SETTING(bool, oneSide)
    TYPSTUFF_SETTING(bool, singlePage)
    TYPSTUFF_SETTING(bool, pageStrip)
    TYPSTUFF_SETTING(bool, pagesWindow)
    TYPSTUFF_SETTING(int, autosaveSeconds)
    TYPSTUFF_SETTING(int, quietSeconds)
    TYPSTUFF_SETTING(bool, pushOnQuit)
    TYPSTUFF_SETTING(QString, bootstrap)
    TYPSTUFF_SETTING(QString, discovery)
    TYPSTUFF_SETTING(QString, stun)
    TYPSTUFF_SETTING(QString, turn)
    TYPSTUFF_SETTING(bool, systemFonts)
    TYPSTUFF_SETTING(bool, allowDownloads)
    TYPSTUFF_SETTING(QString, aiTool)
    TYPSTUFF_SETTING(QString, aiCommand)
    TYPSTUFF_SETTING(QString, aiModel)
    TYPSTUFF_SETTING(bool, listHintShown)
    TYPSTUFF_SETTING(int, sidePanelWidth)
    TYPSTUFF_SETTING(bool, bugReports)
    TYPSTUFF_SETTING(QString, latexProgram)
    TYPSTUFF_SETTING(QString, texLivePath)
    TYPSTUFF_SETTING(bool, shelfDownloads)
    TYPSTUFF_SETTING(bool, boxWarnings)
#undef TYPSTUFF_SETTING
    // Who this device writes as, after the settings and git's configuration.
    Q_PROPERTY(QString shownName READ shownName NOTIFY identityChanged)
    Q_PROPERTY(QString shownEmail READ shownEmail NOTIFY identityChanged)
    Q_PROPERTY(QString deviceKey READ deviceKey CONSTANT)

  public:
    AppSettings(QString folder, QString deviceKey, QObject *parent = nullptr);
    [[nodiscard]] const project::Settings &values() const { return settings_; }
    [[nodiscard]] const QString &folder() const { return folder_; }
    [[nodiscard]] QString shownName() const { return shownName_; }
    [[nodiscard]] QString shownEmail() const { return shownEmail_; }
    [[nodiscard]] QString deviceKey() const { return deviceKey_; }
    void setIdentity(const QString &name, const QString &email);

  signals:
    void changed();
    void identityChanged();

  private:
    void save();
    QString folder_;
    QString deviceKey_;
    project::Settings settings_;
    QString shownName_;
    QString shownEmail_;
};

} // namespace typstuff::ui
