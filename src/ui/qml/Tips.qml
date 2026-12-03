pragma Singleton
import QtQuick

// What the tips share: whether a menu or a dialog is open or has just closed. One opened by its
// key, the mouse resting on a toolbar button, took the button's hover away and gave it back on
// closing; one clicked over the outline left the mouse on a row: either way a tip showed with
// no move of the mouse, over the menu bar or the outline, and stayed while the user typed. A
// hover that comes from a menu closing (fromClosing) shows no tip until the mouse leaves and
// comes back (FormatButton, the outline's rows).
QtObject {
    property int open: 0
    property double closedAt: 0
    onOpenChanged: if (open === 0) closedAt = Date.now()
    function fromClosing() { return open > 0 || Date.now() - closedAt < 500 }
}
