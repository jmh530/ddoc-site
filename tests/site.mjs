import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import {mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from "node:fs";
import {tmpdir} from "node:os";
import {join, resolve} from "node:path";
import {runInNewContext} from "node:vm";

const tool = resolve("build", process.platform === "win32" ? "ddoc-site.exe" : "ddoc-site");
const example = resolve("examples/basic");
const compiler = process.argv[2] || "dmd";
const temp = mkdtempSync(join(tmpdir(), "ddoc-site test "));
const output = join(temp, "site");
const read = file => readFileSync(join(output, file), "utf8");

function run(args, status = 0) {
    const result = spawnSync(tool, [...args, "--compiler", compiler], {cwd: example, encoding: "utf8"});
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

// Run the generated scripts with just enough DOM for search and keyboard focus.
function checkScripts() {
    const input = {};
    const links = [];
    const results = {
        replaceChildren() { links.length = 0; },
        append(link) { links.push([link.textContent, link.href]); }
    };
    const focusListeners = [];
    const document = {
        documentElement: {classList: {toggle() {}}},
        addEventListener(type, listener) {
            if (type === "focusin") focusListeners.push(listener);
        },
        createElement() { return {append() {}}; },
        querySelectorAll() { return []; },
        querySelector(selector) {
            if (selector === "#ddoc-site-sidebar") return {
                querySelector() { return null; }, contains: () => false, classList: {toggle() {}}
            };
            if (selector === "dialog input") return input;
            if (selector === "#ddoc-site-results") return results;
            if (selector.includes("details")) return null;
            return {setAttribute() {}, contains: () => false};
        }
    };
    const context = {document, window: {addEventListener() {}},
        matchMedia: () => ({addEventListener() {}})};
    runInNewContext(read("index.js") + "\n" + read("site.js"), context);
    checkCurrentSection(context.sectionTargets, context.currentSection);
    checkTableFocus(target => {
        for (const listener of focusListeners) listener({target});
    });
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

function checkTableFocus(focusIn) {
    // The visible area runs from 20 to 320, excluding the border.
    const box = {
        clientLeft: 1, clientWidth: 300, scrollWidth: 600, scrollLeft: 100,
        matches: selector => selector === ":focus-visible",
        closest: selector => selector === ".scroll" ? box : null,
        getBoundingClientRect: () => ({left: 19})
    };
    function focus(left, right, visible = true) {
        box.scrollLeft = 100;
        focusIn({
            matches: selector => visible && box.matches(selector),
            closest: box.closest,
            getBoundingClientRect: () => ({left, right, width: right - left})
        });
        return box.scrollLeft;
    }
    assert.equal(focus(-30, 70), 45);
    assert.equal(focus(260, 350), 135);
    assert.equal(focus(22, 122), 97);
    assert.equal(focus(219, 319), 104);
    assert.equal(focus(25, 315), 100);
    assert.equal(focus(21, 317), 99);
    assert.equal(focus(20, 320), 100);
    assert.equal(focus(30, 330), 110);
    assert.equal(focus(10, 350), 100);
    assert.equal(focus(-30, 70, false), 100);
    focusIn(box);
    assert.equal(box.scrollLeft, 100);
    box.scrollWidth = box.clientWidth;
    assert.equal(focus(20, 120), 100);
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

function checkStringImports() {
    const root = join(temp, "project");
    const source = join(root, "source");
    const shared = "shared inputs";
    mkdirSync(source, {recursive: true});
    mkdirSync(join(root, shared));
    writeFileSync(join(root, "README.md"), "# Example");
    writeFileSync(join(root, shared, "prefix.d"), 'module prefix; enum start = "Hello";');
    writeFileSync(join(root, shared, "name.txt"), "world");
    writeFileSync(join(source, "suffix.txt"), "!");
    writeFileSync(join(source, "greeting.d"), `/// Generate a greeting.
module greeting;
import prefix : start;
/// The greeting assembled at compile time.
enum message = start ~ " " ~ import("name.txt") ~ import("suffix.txt");
static assert(message == "Hello world!");
`);
    const manifest = join(temp, "imports.json");
    writeFileSync(manifest, JSON.stringify({
        name: "Example", repository: "https://github.com/owner/example",
        home: {path: "README.md"}, api: [{path: "source/greeting.d"}]
    }));

    // Run outside the project with a separate manifest to exercise --root.
    const project = [manifest, "--root", root];
    const modules = ["--import", shared];
    const strings = ["--string-import", shared, "--string-import", source];
    const site = join(temp, "greetings");
    const build = ["build", ...project, "--output", site];
    assert.match(run(["check", ...project, ...modules], 1).stderr, /-J.*name\.txt/);
    assert.match(run([...build, ...modules, "--string-import", shared], 1).stderr, /suffix\.txt/);
    assert.match(run(["check", ...project, ...strings], 1).stderr, /prefix/);
    assert.match(run(["check", ...project, ...modules, ...strings]).stdout, /Checked 2 pages/);
    run([...build, ...modules, ...strings]);
    assert.match(readFileSync(join(site, "greeting.html"), "utf8"), /id="message"/);
}

try {
    const build = ["build", "--output", output];
    assert.match(run(["check"]).stdout, /Checked 3 pages/);
    run(build);
    checkResources();
    checkNavigation();
    checkModuleIntro();
    checkStringImports();
    const home = read("index.html");
    assert.ok(home.includes('href="usage.html#reference-points"'));
    assert.ok(home.includes('href="temperature.html#fahrenheit"'));
    const guide = read("usage.html");
    assert.ok(!guide.includes("Back to Thermometer"));
    assert.ok(guide.includes('href="index.html#get-started">first example'));
    assert.ok(guide.includes('src="assets/docs/scale.svg"'));
    assert.equal(read("assets/docs/scale.svg"), readFileSync(join(example, "docs/scale.svg"), "utf8"));
    assert.ok(read("temperature.html").includes('title="fahrenheit overload 2"'));
    checkScripts();
    assert.match(run(build, 1).stderr, /Output already exists/);
    assert.equal(read("index.html"), home);
    console.log("Standalone site checks passed.");
} finally {
    rmSync(temp, {recursive: true, force: true});
}
