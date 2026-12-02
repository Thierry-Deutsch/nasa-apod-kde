.pragma library

/*
 * Pure helper functions for the NASA APOD wallpaper.
 * No QML/Plasma dependency so they can be unit tested with Node.js
 * (see tests/test_apod.js).
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

// Primary source: the WordPress endpoint now used by apod.nasa.gov / science.nasa.gov
// (same source as the GNOME extension "NASA APOD" since version 45.1).
var SCIENCE_URL = "https://science.nasa.gov/wp-json/wp/v2/apod-basic";
// Fallback source: the historical api.nasa.gov endpoint (needs an API key, DEMO_KEY works
// with a low rate limit).
var API_URL = "https://api.nasa.gov/planetary/apod";

var VIDEO_KEEP_PREVIOUS = 0;
var VIDEO_THUMBNAIL = 1;

/** Converts an HTML fragment to plain text. */
function stripHtml(html) {
    if (html === undefined || html === null)
        return "";
    return String(html)
        .replace(/<br\s*\/?>/gi, "\n")
        .replace(/<\/p>\s*<p[^>]*>/gi, "\n\n")
        .replace(/<[^>]*>/g, "")
        .replace(/&#(x[0-9a-f]+|\d+);/gi, function (_, code) {
            var n = code.charAt(0).toLowerCase() === "x" ? parseInt(code.slice(1), 16) : parseInt(code, 10);
            return isNaN(n) ? "" : String.fromCodePoint(n);
        })
        .replace(/&quot;/g, "\"")
        .replace(/&apos;/g, "'")
        .replace(/&nbsp;/g, " ")
        .replace(/&lt;/g, "<")
        .replace(/&gt;/g, ">")
        .replace(/&amp;/g, "&")
        .replace(/[ \t]+/g, " ")
        .replace(/ *\n */g, "\n")
        .trim();
}

/** "2026-12-02" -> "261202" */
function shortDate(isoDate) {
    return String(isoDate).replace(/-/g, "").slice(2);
}

/** Returns true for a valid "YYYY-MM-DD" string (empty string = today, also valid). */
function isValidDate(isoDate) {
    if (!isoDate)
        return true;
    var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(isoDate);
    if (!m)
        return false;
    var d = new Date(Date.UTC(+m[1], +m[2] - 1, +m[3]));
    return d.getUTCFullYear() === +m[1] && d.getUTCMonth() === +m[2] - 1 && d.getUTCDate() === +m[3];
}

function scienceUrl(pinnedDate) {
    if (pinnedDate)
        return SCIENCE_URL + "/" + shortDate(pinnedDate);
    // Without an explicit order the endpoint does NOT return the newest entry first.
    return SCIENCE_URL + "?per_page=1&orderby=date&order=desc";
}

function apiUrl(apiKey, pinnedDate) {
    var url = API_URL + "?thumbs=true&api_key=" + encodeURIComponent(apiKey || "DEMO_KEY");
    if (pinnedDate)
        url += "&date=" + encodeURIComponent(pinnedDate);
    return url;
}

/** Web page of an APOD entry (falls back to today's APOD page). */
function pageUrl(page) {
    if (page && /^https:\/\/[^\s]+$/.test(page))
        return page;
    return "https://science.nasa.gov/apod/";
}

/**
 * Shell command that opens `url` in the web browser without going through KIO
 * (KIO first downloads the page to guess its type, and science.nasa.gov may answer
 * it with an error: "file or folder does not exist"). Falls back to xdg-open.
 */
function openBrowserCommand(url) {
    var u = shellQuote(url);
    return "for b in \"$BROWSER\" x-www-browser sensible-browser firefox chromium chromium-browser google-chrome brave-browser falkon konqueror; do "
        + "if [ -n \"$b\" ] && command -v \"$b\" >/dev/null 2>&1; then setsid \"$b\" " + u + " >/dev/null 2>&1 & exit 0; fi; "
        + "done; setsid xdg-open " + u + " >/dev/null 2>&1 & exit 0";
}

function firstEntry(response) {
    var entry = typeof response === "string" ? JSON.parse(response) : response;
    if (Array.isArray(entry))
        entry = entry[0];
    if (!entry || typeof entry !== "object")
        throw new Error("Empty APOD response");
    return entry;
}

/**
 * Normalizes a response of science.nasa.gov/wp-json/wp/v2/apod-basic
 * to {date, title, explanation, copyright, media_type, url, hdurl, thumbnail_url}.
 */
function normalizeScience(response) {
    var e = firstEntry(response);
    var title = e.title;
    if (title && typeof title === "object") // plain WordPress shape {rendered: "..."}
        title = title.rendered;
    var out = {
        page: e.permalink || (/\/image-article\//.test(e.url || "") ? e.url : ""),
        date: String(e.date || "").slice(0, 10),
        title: stripHtml(title),
        explanation: stripHtml(e.explanation).replace(/^Explanation:\s*/, "")
            .replace(/\s*Tomorrow's picture:[\s\S]*$/, ""),
        copyright: stripHtml(e.copyright || e.credit || ""),
        media_type: e.media_type || "",
        url: e.url || "",
        hdurl: e.hdurl || "",
        thumbnail_url: e.thumbnail_url || ""
    };
    if (out.media_type === "image" && out.hdurl) {
        var base = out.hdurl.split("?")[0];
        out.hdurl = base;
        out.url = base + "?w=960";
    } else if (out.media_type === "video") {
        var embed = /https:\/\/www\.youtube(?:-nocookie)?\.com\/embed\/[A-Za-z0-9_-]+/.exec(e.basic_html || "");
        if (embed)
            out.url = embed[0];
    }
    if (!out.media_type && out.url && /\.(jpe?g|png|gif|webp)(\?|$)/i.test(out.url))
        out.media_type = "image";
    return out;
}

/** Normalizes a response of api.nasa.gov/planetary/apod to the same shape. */
function normalizeApi(response) {
    var e = firstEntry(response);
    if (e.code && e.msg)
        throw new Error(e.msg);
    if (e.error && e.error.message)
        throw new Error(e.error.message);
    return {
        page: "",
        date: String(e.date || ""),
        title: stripHtml(e.title),
        explanation: stripHtml(e.explanation),
        copyright: stripHtml(e.copyright || ""),
        media_type: e.media_type || "",
        url: e.url || "",
        hdurl: e.hdurl || "",
        thumbnail_url: e.thumbnail_url || ""
    };
}

/** Extracts a YouTube video id from an embed/watch/short URL, or "". */
function youtubeId(url) {
    var m = /(?:youtube(?:-nocookie)?\.com\/(?:embed\/|watch\?(?:.*&)?v=|shorts\/)|youtu\.be\/)([A-Za-z0-9_-]{6,})/.exec(url || "");
    return m ? m[1] : "";
}

/**
 * Chooses the image to download for an entry.
 * Returns {url, isThumbnail} or null when nothing can be shown (video kept as is,
 * unsupported media type...).
 */
function selectImage(entry, useHd, videoMode) {
    if (entry.media_type === "image") {
        var url = (useHd && entry.hdurl) ? entry.hdurl : (entry.url || entry.hdurl);
        return url ? {url: url, isThumbnail: false} : null;
    }
    if (entry.media_type === "video" && videoMode === VIDEO_THUMBNAIL) {
        var id = youtubeId(entry.url);
        if (id)
            return {url: "https://i.ytimg.com/vi/" + id + (useHd ? "/maxresdefault.jpg" : "/hqdefault.jpg"), isThumbnail: true};
        if (entry.thumbnail_url)
            return {url: entry.thumbnail_url, isThumbnail: true};
        // Some "videos" (self-hosted animations) come with a still image.
        if (entry.hdurl && !/youtube|vimeo/i.test(entry.hdurl))
            return {url: entry.hdurl.split("?")[0], isThumbnail: true};
    }
    return null;
}

/** File name used in the download folder: "YYYY-MM-DD-Title.ext". */
function fileName(entry, url) {
    var path = String(url).split("?")[0];
    var ext = /\.([A-Za-z0-9]{2,5})$/.exec(path);
    ext = ext ? ext[1].toLowerCase() : "jpg";
    var title = String(entry.title || "apod")
        .replace(/[\/\\:*?"<>|#%\n\r\t]/g, "_")
        .replace(/^\.+/, "")
        .trim()
        .slice(0, 120);
    return (entry.date || "unknown-date") + "-" + (title || "apod") + "." + ext;
}

/**
 * Shell command that prints the body of `url` on stdout (curl, or wget).
 * Used instead of XMLHttpRequest because Plasma routes QML network requests
 * through KIO, which science.nasa.gov does not answer like a normal client.
 * `tag` makes the command unique (the data engine keys sources by command).
 */
function fetchCommand(url, tag) {
    var u = shellQuote(String(url).replace(/ /g, "%20"));
    return "if command -v curl >/dev/null 2>&1; then "
        + "curl -fsSL --retry 2 --connect-timeout 20 --max-time 90 -H 'Accept: application/json' " + u + "; "
        + "else wget -q -T 60 -O - " + u + "; fi # " + (tag || 0);
}

/** Quotes a string for a POSIX shell. */
function shellQuote(s) {
    return "'" + String(s).replace(/'/g, "'\\''") + "'";
}

/** Shell expression for the download folder ("" = $XDG_CACHE_HOME/nasa-apod). */
function folderExpression(folder) {
    folder = String(folder || "").trim().replace(/^file:\/\//, "");
    if (!folder)
        return "\"${XDG_CACHE_HOME:-$HOME/.cache}/nasa-apod\"";
    if (folder === "~")
        return "\"$HOME\"";
    if (folder.indexOf("~/") === 0)
        return "\"$HOME\"/" + shellQuote(folder.slice(2));
    return shellQuote(folder);
}

/**
 * Shell command that downloads `url` as `name` in `folder` (unless already there)
 * and prints the absolute path of the file on stdout.
 * Uses curl, or wget when curl is missing.
 */
function downloadCommand(url, folder, name) {
    var u = shellQuote(String(url).replace(/ /g, "%20"));
    return "d=" + folderExpression(folder) + "; "
        + "f=\"$d\"/" + shellQuote(name) + "; "
        + "mkdir -p \"$d\" || exit 2; "
        + "if [ ! -s \"$f\" ]; then "
        +   "if command -v curl >/dev/null 2>&1; then "
        +     "curl -fsSL --retry 2 --connect-timeout 20 --max-time 300 -o \"$f.part\" " + u + "; "
        +   "else "
        +     "wget -q -T 60 -O \"$f.part\" " + u + "; "
        +   "fi && [ -s \"$f.part\" ] && mv -f \"$f.part\" \"$f\" || { rm -f \"$f.part\"; exit 3; }; "
        + "fi; "
        + "printf '%s' \"$f\"";
}
