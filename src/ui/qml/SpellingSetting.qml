import QtQuick
import QtQuick.Layouts
import Typstuff

// The Spelling setting: whether to underline misspelt words, and under it, when the document's
// language has no dictionary installed, which one is used instead.
ColumnLayout {
    id: setting
    required property var settings // Workspace.settings
    spacing: 2
    PCheckBox {
        Layout.fillWidth: true
        enabled: Workspace.spelling.available
        text: Workspace.spelling.available ? "Underline misspelt words (the document's language, else English)"
                                           : "No spelling dictionary is installed (Hunspell's)"
        checked: setting.settings.spellCheck && Workspace.spelling.available
        onToggled: setting.settings.spellCheck = checked
    }
    UiText {
        objectName: "missingDictionary"
        Layout.fillWidth: true
        visible: Workspace.spelling.missing !== ""
        wrapMode: Text.Wrap
        color: Theme.faint
        font.pixelSize: Theme.small
        text: "No " + Workspace.spelling.missing.replace("_", "-") + " dictionary is installed: spelling uses "
              + Workspace.spelling.language.replace("_", "-") + ". Hunspell dictionaries in ~/.local/share/hunspell are found too."
    }
}
