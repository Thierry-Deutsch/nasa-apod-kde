// Unit tests for package/contents/ui/apod.js.  Run with: node --test tests/
"use strict";
const test = require("node:test");
const assert = require("node:assert");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const vm = require("node:vm");
const { execFileSync } = require("node:child_process");

// Load the QML JavaScript library (minus its ".pragma library" line).
const src = fs.readFileSync(path.join(__dirname, "../package/contents/ui/apod.js"), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const Apod = {};
vm.runInNewContext(src, Apod);

test("stripHtml", () => {
    assert.strictEqual(Apod.stripHtml("<b>M31</b> &amp; friends&#39;<br>line &#x263A;"), "M31 & friends'\nline ☺");
    assert.strictEqual(Apod.stripHtml(undefined), "");
});

test("isValidDate", () => {
    assert.ok(Apod.isValidDate(""));
    assert.ok(Apod.isValidDate("2024-02-29"));
    assert.ok(!Apod.isValidDate("2023-02-29"));
    assert.ok(!Apod.isValidDate("2024-2-1"));
});

test("urls", () => {
    assert.strictEqual(Apod.scienceUrl(""), "https://science.nasa.gov/wp-json/wp/v2/apod-basic?per_page=1&orderby=date&order=desc");
    assert.strictEqual(Apod.scienceUrl("2026-12-02"), "https://science.nasa.gov/wp-json/wp/v2/apod-basic/261202");
    assert.strictEqual(Apod.apiUrl("", "2026-12-02"), "https://api.nasa.gov/planetary/apod?thumbs=true&api_key=DEMO_KEY&date=2026-12-02");
    assert.strictEqual(Apod.pageUrl("https://science.nasa.gov/image-article/apod-2026-december-2-x/"), "https://science.nasa.gov/image-article/apod-2026-december-2-x/");
    assert.strictEqual(Apod.pageUrl(""), "https://science.nasa.gov/apod/");
});

test("normalizeScience: image", () => {
    const e = Apod.normalizeScience([{
        date: "2026-12-02T00:00:00", title: "The <i>Horsehead</i> Nebula",
        explanation: "<p>Explanation: A dark nebula.</p>", credit: "Jane &amp; John",
        media_type: "image", url: "https://x/img.jpg", hdurl: "https://x/img_big.jpg?foo=1",
    }]);
    assert.strictEqual(e.date, "2026-12-02");
    assert.strictEqual(e.title, "The Horsehead Nebula");
    assert.strictEqual(e.explanation, "A dark nebula.");
    assert.strictEqual(e.copyright, "Jane & John");
    assert.strictEqual(e.hdurl, "https://x/img_big.jpg");
    assert.strictEqual(e.url, "https://x/img_big.jpg?w=960");
});

test("normalizeScience: real response shape (2026-12-02)", () => {
    const e = Apod.normalizeScience({
        date: "2026-12-02", post_id: 1, title: "The Curious Case of Abell 35",
        permalink: "https://science.nasa.gov/image-article/apod-2026-december-2-the-curious-case-of-abell-35/",
        media_type: "image", explanation: "<strong>Explanation:</strong> A nebula.<br><br><strong>Tomorrow's picture: </strong>x<br>",
        credit: '<a href="http://x/">Someone</a>', copyright: '<a href="http://x/">Someone</a>',
        url: "https://science.nasa.gov/image-article/apod-2026-december-2-the-curious-case-of-abell-35/",
        hdurl: "https://assets.science.nasa.gov/dynamicimage/assets/science/cds/apod/apod/2026/december/Abell35.jpg?w=5733&h=4325&fit=clip",
    });
    assert.strictEqual(e.page, "https://science.nasa.gov/image-article/apod-2026-december-2-the-curious-case-of-abell-35/");
    assert.strictEqual(e.explanation, "A nebula.");
    assert.strictEqual(e.copyright, "Someone");
    assert.strictEqual(Apod.selectImage(e, true, 0).url, "https://assets.science.nasa.gov/dynamicimage/assets/science/cds/apod/apod/2026/december/Abell35.jpg");
    assert.strictEqual(Apod.selectImage(e, false, 0).url, "https://assets.science.nasa.gov/dynamicimage/assets/science/cds/apod/apod/2026/december/Abell35.jpg?w=960");
    assert.strictEqual(Apod.fileName(e, Apod.selectImage(e, true, 0).url), "2026-12-02-The Curious Case of Abell 35.jpg");
    // Self-hosted mp4 video, no YouTube: nothing to show, even in thumbnail mode.
    const v = Apod.normalizeScience({ date: "2026-10-16", media_type: "video", hdurl: "",
        url: "https://science.nasa.gov/image-article/apod-2026-october-16-chasing/",
        basic_html: '<video><source src="https://assets.science.nasa.gov/content/dam/x.mp4" type="video/mp4"></video> <a href="https://www.youtube.com/user/eric72holland">credit</a>' });
    assert.strictEqual(Apod.selectImage(v, true, Apod.VIDEO_THUMBNAIL), null);
    assert.strictEqual(v.page, "https://science.nasa.gov/image-article/apod-2026-october-16-chasing/");
});

test("fetchCommand prints the body", () => {
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "apod-"));
    const f = path.join(tmp, "a.json");
    fs.writeFileSync(f, '[{"date":"2026-12-02"}]');
    const out = execFileSync("sh", ["-c", Apod.fetchCommand("file://" + f, "1-2")], { encoding: "utf8" });
    assert.deepStrictEqual(JSON.parse(out), [{ date: "2026-12-02" }]);
    assert.throws(() => execFileSync("sh", ["-c", Apod.fetchCommand("file://" + tmp + "/missing", 3)], { stdio: "pipe" }));
    fs.rmSync(tmp, { recursive: true });
});

test("openBrowserCommand quotes the URL", () => {
    const c = Apod.openBrowserCommand("https://x/a'b");
    assert.ok(c.includes("'https://x/a'\\''b'"));
});

test("normalizeScience: video", () => {
    const e = Apod.normalizeScience({
        date: "2026-12-01", title: "A video", media_type: "video",
        basic_html: '<iframe src="https://www.youtube.com/embed/abcDEF123_-?rel=0"></iframe>',
    });
    assert.strictEqual(e.url, "https://www.youtube.com/embed/abcDEF123_-");
    assert.strictEqual(Apod.selectImage(e, true, Apod.VIDEO_KEEP_PREVIOUS), null);
    assert.deepStrictEqual(JSON.parse(JSON.stringify(Apod.selectImage(e, true, Apod.VIDEO_THUMBNAIL))),
        { url: "https://i.ytimg.com/vi/abcDEF123_-/maxresdefault.jpg", isThumbnail: true });
    assert.strictEqual(Apod.selectImage(e, false, Apod.VIDEO_THUMBNAIL).url, "https://i.ytimg.com/vi/abcDEF123_-/hqdefault.jpg");
});

test("normalizeApi + selectImage", () => {
    const e = Apod.normalizeApi({
        date: "2026-12-02", title: "T", explanation: "E", media_type: "image",
        url: "https://apod.nasa.gov/apod/image/2612/a_small.jpg", hdurl: "https://apod.nasa.gov/apod/image/2612/a.jpg",
    });
    assert.strictEqual(Apod.selectImage(e, true, 0).url, "https://apod.nasa.gov/apod/image/2612/a.jpg");
    assert.strictEqual(Apod.selectImage(e, false, 0).url, "https://apod.nasa.gov/apod/image/2612/a_small.jpg");
    const v = Apod.normalizeApi({ date: "2026-12-03", media_type: "video", url: "https://vimeo.com/1", thumbnail_url: "https://t/v.jpg" });
    assert.strictEqual(Apod.selectImage(v, true, Apod.VIDEO_THUMBNAIL).url, "https://t/v.jpg");
    assert.throws(() => Apod.normalizeApi({ code: 400, msg: "Date must be between Jun 16, 1995 and today" }), /Date must/);
    assert.strictEqual(Apod.selectImage({ media_type: "other" }, true, 1), null);
});

test("fileName", () => {
    assert.strictEqual(Apod.fileName({ date: "2026-12-02", title: "M31: what? #1 / 100%" }, "https://x/a.JPG?w=960"),
        "2026-12-02-M31_ what_ _1 _ 100_.jpg");
    assert.strictEqual(Apod.fileName({ date: "2026-12-02", title: "x" }, "https://x/noext"), "2026-12-02-x.jpg");
});

test("downloadCommand really downloads with curl and is idempotent", () => {
    const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "apod-"));
    const srcFile = path.join(tmp, "source image.jpg");
    fs.writeFileSync(srcFile, "fake-jpeg");
    const folder = path.join(tmp, "it's here");
    const name = Apod.fileName({ date: "2026-12-02", title: "Quote ' and $HOME `x`" }, srcFile);
    const url = "file://" + srcFile;
    const out = execFileSync("sh", ["-c", Apod.downloadCommand(url, folder, name)], { encoding: "utf8" });
    assert.strictEqual(out, path.join(folder, name));
    assert.strictEqual(fs.readFileSync(out, "utf8"), "fake-jpeg");
    // Second call: file already there, no download.
    fs.unlinkSync(srcFile);
    const out2 = execFileSync("sh", ["-c", Apod.downloadCommand(url, folder, name)], { encoding: "utf8" });
    assert.strictEqual(out2, out);
    // Failure: non-zero exit code, no partial file left.
    assert.throws(() => execFileSync("sh", ["-c", Apod.downloadCommand(url, folder, "other.jpg")], { stdio: "pipe" }));
    assert.deepStrictEqual(fs.readdirSync(folder), [name]);
    fs.rmSync(tmp, { recursive: true });
});

test("folderExpression: default and ~", () => {
    const env = { ...process.env, HOME: "/home/test", XDG_CACHE_HOME: "" };
    const show = (f) => execFileSync("sh", ["-c", "printf '%s' " + Apod.folderExpression(f)], { encoding: "utf8", env });
    assert.strictEqual(show(""), "/home/test/.cache/nasa-apod");
    assert.strictEqual(show("~/Images/APOD"), "/home/test/Images/APOD");
    assert.strictEqual(show("/data/a b"), "/data/a b");
});
