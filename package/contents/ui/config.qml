/*
 * Settings page of the NASA APOD wallpaper (Plasma 5).
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import QtQuick 2.12
import QtQuick.Controls 2.12 as QQC2
import QtQuick.Layouts 1.12
import org.kde.kirigami 2.5 as Kirigami
import org.kde.kquickcontrols 2.0 as KQuickControls

import "apod.js" as Apod

ColumnLayout {
    id: page

    readonly property string domain: "plasma_wallpaper_io.github.thierrydeutsch.nasaapod"

    property int cfg_FillMode
    property alias cfg_Color: colorButton.color
    property alias cfg_UseHd: hdCheck.checked
    property int cfg_VideoMode
    property alias cfg_ShowInfo: showInfoCheck.checked
    property alias cfg_ShowExplanation: showExplanationCheck.checked
    property int cfg_InfoPosition
    property alias cfg_RefreshHours: refreshSpin.value
    property string cfg_PinnedDate
    property alias cfg_DownloadFolder: folderField.text
    property alias cfg_ApiKey: apiKeyField.text

    // Read only: what the wallpaper currently shows.
    property string cfg_CurrentDate
    property string cfg_CurrentTitle
    property string cfg_CurrentImage

    function indexOfValue(model, value) {
        for (var i = 0; i < model.length; ++i) {
            if (model[i].value === value)
                return i;
        }
        return 0;
    }

    Kirigami.FormLayout {
        Layout.fillWidth: true

        QQC2.Label {
            Kirigami.FormData.label: i18nd(page.domain, "Current picture:")
            Layout.maximumWidth: Kirigami.Units.gridUnit * 25
            wrapMode: Text.WordWrap
            text: page.cfg_CurrentTitle
                  ? page.cfg_CurrentTitle + " (" + page.cfg_CurrentDate + ")"
                  : i18nd(page.domain, "None yet")
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.ComboBox {
            id: fillModeCombo
            Kirigami.FormData.label: i18nd(page.domain, "Positioning:")
            textRole: "label"
            Layout.minimumWidth: Kirigami.Units.gridUnit * 16
            model: [
                {label: i18nd(page.domain, "Scaled and cropped"), value: Image.PreserveAspectCrop},
                {label: i18nd(page.domain, "Scaled, keep proportions"), value: Image.PreserveAspectFit},
                {label: i18nd(page.domain, "Scaled"), value: Image.Stretch},
                {label: i18nd(page.domain, "Centered"), value: Image.Pad},
                {label: i18nd(page.domain, "Tiled"), value: Image.Tile}
            ]
            currentIndex: page.indexOfValue(model, page.cfg_FillMode)
            onActivated: page.cfg_FillMode = model[index].value
        }

        KQuickControls.ColorButton {
            id: colorButton
            Kirigami.FormData.label: i18nd(page.domain, "Background color:")
            dialogTitle: i18nd(page.domain, "Select Background Color")
        }

        QQC2.CheckBox {
            id: hdCheck
            Kirigami.FormData.label: i18nd(page.domain, "Resolution:")
            text: i18nd(page.domain, "Download the high definition picture")
        }

        QQC2.ComboBox {
            id: videoCombo
            Kirigami.FormData.label: i18nd(page.domain, "When the APOD is a video:")
            textRole: "label"
            Layout.minimumWidth: Kirigami.Units.gridUnit * 16
            model: [
                {label: i18nd(page.domain, "Keep the previous picture"), value: Apod.VIDEO_KEEP_PREVIOUS},
                {label: i18nd(page.domain, "Use the video thumbnail (YouTube)"), value: Apod.VIDEO_THUMBNAIL}
            ]
            currentIndex: page.indexOfValue(model, page.cfg_VideoMode)
            onActivated: page.cfg_VideoMode = model[index].value
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.CheckBox {
            id: showInfoCheck
            Kirigami.FormData.label: i18nd(page.domain, "Caption:")
            text: i18nd(page.domain, "Show title, date and credit")
        }

        QQC2.CheckBox {
            id: showExplanationCheck
            enabled: showInfoCheck.checked
            text: i18nd(page.domain, "Also show the explanation")
        }

        QQC2.ComboBox {
            id: positionCombo
            enabled: showInfoCheck.checked
            Kirigami.FormData.label: i18nd(page.domain, "Caption position:")
            textRole: "label"
            Layout.minimumWidth: Kirigami.Units.gridUnit * 16
            model: [
                {label: i18nd(page.domain, "Top right"), value: 0},
                {label: i18nd(page.domain, "Bottom right"), value: 1},
                {label: i18nd(page.domain, "Top left"), value: 2},
                {label: i18nd(page.domain, "Bottom left"), value: 3}
            ]
            currentIndex: page.indexOfValue(model, page.cfg_InfoPosition)
            onActivated: page.cfg_InfoPosition = model[index].value
        }

        Item { Kirigami.FormData.isSection: true }

        QQC2.SpinBox {
            id: refreshSpin
            Kirigami.FormData.label: i18nd(page.domain, "Check for a new picture every:")
            from: 1
            to: 24
            textFromValue: function (value) { return i18ndp(page.domain, "%1 hour", "%1 hours", value); }
            valueFromText: function (text) { return parseInt(text) || 1; }
        }

        QQC2.TextField {
            id: dateField
            Kirigami.FormData.label: i18nd(page.domain, "Show the APOD of:")
            placeholderText: i18nd(page.domain, "today (or YYYY-MM-DD)")
            text: page.cfg_PinnedDate
            validator: RegExpValidator { regExp: /^\d{0,4}(-\d{0,2}(-\d{0,2})?)?$/ }
            color: Apod.isValidDate(text) ? Kirigami.Theme.textColor : Kirigami.Theme.negativeTextColor
            onTextEdited: {
                if (Apod.isValidDate(text))
                    page.cfg_PinnedDate = text;
            }
        }

        QQC2.TextField {
            id: folderField
            Kirigami.FormData.label: i18nd(page.domain, "Download folder:")
            Layout.fillWidth: true
            placeholderText: "~/.cache/nasa-apod"
        }

        QQC2.TextField {
            id: apiKeyField
            Kirigami.FormData.label: i18nd(page.domain, "api.nasa.gov key (fallback):")
            Layout.fillWidth: true
            placeholderText: "DEMO_KEY"
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 25
            wrapMode: Text.WordWrap
            font: Kirigami.Theme.smallFont
            text: i18nd(page.domain, "The picture comes from science.nasa.gov. api.nasa.gov is only used if that fails; a free personal key from api.nasa.gov avoids the strict limits of DEMO_KEY.")
        }
    }

    Item { Layout.fillHeight: true }
}
