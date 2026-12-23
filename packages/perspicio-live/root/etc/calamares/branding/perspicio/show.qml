// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Perspicio OS
//
// Exibido durante a cópia dos arquivos. Imagens do Perspicio Branding, sem alteração.
import QtQuick

Rectangle {
    id: show
    color: "#06132E"
    clip: true

    readonly property bool portuguese: Qt.locale().name.startsWith("pt")
    readonly property bool spanish: Qt.locale().name.startsWith("es")
    readonly property var texts: portuguese ? [
        "Seus dados são seus. Nenhuma conta é exigida e nada é enviado sem você pedir.",
        "A PStore reúne aplicativos do sistema e do Flathub em um só lugar.",
        "O PConfig cuida das configurações e das atualizações de segurança."
    ] : spanish ? [
        "Tus datos son tuyos. No se exige ninguna cuenta y nada se envía sin que lo pidas.",
        "PStore reúne las aplicaciones del sistema y de Flathub en un solo lugar.",
        "PConfig se encarga de los ajustes y de las actualizaciones de seguridad."
    ] : [
        "Your data is yours. No account is required and nothing is sent unless you ask.",
        "PStore brings system and Flathub apps together in one place.",
        "PConfig takes care of settings and security updates."
    ]
    property int current: 0

    function onActivate() { current = 0; timer.start() }
    function onLeave() { timer.stop() }

    Image {
        anchors.fill: parent
        source: "wallpaper.png"
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 1280
        asynchronous: true
    }
    Rectangle { anchors.fill: parent; color: "#06132E"; opacity: 0.55 }     // contraste para o texto
    Image {
        id: logo
        source: "logo-horizontal.svg"
        width: Math.min(parent.width * 0.5, 360)
        fillMode: Image.PreserveAspectFit
        sourceSize.width: 720
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.verticalCenter; bottomMargin: 12 }
    }
    Text {
        text: show.texts[show.current]
        color: "#F5F9FF"
        font.pixelSize: 17
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
        width: Math.min(parent.width - 80, 520)
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.verticalCenter; topMargin: 20 }
    }
    Timer {
        id: timer
        interval: 8000
        repeat: true
        onTriggered: show.current = (show.current + 1) % show.texts.length
    }
}
