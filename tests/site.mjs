import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import {mkdtempSync, readFileSync, rmSync} from "node:fs";
import {tmpdir} from "node:os";
import {join, resolve} from "node:path";
import {runInNewContext} from "node:vm";

const tool = resolve("build", process.platform === "win32" ? "ddoc-site.exe" : "ddoc-site");
const example = resolve("examples/basic");
const compiler = process.argv[2] || "dmd";
const temp = mkdtempSync(join(tmpdir(), "ddoc-site test "));
const output = join(temp, "site");
const read = file => readFileSync(join(output, file), "utf8");

function run(command, status = 0) {
    const args = [command, "--compiler", compiler];
    if (command === "build") args.push("--output", output);
    const result = spawnSync(tool, args, {cwd: example, encoding: "utf8"});
    if (result.error) throw result.error;
    assert.equal(result.status, status, result.stdout + result.stderr);
    return result;
}

function checkResources() {
    const scripts = ["index.js", "site.js", "prism.js"];
    for (const file of ["style.css", ...scripts])
        assert.ok(read(file).trim(), file + " is empty");

    for (const page of ["index.html", "usage.html", "temperature.html"]) {
        const head = read(page).split("</head>")[0];
        assert.ok(head.includes('<link rel="stylesheet" href="style.css">'), page);
        const sources = Array.from(head.matchAll(/<script defer src="([^"]+)"><\/script>/g),
            match => match[1]);
        assert.deepEqual(sources, scripts, page + " must load the deferred scripts in order");
    }
}

// Run the generated scripts with just enough DOM to type in the search box.
function checkSearch() {
    const input = {};
    const links = [];
    const results = {
        replaceChildren() { links.length = 0; },
        append(link) { links.push([link.textContent, link.href]); }
    };
    const document = {
        documentElement: {classList: {toggle() {}}},
        addEventListener() {},
        createElement() { return {append() {}}; },
        querySelectorAll() { return []; },
        querySelector(selector) {
            if (selector === "#ddoc-site-sidebar") return {querySelector() { return null; }};
            if (selector === "dialog input") return input;
            if (selector === "#ddoc-site-results") return results;
            if (selector.includes("details")) return null;
            return {setAttribute() {}};
        }
    };
    const context = {document, window: {addEventListener() {}},
        matchMedia: () => ({addEventListener() {}})};
    runInNewContext(read("index.js") + "\n" + read("site.js"), context);
    function search(query) {
        input.value = query;
        input.oninput();
        return links;
    }
    const start = "index.html#get-started";
    assert.deepEqual(search("Quick start"), [["Quick start", start]]);
    assert.deepEqual(search("Get started"), [["Get started", start]]);
    assert.deepEqual(search(" START "), [["Get started", start]]);
    assert.deepEqual(search("temperature.fahrenheit"), [["fahrenheit", "temperature.html#fahrenheit"]]);
}

function checkNavigation() {
    const guide = read("usage.html");
    const sections = guide.match(/<nav class="categories".*?<\/nav>/)[0];
    assert.match(sections, /href="index.html">Overview/);
    assert.match(sections, /href="usage.html" aria-current="true">Guides/);
    assert.match(sections, /href="temperature.html">API reference/);
    assert.ok(!sections.includes("Project"));
    assert.match(guide, /<div class="selected"><h2>Guides<\/h2><a href="usage.html" aria-current="page">/);
}

try {
    assert.match(run("check").stdout, /Checked 3 pages/);
    run("build");
    checkResources();
    checkNavigation();
    const home = read("index.html");
    assert.ok(home.includes('href="usage.html#reference-points"'));
    assert.ok(home.includes('href="temperature.html#fahrenheit"'));
    const guide = read("usage.html");
    assert.ok(!guide.includes("Back to Thermometer"));
    assert.ok(guide.includes('href="index.html#get-started">first example'));
    assert.ok(guide.includes('src="assets/docs/scale.svg"'));
    assert.equal(read("assets/docs/scale.svg"), readFileSync(join(example, "docs/scale.svg"), "utf8"));
    assert.ok(read("temperature.html").includes('title="fahrenheit overload 2"'));
    checkSearch();
    assert.match(run("build", 1).stderr, /Output already exists/);
    assert.equal(read("index.html"), home);
    console.log("Standalone site checks passed.");
} finally {
    rmSync(temp, {recursive: true, force: true});
}
