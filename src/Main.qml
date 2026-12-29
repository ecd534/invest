import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1080
    height: 720
    minimumWidth: 800
    minimumHeight: 540
    visible: true
    title: qsTr("Invest")
    color: theme.background

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground
    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    property int currentTab: 0
    property int selectedCoin: 0
    property int selectedRate: 0

    Shortcut { sequence: "R"; onActivated: backend.refresh() }
    Shortcut { sequence: "C"; onActivated: win.currentTab = 0 }
    Shortcut { sequence: "D"; onActivated: win.currentTab = 1 }
    Shortcut { sequence: "O"; onActivated: win.currentTab = 2 }
    Shortcut { sequence: "Q"; onActivated: Qt.quit() }
    Shortcut { sequence: "?"; onActivated: help.opened ? help.close() : help.open() }
    Repeater {
        model: 8
        delegate: Item {
            required property int index
            Shortcut {
                sequence: String(index + 1)
                onActivated: {
                    if (win.currentTab === 0 && index < backend.coins.length)
                        win.selectedCoin = index
                    else if (win.currentTab === 1 && index < backend.rates.length)
                        win.selectedRate = index
                }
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
                Layout.preferredHeight: 74
                color: theme.colors.lighter_background || theme.background

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    spacing: 14

                    Label {
                        text: "◆ " + qsTr("INVEST")
                        color: theme.accent
                        font.family: "monospace"
                        font.bold: true
                        font.pixelSize: 19
                    }
                    Label {
                        text: qsTr("MARKET MONITOR")
                        color: theme.colors.muted || theme.foreground
                        font.family: "monospace"
                        font.pixelSize: 11
                    }
                    Item { Layout.fillWidth: true }
                    RowLayout {
                        spacing: 4
                        Repeater {
                            model: [
                                { key: "C", label: qsTr("CRYPTO") },
                                { key: "D", label: qsTr("EXCHANGE") },
                                { key: "O", label: qsTr("GOLD") }
                            ]
                            delegate: Button {
                                id: tabButton
                                required property int index
                                required property var modelData
                                text: modelData.label
                                highlighted: win.currentTab === index
                                onClicked: win.currentTab = index
                                Material.roundedScale: theme.radius
                                contentItem: Label {
                                    text: tabButton.text
                                    color: tabButton.highlighted ? theme.accentForeground : theme.foreground
                                    font.family: "monospace"
                                    font.pixelSize: 10
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }
                    Label {
                        text: backend.loading ? qsTr("UPDATING...") : qsTr("BRL")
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

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: win.currentTab

                Item {
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 18
                        MarketList {
                            objectName: "coinList"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            title: qsTr("CRYPTOCURRENCIES")
                            listModel: backend.coins
                            selectedIndex: win.selectedCoin
                            onSelectedIndexChanged: win.selectedCoin = selectedIndex
                            showLongChanges: true
                        }
                        DetailCard {
                            Layout.preferredWidth: 290
                            Layout.fillHeight: true
                            title: qsTr("SELECTED CRYPTO")
                            symbol: backend.coins.length > win.selectedCoin ? backend.coins[win.selectedCoin].symbol : "--"
                            name: backend.coins.length > win.selectedCoin ? backend.coins[win.selectedCoin].name : qsTr("No data")
                            valueLabel: qsTr("CURRENT PRICE")
                            value: backend.coins.length > win.selectedCoin ? "R$ " + backend.coins[win.selectedCoin].price.toLocaleString(Qt.locale(), "f", 2) : "--"
                            change: backend.coins.length > win.selectedCoin ? backend.coins[win.selectedCoin].change : 0
                            sourceText: qsTr("Data from CoinGecko")
                            showError: true
                        }
                    }
                }

                Item {
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 18
                        MarketList {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            title: qsTr("MAIN CURRENCIES")
                            listModel: backend.rates
                            selectedIndex: win.selectedRate
                            onSelectedIndexChanged: win.selectedRate = selectedIndex
                            priceKey: "bid"
                            priceDecimals: 4
                            pricePrefix: "R$ "
                        }
                        DetailCard {
                            Layout.preferredWidth: 290
                            Layout.fillHeight: true
                            title: qsTr("SELECTED CURRENCY")
                            symbol: backend.rates.length > win.selectedRate ? backend.rates[win.selectedRate].symbol + "/BRL" : "--"
                            name: backend.rates.length > win.selectedRate ? backend.rates[win.selectedRate].name : qsTr("No data")
                            valueLabel: qsTr("BUYING RATE")
                            value: backend.rates.length > win.selectedRate ? "R$ " + backend.rates[win.selectedRate].bid.toLocaleString(Qt.locale(), "f", 4) : "--"
                            change: backend.rates.length > win.selectedRate ? backend.rates[win.selectedRate].change : 0
                            extraLabel: qsTr("SELLING RATE")
                            extraValue: backend.rates.length > win.selectedRate ? "R$ " + backend.rates[win.selectedRate].ask.toLocaleString(Qt.locale(), "f", 4) : "--"
                            sourceText: qsTr("Data from AwesomeAPI")
                        }
                    }
                }

                Item {
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 18
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: theme.colors.lighter_background || theme.background
                            radius: Math.min(6, theme.radius)
                            border.color: theme.colors.selection || theme.foreground
                            border.width: 1
                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 24
                                spacing: 14
                                Label { text: qsTr("GOLD TODAY"); color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 12 }
                                Label { text: qsTr("XAU / BRL"); color: theme.accent; font.family: "monospace"; font.bold: true; font.pixelSize: 38 }
                                Label { text: qsTr("Gold per troy ounce"); color: theme.foreground; font.family: "monospace" }
                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.colors.selection || theme.foreground }
                                Label { text: qsTr("BUYING RATE"); color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
                                Label {
                                    text: backend.gold.bid !== undefined ? "R$ " + backend.gold.bid.toLocaleString(Qt.locale(), "f", 2) : "--"
                                    color: theme.foreground
                                    font.family: "monospace"
                                    font.pixelSize: 30
                                }
                                Label { text: qsTr("SELLING RATE"); color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
                                Label {
                                    text: backend.gold.ask !== undefined ? "R$ " + backend.gold.ask.toLocaleString(Qt.locale(), "f", 2) : "--"
                                    color: theme.foreground
                                    font.family: "monospace"
                                    font.pixelSize: 22
                                }
                                Item { Layout.fillHeight: true }
                                Label {
                                    text: backend.gold.time !== undefined ? qsTr("Quote updated %1").arg(backend.gold.time) : qsTr("Waiting for gold quote...")
                                    color: theme.colors.muted || theme.foreground
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                        DetailCard {
                            Layout.preferredWidth: 290
                            Layout.fillHeight: true
                            title: qsTr("GOLD PERFORMANCE")
                            symbol: "XAU"
                            name: qsTr("Gold")
                            valueLabel: qsTr("24H CHANGE")
                            value: backend.gold.change !== undefined ? (backend.gold.change >= 0 ? "+" : "") + backend.gold.change.toLocaleString(Qt.locale(), "f", 2) + "%" : "--"
                            change: backend.gold.change || 0
                            extraLabel: qsTr("DAY RANGE")
                            extraValue: backend.gold.low !== undefined ? "R$ " + backend.gold.low.toLocaleString(Qt.locale(), "f", 2) + " — R$ " + backend.gold.high.toLocaleString(Qt.locale(), "f", 2) : "--"
                            sourceText: qsTr("Data from AwesomeAPI")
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
                    text: qsTr("C crypto   D exchange   O gold   R refresh   1–8 select   ? shortcuts   Q quit")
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
            Label { text: qsTr("C   Crypto tab"); font.family: "monospace" }
            Label { text: qsTr("D   Exchange tab"); font.family: "monospace" }
            Label { text: qsTr("O   Gold tab"); font.family: "monospace" }
            Label { text: qsTr("R   Refresh prices"); font.family: "monospace" }
            Label { text: qsTr("1–8 Select an item"); font.family: "monospace" }
            Label { text: qsTr("?   Show or hide shortcuts"); font.family: "monospace" }
            Label { text: qsTr("Q   Quit"); font.family: "monospace" }
        }
    }

    component MarketList: Rectangle {
        property string title
        property var listModel
        property int selectedIndex: 0
        property string priceKey: "price"
        property int priceDecimals: 2
        property string pricePrefix: ""
        property bool showLongChanges: false
        readonly property int valueWidth: showLongChanges ? 130 : 150
        readonly property int changeWidth: showLongChanges ? 76 : 88
        color: theme.colors.lighter_background || theme.background
        radius: Math.min(6, theme.radius)
        border.color: theme.colors.selection || theme.foreground
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 0
            Label { text: title; Layout.preferredHeight: 32; color: theme.accent; font.family: "monospace"; font.bold: true }
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                Label { anchors.left: parent.left; width: 30; text: "#"; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                Label { anchors.left: parent.left; anchors.leftMargin: 30; anchors.right: valueHeader.left; text: qsTr("ASSET"); color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                Label { id: valueHeader; anchors.right: dayHeader.left; width: valueWidth; text: qsTr("VALUE (BRL)"); horizontalAlignment: Text.AlignRight; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                Label { id: dayHeader; anchors.right: monthHeader.left; width: changeWidth; text: qsTr("24H"); horizontalAlignment: Text.AlignRight; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                Label { id: monthHeader; anchors.right: sixMonthHeader.left; width: showLongChanges ? changeWidth : 0; visible: showLongChanges; text: qsTr("1M"); horizontalAlignment: Text.AlignRight; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                Label { id: sixMonthHeader; anchors.right: parent.right; width: showLongChanges ? changeWidth : 0; visible: showLongChanges; text: qsTr("6M"); horizontalAlignment: Text.AlignRight; color: theme.colors.muted || theme.foreground; font.family: "monospace" }
            }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.colors.selection || theme.foreground }
            ListView {
                id: valuesList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: listModel
                spacing: 3
                delegate: Rectangle {
                    required property int index
                    required property var modelData
                    width: valuesList.width
                    height: 48
                    radius: Math.min(4, theme.radius)
                    color: index === selectedIndex ? theme.colors.selection || theme.accent : "transparent"
                    Item {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        Label { anchors.left: parent.left; width: 30; text: String(index + 1).padStart(2, "0"); color: theme.colors.muted || theme.foreground; font.family: "monospace" }
                        ColumnLayout {
                            anchors.left: parent.left
                            anchors.leftMargin: 30
                            anchors.right: valueColumn.left
                            spacing: 0
                            Label { text: modelData.symbol; color: index === selectedIndex ? theme.accent : theme.foreground; font.family: "monospace"; font.bold: true }
                            Label { text: modelData.name; color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
                        }
                        Label {
                            id: valueColumn
                            anchors.right: dayColumn.left
                            width: valueWidth
                            text: pricePrefix + modelData[priceKey].toLocaleString(Qt.locale(), "f", priceDecimals)
                            horizontalAlignment: Text.AlignRight
                            color: theme.foreground
                            font.family: "monospace"
                        }
                        Label {
                            id: dayColumn
                            anchors.right: monthColumn.left
                            width: changeWidth
                            text: (modelData.change >= 0 ? "+" : "") + modelData.change.toLocaleString(Qt.locale(), "f", 2) + "%"
                            horizontalAlignment: Text.AlignRight
                            color: modelData.change >= 0 ? "#65d48a" : "#ff6b7a"
                            font.family: "monospace"
                        }
                        Label {
                            id: monthColumn
                            anchors.right: sixMonthColumn.left
                            width: showLongChanges ? changeWidth : 0
                            visible: showLongChanges
                            text: showLongChanges ? (modelData.change30d >= 0 ? "+" : "") + modelData.change30d.toLocaleString(Qt.locale(), "f", 2) + "%" : ""
                            horizontalAlignment: Text.AlignRight
                            color: modelData.change30d >= 0 ? "#65d48a" : "#ff6b7a"
                            font.family: "monospace"
                        }
                        Label {
                            id: sixMonthColumn
                            anchors.right: parent.right
                            width: showLongChanges ? changeWidth : 0
                            visible: showLongChanges
                            text: showLongChanges ? (modelData.change180d >= 0 ? "+" : "") + modelData.change180d.toLocaleString(Qt.locale(), "f", 2) + "%" : ""
                            horizontalAlignment: Text.AlignRight
                            color: modelData.change180d >= 0 ? "#65d48a" : "#ff6b7a"
                            font.family: "monospace"
                        }
                    }
                    MouseArea { anchors.fill: parent; onClicked: selectedIndex = index }
                }
            }
            Label {
                visible: listModel.length === 0 && !backend.loading
                Layout.alignment: Qt.AlignHCenter
                text: backend.error.length > 0 ? backend.error : qsTr("Waiting for market data...")
                color: "#ff6b7a"
                font.family: "monospace"
            }
        }
    }

    component DetailCard: Rectangle {
        property string title
        property string symbol
        property string name
        property string valueLabel
        property string value
        property real change: 0
        property string extraLabel: ""
        property string extraValue: ""
        property string sourceText
        property bool showError: false

        color: theme.colors.lighter_background || theme.background
        radius: Math.min(6, theme.radius)
        border.color: theme.colors.selection || theme.foreground
        border.width: 1
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 10
            Label { text: title; color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
            Label { text: symbol; color: theme.accent; font.family: "monospace"; font.bold: true; font.pixelSize: 32 }
            Label { text: name; color: theme.foreground; font.family: "monospace"; wrapMode: Text.Wrap }
            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: theme.colors.selection || theme.foreground }
            Label { text: valueLabel; color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
            Label {
                text: value
                color: valueLabel === qsTr("24H CHANGE") ? (change >= 0 ? "#65d48a" : "#ff6b7a") : theme.foreground
                font.family: "monospace"
                font.pixelSize: 22
                wrapMode: Text.Wrap
            }
            Label { visible: extraLabel.length > 0; text: extraLabel; color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
            Label { visible: extraValue.length > 0; text: extraValue; color: theme.foreground; font.family: "monospace"; wrapMode: Text.Wrap }
            Item { Layout.fillHeight: true }
            Label { Layout.fillWidth: true; text: showError && backend.error.length > 0 ? backend.error : sourceText; color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11; wrapMode: Text.Wrap }
            Label { text: backend.lastUpdated.length > 0 ? qsTr("Updated %1").arg(backend.lastUpdated.slice(11, 19)) : qsTr("Not updated yet"); color: theme.colors.muted || theme.foreground; font.family: "monospace"; font.pixelSize: 11 }
        }
    }
}
