/** Render a checked page plan as a self-contained static website. */
module ddocsite.render;

import arsd.dom : Document;
import ddocsite.config;
import ddocsite.content;
import ddocsite.pages;
import ddocsite.links : external;
import ddocsite.images : Images;
import std.algorithm : canFind;
import std.exception : enforce;
import std.file : exists, mkdir, mkdirRecurse, readText, rename, rmdirRecurse, write;
import std.json : JSONValue;
import std.path : absolutePath, buildNormalizedPath, buildPath, dirName;
import std.regex : regex, replaceAll;
import std.string : indexOf, split, strip;
import std.uri : decodeComponent, encodeComponent;
import std.uuid : randomUUID;

private enum startLabel = "Quick start";

private string navigation(Plan plan, Page current, out string categories)
{
    string html;
    string section;
    foreach (p; plan.pages)
    {
        string label, symbol;
        final switch (p.spec.section)
        {
            case Section.home: label = "Getting started"; symbol = "home"; break;
            case Section.guides: label = "Guides"; symbol = "layers"; break;
            case Section.api: label = "API reference"; symbol = "code"; break;
            case Section.project: label = "Project"; symbol = "branch"; break;
        }
        if (section != label)
        {
            bool selected = current.spec.section == p.spec.section;
            auto title = p.spec.section == Section.home ? "Overview" : label;
            categories ~= `<a href="` ~ p.output ~ '"'
                ~ (selected ? ` aria-current="true"` : "") ~ ">" ~ title ~ "</a>";
            if (section.length)
                html ~= "</div>";
            html ~= (selected ? `<div class="selected">` : "<div>") ~ "<h2>" ~ label ~ "</h2>";
            section = label;
        }
        auto active = current.output == p.output ? ` aria-current="page"` : "";
        html ~= `<a href="` ~ p.output ~ '"' ~ active ~ ">" ~
            icon(p.spec.icon.length ? p.spec.icon : symbol) ~ escape(p.title) ~ "</a>";
        if (p.spec.startAt.length)
            html ~= `<a href="index.html#` ~ escape(encodeComponent(p.spec.startAt)) ~ `">` ~
                icon("terminal") ~ startLabel ~ "</a>";
    }
    return html ~ "</div>";
}

private alias Index = string[][];

private string outline(Page p, ref Index entries)
{
    entries ~= [p.title, p.output, ""];
    bool[string] members;
    string links;
    size_t count;
    // A single selector preserves document order across headings and declarations.
    foreach (h; p.content.querySelectorAll("[id]"))
    {
        auto member = h.tagName == "a" && h.parentNode.getAttribute("class") == "ddoc_member_header";
        if (!member && h.tagName != "h2" && h.tagName != "h3")
            continue;
        auto label = h.innerText.strip;
        if (!label.length || (member && label in members))
            continue;
        // Only overloads share a search result. Equal headings have distinct targets.
        if (member)
            members[label] = true;
        auto fragment = encodeComponent(h.id);
        // Keep one result when the navigation and the heading name the same target differently.
        auto entry = [label, p.output ~ "#" ~ fragment, p.title];
        if (p.spec.startAt.length && h.id == p.spec.startAt && label != startLabel)
            entry ~= startLabel;
        entries ~= entry;
        if (h.tagName == "h2" || (member && !label.canFind(".")))
        {
            links ~= `<a href="#` ~ escape(fragment) ~ `">` ~ escape(label) ~ "</a>";
            ++count;
        }
    }
    if (p.spec.section == Section.home || count < 2)
        return "";
    bool expanded = p.spec.section != Section.api && count <= 8;
    return `<details class="ddoc-site-outline"` ~ (expanded ? " open" : "") ~
        "><summary>On this page</summary><div>" ~ links ~ "</div></details>";
}

unittest
{
    auto doc = new Document(`<html><body><h2 id="start">Get started</h2>
        <h2 id="more">More</h2></body></html>`);
    Page home;
    home.content = doc.querySelector("body");
    home.output = "index.html";
    home.title = "Overview";
    home.spec.startAt = "start";
    Index entries;
    assert(!outline(home, entries).length);
    assert(entries.length == 3);
    assert(entries[1] == ["Get started", "index.html#start", "Overview", "Quick start"]);
    assert(entries[2] == ["More", "index.html#more", "Overview"]);
}

unittest
{
    Page guide;
    guide.spec.section = Section.guides;
    Index entries;
    string sections;
    foreach (i, id; ["a", "b", "c", "d", "e", "f", "g", "h", "i"])
    {
        sections ~= `<h2 id="` ~ id ~ `">` ~ id ~ "</h2>";
        guide.content = (new Document("<html><body>" ~ sections ~ "</body></html>"))
            .querySelector("body");
        entries = null;
        auto html = outline(guide, entries);
        assert(entries.length == i + 2);
        assert((html.length != 0) == (i > 0));
        assert(html.canFind(" open") == (i > 0 && i < 8));
    }
}

// Keep the module summary or opening paragraph ahead of the article links.
private void insertOutline(Page page, string html)
{
    if (!html.length)
        return;
    auto body = page.content;
    auto details = (new Document("<html><body>" ~ html ~ "</body></html>"))
        .querySelector("details").removeFromTree();
    auto first = body.childElements[0];
    auto after = first.tagName == "h1" ? first : null;
    if (page.spec.section == Section.api)
    {
        if (auto summary = body.querySelector("#module_content > .ddoc_sections > .ddoc_summary"))
            after = summary;
    }
    else
    {
        auto intro = after ? after.nextElementSibling : first;
        if (intro && intro.tagName == "p")
            after = intro;
    }
    if (after)
        after.parentNode.insertAfter(after, details);
    else
        body.insertBefore(first, details);
}

private string renderPage(SiteConfig site, Plan plan, Page page, string root, ref Index entries,
    ref Images images)
{
    prepare(page, site, plan, root);
    images.collect(page.content, page.spec.path, root);
    string body;
    if (page.spec.intro.length)
    {
        auto fragment = readText(buildPath(root, page.spec.intro));
        auto intro = new Document("<html><body>" ~ fragment ~ "</body></html>");
        auto introBody = intro.querySelector("body");
        images.collect(introBody, page.spec.intro, root);
        body = introBody.innerHTML;
    }
    insertOutline(page, outline(page, entries));
    body ~= page.spec.section == Section.api ? page.content.outerHTML : page.content.innerHTML;

    string categories;
    auto pages = navigation(plan, page, categories);
    string[string] values = [
        "title": escape(page.title),
        "name": escape(site.name),
        "repository": escape(site.repository),
        "home": page.spec.section == Section.home ? "home" : "",
        "icons": import("icons.svg"),
        "nav": pages,
        "categories": categories,
        "content": body
    ];
    // Never interpret template markers in a title or in user-supplied code.
    return import("page.html").replaceAll!(m => values[m[1]])(regex(r"\$([a-z]+)"));
}

private void validate(string[string] pages, Index entries)
{
    bool[string][string] ids;
    string[][string] links;
    foreach (name, html; pages)
    {
        auto doc = new Document(html);
        bool[string] local;
        foreach (tag; doc.querySelectorAll("[id]"))
        {
            enforce(tag.id !in local, name ~ " has duplicate ID " ~ tag.id);
            local[tag.id] = true;
        }
        ids[name] = local;
        foreach (a; doc.querySelectorAll("a[href], use[href]"))
            links[name] ~= a.getAttribute("href");
    }
    foreach (entry; entries)
        links["index.html"] ~= entry[1];
    foreach (name, urls; links)
    {
        foreach (url; urls)
        {
            if (external(url))
                continue;
            auto hash = url.indexOf('#');
            auto path = hash < 0 ? url : url[0 .. hash];
            auto fragment = hash < 0 ? "" : decodeComponent(url[hash + 1 .. $]);
            auto query = path.indexOf('?');
            if (query >= 0)
                path = path[0 .. query];
            auto dest = path.length ? path : name;
            enforce(dest in ids && (!fragment.length || fragment in ids[dest]),
                name ~ " has a broken link: " ~ url);
        }
    }
}

/**
Render a site to a new directory after checking local links and search targets.

Params:
    site = Parsed configuration for the plan.
    plan = Fresh plan from planSite. Rendering consumes its parsed document trees.
    root = Project directory used to resolve Markdown links and the home introduction.
    output = New directory for the generated pages and local assets.
Throws:
    Exception for an existing destination, unreadable input, invalid links,
    duplicate IDs or filesystem errors.
*/
void writeSite(SiteConfig site, Plan plan, string root, string output)
{
    auto destination = buildNormalizedPath(absolutePath(output));
    enforce(!destination.exists, "Output already exists: " ~ destination);
    string[string] pages;
    Index entries;
    Images images;
    foreach (p; plan.pages)
        pages[p.output] = renderPage(site, plan, p, root, entries, images);
    validate(pages, entries);

    auto parent = dirName(destination);
    mkdirRecurse(parent);
    auto stage = buildPath(parent, ".ddoc-site-" ~ randomUUID().toString);
    mkdir(stage);
    scope (failure) rmdirRecurse(stage);
    images.writeTo(stage);
    foreach (name, html; pages)
        write(buildPath(stage, name), html);
    write(buildPath(stage, "index.js"), "const entries = " ~ JSONValue(entries).toString ~ ";\n");
    write(buildPath(stage, "ddoc-site-license.txt"), import("LICENSE"));
    static foreach (file; ["style.css", "site.js", "prism.js", "prism-license.txt"])
        write(buildPath(stage, file), import(file));
    rename(stage, destination);
}

unittest
{
    import std.exception : assertThrown;
    string[string] pages = ["index.html": `<html><body><a href="b.html#abc">Jump</a></body></html>`];
    assertThrown(validate(pages, null));
    pages["b.html"] = `<html><body><h1 id="abc">Heading</h1></body></html>`;
    validate(pages, [["Heading", "b.html#abc", "B"]]);
    assertThrown(validate(pages, [["Missing", "b.html#no", "B"]]));
    pages["b.html"] = `<html><body><i id="abc"></i><i id="abc"></i></body></html>`;
    assertThrown(validate(pages, null));
}

unittest
{
    import std.exception : assertThrown;
    import std.file : tempDir;

    auto root = buildPath(tempDir(), "ddoc-site-render-" ~ randomUUID().toString);
    mkdir(root);
    scope (exit) rmdirRecurse(root);
    auto output = buildPath(root, "docs");
    auto source = buildPath(root, "README.md");
    auto site = parseConfig(q{{
        "name": "A & B",
        "repository": "https://example.org/example",
        "home": {"path": "README.md"}
    }});

    write(source, "# Overview\n\n[Broken](#missing)");
    assertThrown(writeSite(site, planSite(site, root, ""), root, output));
    assert(!output.exists);

    write(source, "# Overview\n\n## Heading\n\n[Section](#heading)\n\n~~~sh\n\nprint $title\n\n~~~\n");
    writeSite(site, planSite(site, root, ""), root, output);
    auto path = buildPath(output, "index.html");
    auto html = readText(path);
    assert(html.canFind("A &amp; B"));
    assert(new Document(html).querySelector("pre code").innerText == "\nprint $title\n");
    assert(readText(buildPath(output, "index.js")).canFind("index.html#heading"));
    assert(buildPath(output, "prism.js").exists);
    assert(readText(buildPath(output, "ddoc-site-license.txt")) == import("LICENSE"));
    assert(readText(buildPath(output, "prism-license.txt")) == import("prism-license.txt"));
    assertThrown(writeSite(site, planSite(site, root, ""), root, output));
    assert(readText(path) == html);

    // An introduction owns its canvas. The renderer must not add a drawing script.
    site.pages[0].intro = "intro.html";
    site.pages[0].startAt = "heading";
    write(buildPath(root, "intro.html"),
        `<section class="hero"><canvas aria-hidden="true"></canvas></section>`);
    auto custom = buildPath(root, "custom");
    writeSite(site, planSite(site, root, ""), root, custom);
    auto doc = new Document(readText(buildPath(custom, "index.html")));
    assert(doc.querySelector("main canvas") !is null);
    assert(doc.querySelector("main script") is null);
}

unittest
{
    import std.exception : assertThrown;
    import std.file : tempDir;
    auto root = buildPath(tempDir(), "ddoc-site-assets-" ~ randomUUID().toString);
    mkdir(root);
    scope (exit) rmdirRecurse(root);
    auto output = buildPath(root, "out");
    auto docs = buildPath(root, "docs");
    mkdir(docs);
    auto site = parseConfig(q{{
        "name":"Demo", "repository":"https://example.org/demo", "branch":"docs/issue#42",
        "home":{"path":"README.md"}, "guides":[{"path":"docs/guide.md"}]
    }});
    write(buildPath(root, "README.md"), "# Demo\n\n## Main\n\n## Sidebar\n\n## Results\n\n## Ddoc-site main\n");
    auto guide = buildPath(docs, "guide.md");
    foreach (invalid; ["![chart](absent.svg)", "![chart](../../other.svg)",
        "[missing](wrong.md#test:case)", "[missing](#part:two)",
        "[Back to Demo](../README.md) · [Missing](#missing)"])
    {
        write(guide, "# Guide\n\n" ~ invalid);
        assertThrown(writeSite(site, planSite(site, root, ""), root, output));
        assert(!output.exists);
    }
    write(buildPath(docs, "plot one.svg"), "figure");
    write(buildPath(root, "plot one.svg"), "another");
    write(guide, `# Guide

[Back to Demo](../README.md) · [Examples](#examples)

## Examples

![Local](plot%20one.svg?v=1#plot)
![Remote](https://example.org/pic.svg)

## Examples

<aside><a href="#examples">See examples</a></aside>

<h2 id="share-100%">Share</h2>

![Another](../plot%20one.svg)

[Source](plot%20one.svg?raw=1#plot) · [Directory](../docs)

[Demo](../README.md?q=a:b#main)`);
    writeSite(site, planSite(site, root, ""), root, output);
    auto home = readText(buildPath(output, "index.html"));
    foreach (id; ["main", "sidebar", "results", "ddoc-site-main-1"])
        assert(home.canFind(`id="` ~ id ~ `"`));
    auto html = readText(buildPath(output, "guide.html"));
    auto doc = new Document(html);
    assert(!doc.querySelector("main").innerText.canFind("Back to Demo"));
    assert(doc.querySelector("main aside a").getAttribute("href") == "#examples");
    assert(doc.querySelector(`.ddoc-site-outline a[href="#share-100%25"]`) !is null);
    assert(html.canFind("assets/docs/plot%20one.svg?v=1#plot"));
    assert(html.canFind("https://example.org/pic.svg"));
    assert(html.canFind("https://example.org/demo/blob/docs/issue%2342/docs/plot%20one.svg?raw=1#plot"));
    assert(html.canFind("https://example.org/demo/tree/docs/issue%2342/docs"));
    assert(html.canFind("index.html?q=a:b#main"));
    assert(readText(buildPath(output, "assets", "docs", "plot one.svg")) == "figure");
    assert(readText(buildPath(output, "assets", "plot one.svg")) == "another");
    auto search = readText(buildPath(output, "index.js"));
    assert(search.canFind("guide.html#share-100%25"));
    assert(search.canFind("guide.html#examples\"") && search.canFind("guide.html#examples-1\""));

    write(guide, `# Guide

[Back to Demo](../README.md) · [Calibration data](https://example.org/calibration)`);
    auto mixed = buildPath(root, "mixed");
    writeSite(site, planSite(site, root, ""), root, mixed);
    auto row = new Document(readText(buildPath(mixed, "guide.html"))).querySelector("main p");
    assert(row !is null && row.innerText == "Back to Demo · Calibration data");
    assert(row.querySelector(`a[href="https://example.org/calibration"]`) !is null);
}
