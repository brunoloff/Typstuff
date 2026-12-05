import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Typstuff
import "Cards.js" as Cards
import "LatexFigure.js" as LatexFigure

// A LaTeX figure: its \includegraphics's file (replaced from a file, which comes into the
// project), the image's width as a share of the line, where the figure floats to, and its label.
ColumnLayout {
    id: card
    required property var host
    required property var info
    readonly property var figure: info.calls.find(c => c.environment && /^figure\*?$/.test(c.name))
    // The file's text, read again with each inspection.
    readonly property string text: info ? host.editor.textRange(0, Number.MAX_SAFE_INTEGER) : ""
    readonly property var graphic: figure ? LatexFigure.graphicIn(text, figure) : null
    // The \includegraphics as the inspector reads it (its options as items).
    readonly property var image: graphic ? host.editor.source.inspect(graphic.at + 1).calls[0] || null : null
    readonly property var widthArg: image ? Cards.argNamed(image, "width") : null
    readonly property real widthShare: widthArg ? LatexFigure.widthPercent(host.textOf(widthArg.value)) : NaN
    readonly property var placement: figure ? LatexFigure.placementOf(text, figure) : null
    spacing: 6

    function apply(edit) {
        if (edit)
            host.applyEdit(edit)
        host.done()
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        Icon { name: "photo"; size: 15; color: Theme.muted }
        UiText {
            Layout.fillWidth: true
            text: card.graphic ? card.host.textOf(card.graphic.file) : "A figure without \\includegraphics"
            font.family: card.graphic ? Theme.monoFont : Theme.sansFont
            font.pixelSize: Theme.small
            color: card.graphic ? Theme.ink : Theme.faint
        }
        PButton {
            visible: card.graphic !== null
            variant: "ghost"
            text: "Replace…"
            implicitHeight: 26
            onClicked: chooser.open()
        }
    }
    RowLayout {
        visible: card.image !== null
        Layout.fillWidth: true
        spacing: 6
        UiText { text: "Width"; color: Theme.muted; font.pixelSize: Theme.small; Layout.preferredWidth: 64 }
        PSlider {
            objectName: "figureWidth"
            Layout.fillWidth: true
            from: 10
            to: 100
            stepSize: 5
            value: isNaN(card.widthShare) ? 100 : card.widthShare
            onMoved: card.apply(Cards.setArg(card.image, "width", LatexFigure.widthText(value),
                                             (a, b) => card.host.textOf({ start: a, end: b })))
        }
        UiText {
            text: card.widthArg ? card.host.textOf(card.widthArg.value) : "its own"
            font.pixelSize: Theme.small
            color: Theme.muted
            Layout.preferredWidth: 70
            elide: Text.ElideRight
        }
    }
    RowLayout {
        visible: card.placement !== null
        spacing: 6
        UiText { text: "Placed"; color: Theme.muted; font.pixelSize: Theme.small; Layout.preferredWidth: 64 }
        PComboBox {
            objectName: "figurePlacement"
            implicitWidth: 150
            implicitHeight: 26
            model: LatexFigure.placementNames
            // A placement not in the list ([!ht]) shows as the default's place, and is kept until one is chosen.
            currentIndex: card.placement ? Math.max(0, LatexFigure.placements.indexOf(card.placement.value)) : 0
            onActivated: index => card.apply(LatexFigure.placementEdit(card.text, card.figure, LatexFigure.placements[index]))
        }
    }
    LabelField {
        Layout.fillWidth: true
        editor: card.host.editor
        labelled: card.info.labelled
    }
    FileDialog {
        id: chooser
        title: "Replace the image"
        nameFilters: ["Images (*.png *.jpg *.jpeg *.pdf *.eps)"]
        onAccepted: {
            const path = Workspace.importImage(selectedFile)
            if (path !== "" && card.graphic)
                card.host.applyEdit({ from: card.graphic.file.start, to: card.graphic.file.end, text: path })
        }
    }
}
