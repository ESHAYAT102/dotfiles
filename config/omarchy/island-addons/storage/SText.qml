import QtQuick

// Text placed by its baseline, in the card's design units. Qt rounds font sizes to
// whole pixels, so the glyphs are laid out at the nearest whole size and scaled the
// last fraction, which keeps widths and baselines on the design's fractional sizes.
Text {
  id: t
  property real s: 1
  property real px: 23
  property real baselineY: 0
  property real spacing: 0
  property int weight: Font.Normal
  readonly property real want: px * s
  readonly property int whole: Math.max(1, Math.round(want))
  readonly property real adv: implicitWidth * scale     // laid-out width in px
  width: implicitWidth * scale
  textFormat: Text.PlainText
  font.family: "Inter"
  font.weight: weight
  font.pixelSize: whole
  font.letterSpacing: spacing * s / scale
  font.hintingPreference: Font.PreferNoHinting
  font.kerning: true
  renderType: Text.QtRendering
  scale: want / whole
  transformOrigin: Item.TopLeft
  y: baselineY * s - baselineOffset * scale
}
