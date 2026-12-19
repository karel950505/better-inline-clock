/*
 * Copyright 2013 Sebastian Kügler <sebas@kde.org>
 * Copyright 2015 Martin Klapetek <mklapetek@kde.org>
 * Copyright 2026 Kárel García Medina <karelporquenohaymasnada@gmail.com>
 *
 * This program is free software; you can redistribute it and/or
 * modify it under the terms of the GNU General Public License as
 * published by the Free Software Foundation; either version 2 of
 * the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */
import QtQuick 2.4
import QtQuick.Layouts 1.1
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.calendar 2.0 as PlasmaCalendar
import org.kde.plasma.components 2.0 as PlasmaComponents
import org.kde.plasma.extras 2.0 as PlasmaExtras

Item {
    id: calendar

    Layout.minimumWidth: _minimumWidth
    Layout.minimumHeight: _minimumHeight

    // The "sensible" values
    property int _minimumWidth: (showAgenda ? agendaViewWidth : 0) + monthViewWidth
    property int _minimumHeight: units.gridUnit * 14
    Layout.preferredWidth: _minimumWidth
    Layout.preferredHeight: _minimumHeight * 1.5

    readonly property bool showAgenda: PlasmaCalendar.EventPluginsManager.enabledPlugins.length > 0

    readonly property int agendaViewWidth: _minimumHeight * 1.5
    readonly property int monthViewWidth: monthView.showWeekNumbers ? Math.round(_minimumHeight * 1.75) : Math.round(_minimumHeight * 1.5)

    property int boxWidth: (agendaViewWidth + monthViewWidth - ((showAgenda ? 3 : 4) * spacing)) / 2

    property int spacing: units.largeSpacing
    property alias borderWidth: monthView.borderWidth
    property alias monthView: monthView

    property bool debug: false

    // --- Google Calendar iCal integration ---
    // Events are kept as a plain JS array (NOT a ListModel): ListModel's
    // QVariant round-trip breaks the QDateTime values the original agenda
    // delegate relies on (modelData.startDateTime.getHours() etc.), which
    // makes rows render empty. Plain arrays keep real JS Date objects.
    property string icalUrl: ""
    property var icalEvents: []

    Timer {
        id: icalFetchTimer
        interval: 15 * 60 * 1000 // 15 minutes
        repeat: true
        triggeredOnStart: false
        onTriggered: fetchICal()
    }

    function fetchICal() {
        if (!icalUrl) {
            return;
        }
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE) {
                if (xhr.status === 200) {
                    console.log("BetterInlineClock: iCal fetched OK (" + xhr.responseText.length + " bytes)");
                    parseICal(xhr.responseText);
                } else {
                    icalEvents = [];
                    console.log("BetterInlineClock: iCal fetch failed with status " + xhr.status);
                }
            }
        };
        xhr.onerror = function() {
            icalEvents = [];
            console.log("BetterInlineClock: iCal fetch error (network/CORS)");
        };
        xhr.open("GET", icalUrl, true);
        xhr.setRequestHeader("User-Agent", "Mozilla/5.0 (KDE Plasma Better Inline Clock)");
        xhr.send();
    }

    function parseICal(text) {
        var events = [];
        var lines = text.split(/\r?\n/);
        // Unfold continued lines (RFC 5545: continuation starts with space/tab)
        var unfolded = [];
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];
            if (i + 1 < lines.length && (lines[i + 1][0] === " " || lines[i + 1][0] === "\t")) {
                unfolded.push(line + lines[i + 1].substring(1));
                i++;
            } else {
                unfolded.push(line);
            }
        }

        var inEvent = false;
        var event = {};
        for (var j = 0; j < unfolded.length; j++) {
            var uLine = unfolded[j];
            if (uLine === "BEGIN:VEVENT") {
                inEvent = true;
                event = {};
            } else if (uLine === "END:VEVENT") {
                inEvent = false;
                if (event.summary || event.dtstart) {
                    var start = event.dtstart ? parseICalDateTime(event.dtstart) : null;
                    var end = event.dtend ? parseICalDateTime(event.dtend) : null;
                    events.push({
                        title: event.summary || i18n("Untitled event"),
                        description: event.description || "",
                        location: event.location || "",
                        start: start ? start.date : new Date(),
                        end: end ? end.date : new Date(),
                        isAllDay: start ? start.allDay : false,
                        uid: event.uid || "",
                        eventColor: event.color || ""
                    });
                }
            } else if (inEvent) {
                var colonIdx = uLine.indexOf(":");
                if (colonIdx === -1) {
                    continue;
                }
                var name = uLine.substring(0, colonIdx);
                var value = uLine.substring(colonIdx + 1);
                var semiIdx = name.indexOf(";");
                if (semiIdx !== -1) {
                    name = name.substring(0, semiIdx);
                }
                name = name.toUpperCase();
                if (name === "DTSTART") {
                    event.dtstart = value;
                } else if (name === "DTEND") {
                    event.dtend = value;
                } else if (name === "SUMMARY") {
                    event.summary = value;
                } else if (name === "DESCRIPTION") {
                    event.description = value;
                } else if (name === "LOCATION") {
                    event.location = value;
                } else if (name === "UID") {
                    event.uid = value;
                } else if (name === "COLOR") {
                    event.color = value;
                } else if (name === "CATEGORIES") {
                    event.categories = value;
                }
            }
        }
        icalEvents = events;
        console.log("BetterInlineClock: parsed " + events.length + " events from iCal feed");
        updateAgenda();
    }

    function parseICalDateTime(value) {
        var m = value.match(/^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})(Z)?)?$/);
        if (!m) {
            return null;
        }
        var y = parseInt(m[1], 10);
        var mo = parseInt(m[2], 10) - 1;
        var d = parseInt(m[3], 10);
        var isAllDay = !m[4];
        var date;
        if (isAllDay) {
            date = new Date(y, mo, d);
        } else if (m[7] === "Z") {
            date = new Date(Date.UTC(y, mo, d, parseInt(m[4], 10), parseInt(m[5], 10), parseInt(m[6], 10)));
        } else {
            date = new Date(y, mo, d, parseInt(m[4], 10), parseInt(m[5], 10), parseInt(m[6], 10));
        }
        return { date: date, allDay: isAllDay };
    }

    function eventMatchesDate(event, date) {
        if (!event.start || !date) {
            return false;
        }
        var dayStart = new Date(date.getFullYear(), date.getMonth(), date.getDate());
        var dayEnd = new Date(date.getFullYear(), date.getMonth(), date.getDate(), 23, 59, 59, 999);
        var evStart = event.start;
        var evEnd = event.end || event.start;
        return evStart <= dayEnd && evEnd >= dayStart;
    }

    // Builds the merged agenda list: plugin events + iCal events for the
    // selected date, chronologically sorted, assigned directly to the
    // ListView model (same architecture as the original code).
    function updateAgenda() {
        var date = monthView.currentDate;
        var allEvents = [];

        // Plugin events (original source, best-effort with guards)
        if (monthView && monthView.daysModel) {
            var raw = null;
            try {
                raw = monthView.daysModel.eventsForDate(date);
            } catch (e) {
                console.log("BetterInlineClock: eventsForDate failed: " + e);
            }
            if (raw) {
                for (var i = 0; i < raw.length; i++) {
                    try {
                        var ev = raw[i];
                        var s = ev.startDateTime;
                        var e = ev.endDateTime;
                        allEvents.push({
                            title: ev.title || "",
                            description: ev.description || "",
                            startDateTime: s ? new Date(s.getTime()) : new Date(),
                            endDateTime: e ? new Date(e.getTime()) : new Date(),
                            isAllDay: !!ev.isAllDay,
                            eventColor: ev.eventColor || "",
                            eventType: ev.eventType || "event",
                            uid: ev.uid || ""
                        });
                    } catch (e) {
                        console.log("BetterInlineClock: skipping malformed plugin event: " + e);
                    }
                }
            }
        } else {
            console.log("BetterInlineClock: daysModel not ready yet");
        }

        // iCal events overlapping the selected date
        for (var k = 0; k < icalEvents.length; k++) {
            var iev = icalEvents[k];
            if (eventMatchesDate(iev, date)) {
                allEvents.push({
                    title: iev.title || "",
                    description: iev.description !== "" ? iev.description : (iev.location || ""),
                    startDateTime: iev.start,
                    endDateTime: iev.end,
                    isAllDay: iev.isAllDay,
                    eventColor: iev.eventColor || "#1a73e8",
                    eventType: "event",
                    uid: iev.uid || ""
                });
            }
        }

        allEvents.sort(function(a, b) { return a.startDateTime - b.startDateTime; });

        console.log("BetterInlineClock: agenda for " + (date ? date.toString() : "?") +
                    " -> " + allEvents.length + " events (icalFeed=" + icalEvents.length + ")");

        // Reset to null first (original comment: QML sees matching sizes
        // and skips updates otherwise), then assign the merged array.
        holidaysList.model = null;
        holidaysList.model = allEvents;
    }

    Connections {
        target: plasmoid.configuration
        onDataChanged: {
            var url = plasmoid.configuration.icalUrl;
            if (url !== icalUrl) {
                icalUrl = url;
                if (url) {
                    icalFetchTimer.start();
                    fetchICal();
                } else {
                    icalFetchTimer.stop();
                    icalEvents = [];
                    updateAgenda();
                }
            }
        }
    }

    Component.onCompleted: {
        icalUrl = plasmoid.configuration.icalUrl;
        if (icalUrl) {
            icalFetchTimer.start();
            fetchICal();
        }
    }

    property bool isExpanded: plasmoid.expanded

    onIsExpandedChanged: {
        // clear all the selections when the plasmoid is showing/hiding
        monthView.resetToToday();
    }

    Item {
        id: agenda
        visible: calendar.showAgenda || icalUrl !== ""

        width: boxWidth
        anchors {
            top: parent.top
            left: parent.left
            bottom: parent.bottom
            leftMargin: spacing
            topMargin: spacing
            bottomMargin: spacing
        }

        function dateString(format) {
            return Qt.formatDate(monthView.currentDate, format);
        }

        function formatDateWithoutYear(date) {
            // Unfortunatelly Qt overrides ECMA's Date.toLocaleDateString(),
            // which is able to return locale-specific date-and-month-only date
            // formats, with its dumb version that only supports Qt::DateFormat
            // enum subset. So to get a day-and-month-only date format string we
            // must resort to this magic and hope there are no locales that use
            // other separators...
            var format = Qt.locale().dateFormat(Locale.ShortFormat).replace(/[./ ]*Y{2,4}[./ ]*/i, '');
            return Qt.formatDate(date, format);
        }

        Connections {
            target: monthView

            onCurrentDateChanged: {
                updateAgenda();
            }
        }

        Connections {
            target: monthView.daysModel

            onAgendaUpdated: {
                // Checks if the dates are the same, comparing the date objects
                // directly won't work and this does a simple integer subtracting
                // so should be fastest. One of the JS weirdness.
                if (updatedDate - monthView.currentDate === 0) {
                    updateAgenda();
                }
            }
        }

        Connections {
            target: plasmoid.configuration

            onEnabledCalendarPluginsChanged: {
                PlasmaCalendar.EventPluginsManager.enabledPlugins = plasmoid.configuration.enabledCalendarPlugins;
            }
        }

        Binding {
            target: plasmoid
            property: "hideOnWindowDeactivate"
            value: !plasmoid.configuration.pin
        }

        PlasmaComponents.Label {
            id: dayLabel
            anchors.left: parent.left
            height: dayHeading.height + dateHeading.height
            width: paintedWidth
            font.pixelSize: height
            font.weight: Font.Light
            text: agenda.dateString("dd")
            opacity: 0.6
        }

        PlasmaExtras.Heading {
            id: dayHeading
            anchors {
                top: parent.top
                left: dayLabel.right
                right: parent.right
                leftMargin: spacing / 2
            }
            level: 1
            elide: Text.ElideRight
            text: agenda.dateString("dddd")
        }
        PlasmaComponents.Label {
            id: dateHeading
            anchors {
                top: dayHeading.bottom
                left: dayLabel.right
                right: parent.right
                leftMargin: spacing / 2
            }
            elide: Text.ElideRight
            text: Qt.locale().standaloneMonthName(monthView.currentDate.getMonth())
                             + agenda.dateString(" yyyy")
        }

        TextMetrics {
            id: dateLabelMetrics

            // Date/time are arbitrary values with all parts being two-digit
            readonly property string timeString: Qt.formatTime(new Date(2000, 12, 12, 12, 12, 12, 12))
            readonly property string dateString: agenda.formatDateWithoutYear(new Date(2000, 12, 12, 12, 12, 12))

            font: theme.defaultFont
            text: timeString.length > dateString.length ? timeString : dateString
        }

        PlasmaExtras.ScrollArea {
            id: holidaysView
            anchors {
                top: dateHeading.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            flickableItem.boundsBehavior: Flickable.StopAtBounds

            ListView {
                id: holidaysList

                delegate: PlasmaComponents.ListItem {
                    id: eventItem
                    property bool hasTime: {
                        // Explicitly all-day event
                        if (modelData.isAllDay) {
                            return false;
                        }
                        // Multi-day event which does not start or end today (so
                        // is all-day from today's point of view)
                        if (modelData.startDateTime - monthView.currentDate < 0 &&
                            modelData.endDateTime - monthView.currentDate > 86400000) { // 24hrs in ms
                            return false;
                        }

                        // Non-explicit all-day event
                        var startIsMidnight = modelData.startDateTime.getHours() == 0
                                           && modelData.startDateTime.getMinutes() == 0;

                        var endIsMidnight = modelData.endDateTime.getHours() == 0
                                         && modelData.endDateTime.getMinutes() == 0;

                        var sameDay = modelData.startDateTime.getDate() == modelData.endDateTime.getDate()
                                   && modelData.startDateTime.getDay() == modelData.endDateTime.getDay()

                        if (startIsMidnight && endIsMidnight && sameDay) {
                            return false
                        }

                        return true;
                    }

                    PlasmaCore.ToolTipArea {
                        width: parent.width
                        height: eventGrid.height
                        active: eventTitle.truncated || eventDescription.truncated
                        mainText: active ? eventTitle.text : ""
                        subText: active ? eventDescription.text : ""

                        GridLayout {
                            id: eventGrid
                            columns: 3
                            rows: 2
                            rowSpacing: 0
                            columnSpacing: 2 * units.smallSpacing

                            width: parent.width

                            Rectangle {
                                id: eventColor

                                Layout.row: 0
                                Layout.column: 0
                                Layout.rowSpan: 2
                                Layout.fillHeight: true

                                color: modelData.eventColor
                                width: 5 * units.devicePixelRatio
                                visible: modelData.eventColor !== ""
                            }

                            PlasmaComponents.Label {
                                id: startTimeLabel

                                readonly property bool startsToday: modelData.startDateTime - monthView.currentDate >= 0
                                readonly property bool startedYesterdayLessThan12HoursAgo: modelData.startDateTime - monthView.currentDate >= -43200000 //12hrs in ms

                                Layout.row: 0
                                Layout.column: 1
                                Layout.minimumWidth: dateLabelMetrics.width

                                text: startsToday || startedYesterdayLessThan12HoursAgo
                                        ? Qt.formatTime(modelData.startDateTime)
                                        : agenda.formatDateWithoutYear(modelData.startDateTime)
                                horizontalAlignment: Qt.AlignRight
                                visible: eventItem.hasTime
                            }

                            PlasmaComponents.Label {
                                id: endTimeLabel

                                readonly property bool endsToday: modelData.endDateTime - monthView.currentDate <= 86400000 // 24hrs in ms
                                readonly property bool endsTomorrowInLessThan12Hours: modelData.endDateTime - monthView.currentDate <= 86400000 + 43200000 // 36hrs in ms

                                Layout.row: 1
                                Layout.column: 1
                                Layout.minimumWidth: dateLabelMetrics.width

                                text: endsToday || endsTomorrowInLessThan12Hours
                                        ? Qt.formatTime(modelData.endDateTime)
                                        : agenda.formatDateWithoutYear(modelData.endDateTime)
                                horizontalAlignment: Qt.AlignRight
                                enabled: false

                                visible: eventItem.hasTime
                            }

                            PlasmaComponents.Label {
                                id: eventTitle

                                readonly property bool wrap: eventDescription.text === ""

                                Layout.row: 0
                                Layout.rowSpan: wrap ? 2 : 1
                                Layout.column: 2
                                Layout.fillWidth: true

                                font.weight: Font.Bold
                                elide: Text.ElideRight
                                text: modelData.title
                                verticalAlignment: Text.AlignVCenter
                                maximumLineCount: 2
                                wrapMode: wrap ? Text.Wrap : Text.NoWrap
                            }

                            PlasmaComponents.Label {
                                id: eventDescription

                                Layout.row: 1
                                Layout.column: 2
                                Layout.fillWidth: true

                                elide: Text.ElideRight
                                text: modelData.description
                                verticalAlignment: Text.AlignVCenter
                                enabled: false

                                visible: text !== ""
                            }
                        }
                    }
                }

                section.property: "modelData.eventType"
                section.delegate: PlasmaExtras.Heading {
                    level: 3
                    elide: Text.ElideRight
                    text: section
                }
            }
        }

        PlasmaExtras.Heading {
            anchors.fill: holidaysView
            anchors.leftMargin: units.largeSpacing
            anchors.rightMargin: units.largeSpacing
            text: monthView.isToday(monthView.currentDate) ? i18n("No events for today")
                                                           : i18n("No events for this day");
            level: 3
            opacity: 0.4
            visible: holidaysList.count == 0
        }

    }
    Item {
        id: cal
        width: boxWidth
        anchors {
            top: parent.top
            right: parent.right
            bottom: parent.bottom
            margins: spacing
        }

        PlasmaCalendar.MonthView {
            id: monthView
            borderOpacity: plasmoid.configuration.showBorders ? 0.25 : 0
            today: root.tzDate
            showWeekNumbers: plasmoid.configuration.showWeekNumbers
            anchors.fill: parent
        }

    }

    // Allows the user to keep the calendar open for reference
    PlasmaComponents.ToolButton {
        anchors.right: parent.right
        width: Math.round(units.gridUnit * 1.25)
        height: width
        checkable: true
        iconSource: "window-pin"
        checked: plasmoid.configuration.pin
        onCheckedChanged: plasmoid.configuration.pin = checked
        tooltip: i18n("Keep Open")
    }
}
