import QtQuick

// The bar's Audio popup: CardWindow chrome around the same QuickAudioBody
// the OmniMenu Audio tile shows, so both stay identical.
CardWindow {
  id: audioPopup
  required property var root

  theme: root
  revealed: root.audioVisible
  cardWidth: 400
  layerNamespace: "zanken-audio"
  footer: "↑↓ ROW · ←→ VOLUME · M MUTE · ESC CLOSE"

  anchorEdge: root.barEdge
  anchorBarX: root.popupAnchorX
  anchorBarY: root.popupAnchorY

  title: "AUDIO OUTPUT"
  subtitle: root.audio.muted ? "MUTED" : "VOLUME · " + root.audio.vol + "%"

  onDismiss: root.audioVisible = false
  onRevealedChanged: if (revealed) audioBody.refresh()

  onKeyPressed: function(event) {
    if (event.key === Qt.Key_Escape) {
      root.audioVisible = false;
      event.accepted = true;
    } else if (audioBody.kbdHandle(event)) {
      event.accepted = true;
    }
  }

  QuickAudioBody {
    id: audioBody
    width: parent.width
    root: audioPopup.root
    nav:  audioPopup.root
  }
}
