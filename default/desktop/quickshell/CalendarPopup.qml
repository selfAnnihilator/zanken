import QtQuick

// The bar's Calendar popup: CardWindow chrome around the same
// QuickCalendarBody the OmniMenu Calendar tile shows. The month name and
// chevrons sit in the card header instead of the body's own.
CardWindow {
    id: calendarPopup
    required property var root

    theme: root
    revealed: root.calendarVisible
    cardWidth: 322
    layerNamespace: "zanken-calendar"
    title: root.calendarMonthName
    subtitle: root.calendarYear
    footer: "ARROWS DAY · PGUP/DN MONTH · HOME"

    anchorEdge: root.barEdge
    anchorBarX: root.popupAnchorX
    anchorBarY: root.popupAnchorY

    headerRight: Row {
        spacing: 12
        CalendarChevron {
            root: calendarPopup.root
            text: "‹"
            onTriggered: calBody.shiftMonth(-1)
        }
        CalendarChevron {
            root: calendarPopup.root
            text: "•"
            restColor: calendarPopup.root.inkDeep
            font.pixelSize: 19
            onTriggered: calBody.goToday()
        }
        CalendarChevron {
            root: calendarPopup.root
            text: "›"
            onTriggered: calBody.shiftMonth(1)
        }
    }

    onDismiss: root.calendarVisible = false
    onKeyPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
            root.calendarVisible = false;
            event.accepted = true;
        } else if (calBody.kbdHandle(event)) {
            event.accepted = true;
        }
    }

    QuickCalendarBody {
        id: calBody
        width: parent.width
        root: calendarPopup.root
        nav:  calendarPopup.root
        showHeader: false
        large: true
    }
}
