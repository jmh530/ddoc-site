/** Discover documentation titles and destinations from a site manifest. */
module ddocsite.pages;

import arsd.dom : Document, Element;
import commonmarkd : MarkdownFlag, convertMarkdownToHTML;
import ddocsite.config;
import ddocsite.links : external;
import std.algorithm : canFind, endsWith, startsWith;
import std.ascii : isAlphaNum;
import std.conv : text;
import std.exception : enforce;
import std.file : write, exists, isFile, isSymlink, mkdir, readText, rmdirRecurse, tempDir;
import std.path : absolutePath, baseName, buildNormalizedPath, buildPath, stripExtension;
import std.process : Config, execute;
import std.string : replace, split, strip, toLower;
import std.uuid : randomUUID;

/// A source page and its public HTML filename.
struct Page
{
    PageSpec spec;
    string title;
    string output;
    package Element content;
}

/// URLs are relative to the site root. The two maps use separate namespaces.
struct Plan
{
    Page[] pages;
    string[string] bySource;
    string[string] byDdoc;
}

package string inputFile(string root, string path, string field)
{
    checkPath(path, field);
    auto full = root;
    foreach (part; path.split("/"))
    {
        full = buildPath(full, part);
        enforce(full.exists, field ~ " does not exist: " ~ path);
        enforce(!full.isSymlink, field ~ " crosses a symbolic link: " ~ path);
    }
    enforce(full.isFile, field ~ " must name a file: " ~ path);
    return full;
}

private void reserve(ref string[string] used, string key, string path)
{
    auto folded = key.toLower;
    if (auto other = folded in used)
        throw new Exception(text("Collision for ", key, " between ", *other, " and ", path));
    used[folded] = path;
}

private string outputName(string stem, string path)
{
    enforce(stem.length && !stem.startsWith(".") && !stem.endsWith(".") &&
        !stem.canFind(".."), "Invalid output name for " ~ path);
    foreach (c; stem)
        enforce(isAlphaNum(c) || "-_.".canFind(c),
            "Invalid output name for " ~ path ~ ": " ~ stem);
    return stem ~ ".html";
}

package void headings(Element article)
{
    import std.conv : to;
    import std.regex : regex, replaceAll;

    bool[string] taken;
    foreach (id; ["ddoc-site-main", "ddoc-site-sidebar", "ddoc-site-results"])
        taken[id] = true;
    foreach (symbol; (new Document(import("icons.svg"))).querySelectorAll("symbol[id]"))
        taken[symbol.id] = true;
    foreach (e; article.querySelectorAll("[id]"))
        taken[e.id] = true;
    // Grouped selectors visit one heading level at a time. Assign suffixes in reading order.
    foreach (h; article.tree)
    {
        if (!["h1", "h2", "h3", "h4", "h5", "h6"].canFind(h.tagName) || h.id.length)
            continue;
        auto base = h.innerText.toLower.replaceAll(regex(r"[^\w -]"), "").replace(" ", "-");
        if (!base.length)
            base = "section";
        auto id = base;
        for (size_t i = 1; id in taken; ++i)
            id = base ~ "-" ~ to!string(i);
        taken[id] = true;
        h.id = id;
    }
}

private Page markdown(PageSpec spec, string source)
{
    auto html = convertMarkdownToHTML(source.replace("\r\n", "\n"), MarkdownFlag.dialectGitHub);
    auto doc = new Document("<html><body>" ~ html ~ "</body></html>");
    string title = spec.title;
    if (!title.length)
    {
        auto heading = doc.querySelector("h1");
        enforce(heading !is null, spec.path ~ " needs a title or a level-one heading");
        title = heading.innerText.strip;
    }
    enforce(title.length, spec.path ~ " has an empty title");
    auto body = doc.querySelector("body");
    headings(body);
    if (spec.startAt.length)
    {
        size_t matches;
        foreach (h; body.childElements("h2"))
            if (h.id == spec.startAt)
                matches++;
        enforce(matches == 1, spec.field ~ ".startAt must match exactly one top-level h2 heading in " ~ spec.path);
    }
    auto stem = spec.slug.length ? spec.slug : spec.path.baseName.stripExtension.toLower;
    return Page(spec, title, spec.section == Section.home ? "index.html" : outputName(stem, spec.path),
        body);
}

private Page apiPage(PageSpec spec, string html, ref string[] links)
{
    auto doc = new Document(html.replace("\r\n", "\n"));
    auto article = doc.querySelector("article");
    auto title = doc.querySelector("title");
    enforce(article !is null && title !is null, "Unexpected Ddoc for " ~ spec.path);
    auto name = title.innerText.strip;
    auto members = article.querySelectorAll(".ddoc_member");
    if (!members.length)
    {
        enforce(spec.overview, spec.path ~ " has no API members. Use overview for a documented module introduction.");
        auto intro = article.querySelector(".ddoc_sections");
        enforce(intro !is null && intro.innerText.strip.length, spec.path ~ " has no module introduction");
    }
    foreach (member; members)
        enforce(member.querySelector(".ddoc_anchor") !is null,
            spec.path ~ " contains an API member without a declaration anchor");
    bool[string] ids;
    foreach (anchor; article.querySelectorAll(".ddoc_anchor"))
    {
        enforce(anchor.id.length && anchor.id !in ids, "Missing or duplicate declaration ID in " ~ spec.path);
        ids[anchor.id] = true;
    }
    foreach (link; article.querySelectorAll("a[href]"))
    {
        auto href = link.getAttribute("href");
        if (!href.length || href.startsWith("#") || external(href))
            continue;
        auto dest = href.split("#")[0].split("?")[0];
        if (dest.endsWith(".html"))
            links ~= dest;
    }
    return Page(spec, spec.title.length ? spec.title : name, outputName(name, spec.path), article);
}

/**
Check sources, run DMD for API pages and plan a flat documentation site.

Params:
    site = Manifest returned by parseConfig.
    root = Project directory used to resolve source paths and relative imports.
    compiler = DMD executable name or absolute path. Only needed for API pages.
    imports = Additional module import directories (-I). The source directory is included by default.
    stringImports = String import directories (-J). None are added by default.
Returns:
    Pages in navigation order, with maps from source paths and compiler-generated
    HTML filenames to the planned public filenames. No site files are published.
Throws:
    Exception for invalid inputs, failed compilation, missing documentation,
    unresolved links between Ddoc pages or ambiguous filenames.
*/
Plan planSite(SiteConfig site, string root, string compiler, string[] imports = null,
    string[] stringImports = null)
{
    root = buildNormalizedPath(root.absolutePath);
    string[string] sources, raw, outputs;
    string[] modules;
    foreach (spec; site.pages)
    {
        reserve(sources, spec.path, spec.field);
        auto file = inputFile(root, spec.path, spec.field ~ ".path");
        if (spec.intro.length)
            inputFile(root, spec.intro, spec.field ~ ".intro");
        if (spec.section == Section.api)
        {
            reserve(raw, spec.path.baseName.stripExtension ~ ".html", spec.path);
            modules ~= file;
        }
    }

    string temp;
    scope (exit) if (temp.length) rmdirRecurse(temp);
    if (modules.length)
    {
        auto dir = buildPath(tempDir(), "ddoc-site-" ~ randomUUID().toString);
        mkdir(dir);
        temp = dir;
        auto macros = buildPath(temp, "blocks.ddoc");
        write(macros, import("blocks.ddoc"));
        auto args = [compiler, "-D", "-o-", "-Dd" ~ temp, "-Isource", macros];
        foreach (path; imports)
            args ~= "-I" ~ path;
        foreach (path; stringImports)
            args ~= "-J" ~ path;
        auto result = execute(args ~ modules, null, Config.none, size_t.max, root);
        enforce(result.status == 0, "Ddoc generation failed\n" ~ result.output);
    }

    Plan plan;
    string[][string] links;
    foreach (spec; site.pages)
    {
        Page page;
        if (spec.section == Section.api)
        {
            auto file = spec.path.baseName.stripExtension ~ ".html";
            string[] targets;
            page = apiPage(spec, readText(buildPath(temp, file)), targets);
            plan.byDdoc[file] = page.output;
            links[spec.path] = targets;
        }
        else
            page = markdown(spec, readText(buildPath(root, spec.path)));
        reserve(outputs, page.output, spec.path);
        plan.pages ~= page;
        plan.bySource[spec.path] = page.output;
    }
    foreach (src, targets; links)
        foreach (dest; targets)
            enforce(dest in plan.byDdoc, src ~ " links to an unlisted Ddoc page: " ~ dest);
    return plan;
}

unittest
{
    import std.exception : assertThrown;
    PageSpec page;
    page.section = Section.guides;
    page.path = "docs/Examples.md";
    auto guide = markdown(page, "# A **short** guide\n");
    assert(guide.title == "A short guide" && guide.output == "examples.html");
    auto mixed = markdown(page, "# Guide\n\n## Setup\n\n### Examples\n\n## Examples\n");
    assert(mixed.content.querySelector("h3").id == "examples");
    assert(mixed.content.querySelector("h2[id=examples-1]") !is null);
    assertThrown(markdown(page, "No heading"));
    page.title = "Custom";
    assert(markdown(page, "No heading").title == "Custom");
    page.slug = "../outside";
    assertThrown(markdown(page, "No heading"));
    string[string] used;
    reserve(used, "Usage.html", "one.md");
    assertThrown(reserve(used, "usage.html", "two.md"));
}

unittest
{
    import std.exception : assertThrown;
    PageSpec spec;
    spec.section = Section.api;
    string[] links;
    enum html = `<html><head><title>example</title></head><body><article>
        <div class="ddoc_sections"><a href="other.html#item">Read more</a></div>
        </article></body></html>`;
    assertThrown(apiPage(spec, html, links));
    spec.overview = true;
    assert(apiPage(spec, html, links).output == "example.html");
    assert(links == ["other.html"]);
}

unittest
{
    import std.exception : assertThrown;
    auto dir = buildPath(tempDir(), "ddoc-site-test-" ~ randomUUID().toString);
    mkdir(dir);
    scope (exit) rmdirRecurse(dir);

    write(buildPath(dir, "README.md"), "# Example\n\n## Getting started\n");
    write(buildPath(dir, "intro.html"), "<p>Welcome</p>");
    write(buildPath(dir, "Guide.md"), "# Installation\n");
    auto site = parseConfig(q{{
        "name": "Example",
        "repository": "https://example.org/docs",
        "home": {"path": "README.md", "intro": "intro.html", "startAt": "getting-started"},
        "guides": [{"path": "Guide.md"}]
    }});
    auto plan = planSite(site, dir, "unused");
    assert(plan.pages.length == 2);
    assert(plan.bySource["README.md"] == "index.html");
    assert(plan.bySource["Guide.md"] == "guide.html");
    assert(plan.byDdoc.length == 0);
    site.pages[1].slug = "INDEX";
    assertThrown(planSite(site, dir, "unused"));
    site.pages[1].slug = null;
    site.pages[0].startAt = "missing";
    assertThrown(planSite(site, dir, "unused"));
    site.pages[0].startAt = "getting-started";
    site.pages[1].path = "missing.md";
    assertThrown(planSite(site, dir, "unused"));
}
