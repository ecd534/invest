import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1040
    height: 680
    minimumWidth: 760
    minimumHeight: 500
    visible: true
    title: qsTr("Cripto")
    color: theme.background

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground
    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    property int selectedIndex: 0

    Shortcut { sequence: "R"; onActivated: backend.refresh() }
    Shortcut { sequence: "Q"; onActivated: Qt.quit() }
    Shortcut { sequence: "?"; onActivated: help.opened ? help.close() : help.open() }
    Repeater {
        model: 8
        delegate: Item {
            required property int index
            Shortcut {
                sequence: String(index + 1)
                onActivated: if (index < backend.coins.length) win.selectedIndex = index
            }
        }
    }

    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 58
                color: theme.colors.lighter_background || theme.background

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    spacing: 16

                    Label {
                        text: "◆ " + qsTr("CRIPTO")
                        color: theme.accent
                        font.family: "monospace"
                        font.bold: true
                        font.pixelSize: 19
                    }
                    Label {
                        text: qsTr("LIVE MARKET")
                        color: theme.colors.muted || theme.foreground
                        font.family: "monospace"
                        font.pixelSize: 12
                    }
                    Item { Layout.fillWidth: true }
                    Label {
                        text: backend.loading ? qsTr("UPDATING...") : qsTr("CURRENCY: %1").arg(backend.currency)
                        color: backend.loading ? theme.accent : theme.colors.muted || theme.foreground
                        font.family: "monospace"
                        font.pixelSize: 12
                    }
                    Button {
                        id: refreshButton
                        text: backend.loading ? qsTr("...") : qsTr("REFRESH")
                        enabled: !backend.loading
                        onClicked: backend.refresh()
                        Material.roundedScale: theme.radius
                        contentItem: Label {
                            text: refreshButton.text
                            color: theme.accentForeground
                            font.family: "monospace"
                            font.pixelSize: 11
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: theme.background

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 18

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 480
                        color: theme.colors.lighter_background || theme.background
                        radius: Math.min(6, theme.radius)
                        border.color: theme.colors.selection || theme.foreground
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 0

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                Label { text: "#"; Layout.preferredWidth: 26; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                                Label { text: qsTr("ASSET"); Layout.fillWidth: true; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                                Label { text: qsTr("PRICE (BRL)"); Layout.preferredWidth: 150; horizontalAlignment: Text.AlignRight; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                                Label { text: "24H"; Layout.preferredWidth: 86; horizontalAlignment: Text.AlignRight; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                            }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.colors.selection || theme.foreground }

                            ListView {
                                id: coinList
                                objectName: "coinList"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                model: backend.coins
                                currentIndex: win.selectedIndex
                                spacing: 3
                                delegate: Rectangle {
                                    required property int index
                                    required property var modelData
                                    width: coinList.width
                                    height: 48
                                    radius: Math.min(4, theme.radius)
                                    color: index === win.selectedIndex ? theme.colors.selection || theme.accent : "transparent"
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        Label { text: String(index + 1).padStart(2, "0"); Layout.preferredWidth: 26; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0
                                            Label { text: modelData.symbol; color: index === win.selectedIndex ? theme.accent : theme.foreground; font.family: "monospace"; font.bold: true }
                                            Label { text: modelData.name; color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
                                        }
                                        Label {
                                            text: modelData.price.toLocaleString(Qt.locale(), "f", modelData.price < 1 ? 4 : 2)
                                            Layout.preferredWidth: 150
                                            horizontalAlignment: Text.AlignRight
                                            color: theme.foreground
                                            font.family: "monospace"
                                        }
                                        Label {
                                            text: (modelData.change >= 0 ? "+" : "") + modelData.change.toLocaleString(Qt.locale(), "f", 2) + "%"
                                            Layout.preferredWidth: 86
                                            horizontalAlignment: Text.AlignRight
                                            color: modelData.change >= 0 ? "#65d48a" : "#ff6b7a"
                                            font.family: "monospace"
                                        }
                                    }
                                    MouseArea { anchors.fill: parent; onClicked: win.selectedIndex = index }
                                }
                            }
                            Label {
                                visible: backend.coins.length === 0 && !backend.loading
                                Layout.alignment: Qt.AlignHCenter
                                text: backend.error.length > 0 ? backend.error : qsTr("Waiting for market data...")
                                color: "#ff6b7a"
                                font.family: "monospace"
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 280
                        Layout.fillHeight: true
                        color: theme.colors.lighter_background || theme.background
                        radius: Math.min(6, theme.radius)
                        border.color: theme.colors.selection || theme.foreground
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 22
                            spacing: 10
                            Label { text: qsTr("SELECTED ASSET"); color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
                            Label {
                                text: backend.coins.length > win.selectedIndex ? backend.coins[win.selectedIndex].symbol : "--"
                                color: theme.accent
                                font.family: "monospace"
                                font.bold: true
                                font.pixelSize: 34
                            }
                            Label {
                                text: backend.coins.length > win.selectedIndex ? backend.coins[win.selectedIndex].name : qsTr("No data")
                                color: theme.foreground
                                font.family: "monospace"
                            }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.colors.selection || theme.foreground }
                            Label { text: qsTr("CURRENT PRICE"); color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
                            Label {
                                text: backend.coins.length > win.selectedIndex ? "R$ " + backend.coins[win.selectedIndex].price.toLocaleString(Qt.locale(), "f", 2) : "--"
                                color: theme.foreground
                                font.family: "monospace"
                                font.pixelSize: 24
                            }
                            Label { text: qsTr("24H CHANGE"); color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
                            Label {
                                text: backend.coins.length > win.selectedIndex ? (backend.coins[win.selectedIndex].change >= 0 ? "+" : "") + backend.coins[win.selectedIndex].change.toLocaleString(Qt.locale(), "f", 2) + "%" : "--"
                                color: backend.coins.length > win.selectedIndex && backend.coins[win.selectedIndex].change >= 0 ? "#65d48a" : "#ff6b7a"
                                font.family: "monospace"
                                font.pixelSize: 20
                            }
                            Item { Layout.fillHeight: true }
                            Label {
                                Layout.fillWidth: true
                                text: backend.error.length > 0 ? backend.error : qsTr("Data from CoinGecko")
                                color: theme.colors.muted || theme.foreground
                                font.family: "monospace"
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                            }
                            Label {
                                text: backend.lastUpdated.length > 0 ? qsTr("Updated %1").arg(backend.lastUpdated.slice(11, 19)) : qsTr("Not updated yet")
                                color: theme.colors.muted || theme.foreground
                                font.family: "monospace"
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                color: theme.colors.lighter_background || theme.background
                Label {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    text: qsTr("R refresh   1–8 select asset   ? shortcuts   Q quit")
                    color: theme.colors.muted || theme.foreground
                    verticalAlignment: Text.AlignVCenter
                    font.family: "monospace"
                    font.pixelSize: 11
                }
            }
        }
    }

    Popup {
        id: help
        objectName: "help"
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 24
        background: Rectangle {
            color: theme.background
            border.color: theme.colors.selection
            radius: theme.radius
        }
        ColumnLayout {
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            spacing: 10
            Label { text: qsTr("SHORTCUTS"); color: theme.accent; font.family: "monospace"; font.bold: true }
            Label { text: qsTr("R   Refresh prices"); font.family: "monospace" }
            Label { text: qsTr("1–8 Select an asset"); font.family: "monospace" }
            Label { text: qsTr("?   Show or hide shortcuts"); font.family: "monospace" }
            Label { text: qsTr("Q   Quit"); font.family: "monospace" }
        }
    }
}
