/*
 * NASA APOD wallpaper for KDE Plasma 5.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

import QtQuick 2.12
import QtQuick.Window 2.12
import QtQuick.Layouts 1.12
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3

import "apod.js" as Apod

Item {
    id: root

    readonly property string domain: "plasma_wallpaper_io.github.thierrydeutsch.nasaapod"
    readonly property var cfg: wallpaper.configuration

    // What is currently displayed (restored from the configuration at startup).
    property string imageSource: ""
    property string infoDate: ""
    property string infoTitle: ""
    property string infoExplanation: ""
    property string infoCopyright: ""
    property string remoteUrl: ""
    property string infoPage: ""
    // Set when the APOD of the requested day could not be displayed (video...).
    property string notice: ""
    property bool busy: false

    readonly property int retryDelayMs: 10 * 60 * 1000

    // ------------------------------------------------------------------ display

    Rectangle {
        anchors.fill: parent
        color: root.cfg.Color
    }

    Image {
        id: previousImage
        anchors.fill: parent
        asynchronous: true
        cache: false
        fillMode: root.cfg.FillMode
        sourceSize: currentImage.sourceSize
    }

    Image {
        id: currentImage
        anchors.fill: parent
        asynchronous: true
        cache: false
        fillMode: root.cfg.FillMode
        // Decode at screen resolution, except for tiling/centering where the
        // natural size of the picture matters.
        sourceSize: (root.cfg.FillMode === Image.PreserveAspectCrop
                     || root.cfg.FillMode === Image.PreserveAspectFit
                     || root.cfg.FillMode === Image.Stretch)
                    ? Qt.size(Math.round(root.width * Screen.devicePixelRatio),
                              Math.round(root.height * Screen.devicePixelRatio))
                    : undefined

        onStatusChanged: {
            if (status === Image.Ready) {
                fadeIn.restart();
            } else if (status === Image.Error) {
                console.warn("nasa-apod: cannot load", source);
                opacity = 1;
                previousImage.source = "";
            }
        }

        NumberAnimation {
            id: fadeIn
            target: currentImage
            property: "opacity"
            from: 0
            to: 1
            duration: 1000
            easing.type: Easing.InOutQuad
            onFinished: previousImage.source = ""
        }
    }

    function showImage(source) {
        if (!source || String(currentImage.source) === source)
            return;
        if (currentImage.status === Image.Ready && String(currentImage.source) !== "") {
            previousImage.source = currentImage.source;
            currentImage.opacity = 0;
        }
        currentImage.source = source;
    }

    // Small caption with the title / date / credit of the picture.
    Rectangle {
        id: infoBox
        visible: root.cfg.ShowInfo && (root.infoTitle !== "" || root.notice !== "")
        readonly property int margin: PlasmaCore.Units.gridUnit * 3
        readonly property bool onRight: root.cfg.InfoPosition === 0 || root.cfg.InfoPosition === 1
        readonly property bool onTop: root.cfg.InfoPosition === 0 || root.cfg.InfoPosition === 2

        anchors {
            top: onTop ? parent.top : undefined
            bottom: onTop ? undefined : parent.bottom
            right: onRight ? parent.right : undefined
            left: onRight ? undefined : parent.left
            margins: margin
        }
        width: Math.min(infoColumn.implicitWidth, PlasmaCore.Units.gridUnit * 28) + PlasmaCore.Units.largeSpacing * 2
        height: infoColumn.implicitHeight + PlasmaCore.Units.largeSpacing * 2
        radius: PlasmaCore.Units.smallSpacing * 2
        color: Qt.rgba(0, 0, 0, 0.55)

        ColumnLayout {
            id: infoColumn
            anchors.fill: parent
            anchors.margins: PlasmaCore.Units.largeSpacing
            spacing: PlasmaCore.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                Layout.maximumWidth: PlasmaCore.Units.gridUnit * 28
                visible: root.notice !== ""
                text: root.notice
                color: "#ffd479"
                wrapMode: Text.WordWrap
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                Layout.maximumWidth: PlasmaCore.Units.gridUnit * 28
                visible: root.infoTitle !== ""
                text: root.infoTitle
                color: "white"
                font.bold: true
                font.pointSize: PlasmaCore.Theme.defaultFont.pointSize * 1.2
                wrapMode: Text.WordWrap
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                Layout.maximumWidth: PlasmaCore.Units.gridUnit * 28
                visible: text !== ""
                text: {
                    var parts = [];
                    if (root.infoDate)
                        parts.push(root.infoDate);
                    if (root.infoCopyright)
                        parts.push("© " + root.infoCopyright);
                    return parts.join(" · ");
                }
                color: "#dddddd"
                wrapMode: Text.WordWrap
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                Layout.maximumWidth: PlasmaCore.Units.gridUnit * 28
                visible: root.cfg.ShowExplanation && root.infoExplanation !== ""
                text: root.infoExplanation
                color: "#eeeeee"
                wrapMode: Text.WordWrap
                maximumLineCount: 12
                elide: Text.ElideRight
            }
        }
    }

    // ------------------------------------------------------------------ logic

    // Runs shell commands (used to download the pictures with curl/wget).
    PlasmaCore.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        property var callbacks: ({})

        function run(cmd, callback) {
            callbacks[cmd] = callback;
            connectSource(cmd);
        }

        onNewData: {
            var cb = callbacks[sourceName];
            delete callbacks[sourceName];
            disconnectSource(sourceName);
            if (cb)
                cb(data["exit code"], data["stdout"], data["stderr"]);
        }
    }

    Timer {
        id: refreshTimer
        repeat: false
        onTriggered: root.refresh(false)
    }

    // Each refresh gets a number; answers of an older refresh are ignored.
    property int generation: 0
    property double busySince: 0
    property bool started: false

    function scheduleNext(ms) {
        refreshTimer.interval = ms;
        refreshTimer.restart();
    }

    function regularDelay() {
        return Math.max(1, root.cfg.RefreshHours) * 3600 * 1000;
    }

    function fetchJson(url, gen, onSuccess, onFailure) {
        if (!executable.valid) {
            fetchJsonXhr(url, gen, onSuccess, onFailure);
            return;
        }
        executable.run(Apod.fetchCommand(url, gen + "-" + Date.now()), function (exitCode, stdout, stderr) {
            if (gen !== root.generation)
                return;
            if (exitCode !== 0) {
                onFailure("exit code " + exitCode + " " + String(stderr || "").trim());
                return;
            }
            var json;
            try {
                json = JSON.parse(stdout);
            } catch (e) {
                onFailure("invalid JSON: " + e);
                return;
            }
            onSuccess(json);
        });
    }

    // Fallback when the "executable" data engine is missing (goes through KIO).
    function fetchJsonXhr(url, gen, onSuccess, onFailure) {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE || gen !== root.generation)
                return;
            if (xhr.status === 200) {
                var json;
                try {
                    json = JSON.parse(xhr.responseText);
                } catch (e) {
                    onFailure("invalid JSON: " + e);
                    return;
                }
                onSuccess(json);
            } else {
                onFailure("HTTP " + xhr.status);
            }
        };
        xhr.open("GET", url);
        xhr.setRequestHeader("Accept", "application/json");
        xhr.send();
    }

    function refresh(force) {
        // A request that hangs for more than 5 minutes does not block the next ones.
        if (busy && !force && Date.now() - busySince < 5 * 60 * 1000)
            return;
        refreshTimer.stop();
        var gen = ++generation;
        busy = true;
        busySince = Date.now();

        var pinned = String(root.cfg.PinnedDate || "").trim();
        if (!Apod.isValidDate(pinned)) {
            console.warn("nasa-apod: ignoring invalid date", pinned);
            pinned = "";
        }

        fetchJson(Apod.scienceUrl(pinned), gen, function (json) {
            handleEntry(Apod.normalizeScience, json, gen);
        }, function (err) {
            console.warn("nasa-apod: science.nasa.gov failed (" + err + "), trying api.nasa.gov");
            fetchJson(Apod.apiUrl(root.cfg.ApiKey, pinned), gen, function (json) {
                handleEntry(Apod.normalizeApi, json, gen);
            }, function (err2) {
                console.warn("nasa-apod: api.nasa.gov failed (" + err2 + ")");
                fail(i18nd(domain, "Cannot reach NASA APOD, retrying in 10 minutes."));
            });
        });
    }

    function fail(message) {
        busy = false;
        // Keep the current picture; only report the problem when nothing is displayed.
        if (imageSource === "")
            notice = message;
        scheduleNext(retryDelayMs);
    }

    function handleEntry(normalize, json, gen) {
        var entry;
        try {
            entry = normalize(json);
        } catch (e) {
            fail(i18nd(domain, "Unexpected answer from NASA APOD: %1", String(e)));
            return;
        }

        var choice = Apod.selectImage(entry, root.cfg.UseHd, root.cfg.VideoMode);
        if (!choice) {
            busy = false;
            if (entry.page)
                infoPage = entry.page; // "Open APOD web page" shows the video
            if (entry.media_type === "video")
                notice = i18nd(domain, "The APOD of %1 is a video: %2", entry.date, entry.title);
            else
                notice = i18nd(domain, "The APOD of %1 cannot be used as a wallpaper (%2).", entry.date, entry.media_type || "?");
            // Keep showing the previous picture and its caption.
            scheduleNext(regularDelay());
            return;
        }

        if (!executable.valid) {
            // No "executable" data engine (plasma-workspace): cannot store the
            // picture, display it straight from NASA.
            console.warn("nasa-apod: executable data engine unavailable, picture not cached");
            busy = false;
            apply(entry, choice, choice.url);
            scheduleNext(regularDelay());
            return;
        }

        var name = Apod.fileName(entry, choice.url);
        executable.run(Apod.downloadCommand(choice.url, root.cfg.DownloadFolder, name),
                       function (exitCode, stdout, stderr) {
            if (gen !== root.generation)
                return;
            busy = false;
            var path = String(stdout || "").trim();
            if (exitCode === 0 && path !== "") {
                apply(entry, choice, "file://" + path);
                scheduleNext(regularDelay());
            } else {
                console.warn("nasa-apod: download failed", exitCode, stderr);
                // Display the remote picture directly, and try to store it again later.
                apply(entry, choice, choice.url);
                scheduleNext(retryDelayMs);
            }
        });
    }

    function apply(entry, choice, source) {
        notice = choice.isThumbnail ? i18nd(domain, "Today's APOD is a video, showing its thumbnail.") : "";
        infoDate = entry.date;
        infoTitle = entry.title;
        infoExplanation = entry.explanation;
        infoCopyright = entry.copyright;
        remoteUrl = choice.url;
        infoPage = entry.page || "";
        imageSource = source;
        showImage(source);

        // Remember it, so that the picture is shown immediately at next login,
        // even without network.
        cfg.CurrentImage = source;
        cfg.CurrentDate = entry.date;
        cfg.CurrentTitle = entry.title;
        cfg.CurrentExplanation = entry.explanation;
        cfg.CurrentCopyright = entry.copyright;
        cfg.CurrentRemoteUrl = choice.url;
        cfg.CurrentPage = infoPage;
    }

    // ------------------------------------------------------------------ context menu

    function action_refresh() {
        refresh(true);
    }

    function action_openPage() {
        var url = Apod.pageUrl(infoPage);
        if (executable.valid)
            executable.run(Apod.openBrowserCommand(url), function () {});
        else
            Qt.openUrlExternally(url);
    }

    function action_openImage() {
        if (imageSource !== "")
            Qt.openUrlExternally(imageSource);
    }

    function action_openFolder() {
        if (imageSource.indexOf("file://") === 0)
            Qt.openUrlExternally(imageSource.substring(0, imageSource.lastIndexOf("/")));
    }

    // ------------------------------------------------------------------ startup

    // Settings that change which picture is downloaded: refresh when they change.
    readonly property string fetchSettings: [cfg.UseHd, cfg.VideoMode, cfg.PinnedDate,
                                             cfg.DownloadFolder, cfg.ApiKey].join("|")
    onFetchSettingsChanged: {
        if (started)
            scheduleNext(500); // coalesce several changes applied at once
    }

    readonly property int refreshHours: cfg.RefreshHours
    onRefreshHoursChanged: {
        if (started && !busy)
            scheduleNext(regularDelay());
    }

    Component.onCompleted: {
        wallpaper.setAction("refresh", i18nd(domain, "Refresh NASA picture of the day"), "view-refresh");
        wallpaper.setAction("openPage", i18nd(domain, "Open APOD web page"), "internet-web-browser");
        wallpaper.setAction("openImage", i18nd(domain, "Open wallpaper image"), "document-open");
        wallpaper.setAction("openFolder", i18nd(domain, "Open download folder"), "folder-open");

        imageSource = cfg.CurrentImage || "";
        infoDate = cfg.CurrentDate || "";
        infoTitle = cfg.CurrentTitle || "";
        infoExplanation = cfg.CurrentExplanation || "";
        infoCopyright = cfg.CurrentCopyright || "";
        remoteUrl = cfg.CurrentRemoteUrl || "";
        infoPage = cfg.CurrentPage || "";
        if (imageSource !== "")
            currentImage.source = imageSource;

        started = true;
        // Let the session settle (network...) before the first request.
        scheduleNext(3000);
    }
}
