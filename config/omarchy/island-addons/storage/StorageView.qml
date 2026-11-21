import QtQuick

// The storage card as an island view (see StorageAddon): the notch grows into it.
// Esc closes it; hover and click work on the card itself.
Item {
  id: view
  required property var host
  required property var model
  property bool active: false

  readonly property real cardScale: 0.75
  readonly property int surfacePadding: 12
  readonly property int surfaceWidth: Math.round(1168 * cardScale) + 2 * surfacePadding
  readonly property int surfaceRadius: Math.round(34 * cardScale) + surfacePadding

  implicitHeight: card.height
  onActiveChanged: if (active) Qt.callLater(function() { view.forceActiveFocus() })
  Keys.onEscapePressed: host.view = "rest"

  Card {
    id: card
    s: view.cardScale
    model: view.model
    mode: view.model && view.model.demo ? "demo" : "real"
    active: view.active
  }
}
