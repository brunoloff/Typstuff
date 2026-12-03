import QtQuick
import QtQuick.Layouts
import Typstuff
import "Shortcuts.js" as Shortcuts

// Help → Keyboard shortcuts: the keys of the menus, the palette, the toolbar and the text, in
// groups (Shortcuts.js), read from the menus each time it opens.
PDialog {
    id: dialog
    objectName: "shortcutsDialog"
    // The menus to read: [{title, menu}] (a PMenu; its submenus are read too).
    property var menus: []
    property var rows: []
    title: "Keyboard shortcuts"
    cardWidth: 520

    // A menu's rows with keys, [{text, keys}], those of its submenus under their title.
    function rowsOf(menu) {
        const out = []
        for (let i = 0; i < menu.count; ++i) {
            const item = menu.itemAt(i)
            if (item?.subMenu)
                out.push({ title: item.subMenu.title, rows: rowsOf(item.subMenu) })
            else if (item?.shortcutText)
                out.push({ text: item.text, keys: item.shortcutText })
        }
        return out
    }
    onAboutToShow: {
        const groups = []
        for (const m of menus) {
            const read = rowsOf(m.menu)
            groups.push({ title: m.title, rows: read.filter(r => !r.title) })
            groups.push(...read.filter(r => r.title))
        }
        rows = Shortcuts.rows(groups)
    }

    ListView {
        id: list
        objectName: "shortcutRows"
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, 460)
        clip: true
        model: dialog.rows
        section.property: "group"
        section.delegate: UiText {
            required property string section
            text: section
            font.weight: Font.Medium
            topPadding: 10
            bottomPadding: 4
        }
        delegate: RowLayout {
            id: row
            required property var modelData
            width: ListView.view.width
            height: 24
            UiText { text: row.modelData.text; Layout.fillWidth: true }
            UiText { text: row.modelData.keys; color: Theme.muted; font.family: Theme.monoFont; font.pixelSize: Theme.small }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Item { Layout.fillWidth: true }
        PButton { text: "Done"; onClicked: dialog.close() }
    }
}
