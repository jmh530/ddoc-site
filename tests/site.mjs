import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import {mkdtempSync, readFileSync, rmSync, writeFileSync} from "node:fs";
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
    checkCurrentSection(context.sectionTargets, context.currentSection);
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

function checkCurrentSection(sectionTargets, currentSection) {
    const links = new Map([["scale", "scale"], ["tryScale", "tryScale"], ["add", "add"]]);
    const target = (id, top, selected = false) => ({
        id, getBoundingClientRect: () => ({top}), matches: () => selected
    });
    const rows = [
        target("scale", -200), target("tryScale", -200),
        target("scale.2", 80), target("tryScale.2", 80, true), target("add", 220)
    ];
    const sections = sectionTargets(links, rows);
    assert.equal(currentSection(sections, -210), undefined);
    assert.equal(currentSection(sections, 90), "tryScale");
    assert.equal(currentSection(sections, 240), "add");
    assert.equal(currentSection(sections, 0), "scale");
    assert.equal(currentSection(sections, 0, true), "tryScale");
    assert.equal(currentSection(sections, 90, true), "tryScale");
    assert.equal(currentSection(sections, 120, true), "add");
    assert.equal(currentSection([], 0), undefined);
}

function checkNavigation() {
    const guide = read("usage.html");
    const sections = guide.match(/<nav class="categories".*?<\/nav>/)[0];
    assert.match(sections, /href="index.html">Overview/);
    assert.match(sections, /href="usage.html" aria-current="true">Guides/);
    assert.match(sections, /href="temperature.html">API reference/);
    assert.ok(!sections.includes("Project"));
    assert.match(guide, /<div class="selected"><h2>Guides<\/h2><a href="usage.html" aria-current="page">/);
    assert.match(guide, /<details class="ddoc-site-outline" open[^>]*>.*href="#precision"/);
    assert.ok(!read("index.html").includes("<details"));
}

// Exercise DMD's own heading and table macros without any sibling projects.
function checkModuleIntro() {
    writeFileSync(join(temp, "README.md"), "# Example");
    writeFileSync(join(temp, "sample.d"), `/**
Compare operations.

$(H2 Operations)
$(TABLE
$(TR $(TH Function) $(TH Description))
$(TR $(TD $(LINK2 #scale, \`scale\`)) $(TD Scale the input.))
)
*/
module sample;
/// Scale values.
void scale() {}
/// Add values.
void add() {}
`);
    writeFileSync(join(temp, "ddoc-site.json"), JSON.stringify({
        name: "Example", repository: "https://github.com/owner/example",
        home: {path: "README.md"}, api: [{path: "sample.d"}]
    }));
    const result = spawnSync(tool, ["build", "--compiler", compiler, "--output", "intro"],
        {cwd: temp, encoding: "utf8"});
    assert.equal(result.status, 0, result.stdout + result.stderr);
    const api = readFileSync(join(temp, "intro", "sample.html"), "utf8");
    assert.match(api, /Compare operations\.[\s\S]*<details class="ddoc-site-outline">.*href="#operations".*href="#scale".*href="#add".*<\/details>/);
    assert.match(api, /<h2 id="operations">Operations<\/h2>\s*<div class="scroll" tabindex="0"><table>/);
    assert.match(api, /<td><a href="#scale"><code[^>]*>scale<\/code><\/a><\/td>/);
    assert.ok(api.indexOf('id="scale"') < api.indexOf('id="add"'));
}

try {
    assert.match(run("check").stdout, /Checked 3 pages/);
    run("build");
    checkResources();
    checkNavigation();
    checkModuleIntro();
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
