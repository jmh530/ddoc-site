/** Turn a parsed source page into the article displayed by the shared template. */
module ddocsite.content;

import arsd.dom : Element, htmlEntitiesEncode;
import ddocsite.config;
import ddocsite.pages;
import ddocsite.links : external, projectPath, urlPath;
import std.algorithm : canFind, endsWith, startsWith;
import std.conv : to;
import std.exception : enforce;
import std.file : exists, isDir;
import std.path : buildPath;
import std.regex : regex, replaceAll;
import std.string : indexOfAny, replace, split, strip, toLower;

package string escape(string s)
{
    return htmlEntitiesEncode(s);
}

package string icon(string name)
{
    return `<svg class="icon" aria-hidden="true"><use href="#i-` ~ escape(name) ~ `"/></svg>`;
}

private string resolve(string href, Page page, SiteConfig site, Plan plan, string root)
{
    if (!href.length || href.startsWith("#") || external(href))
        return href;
    auto end = href.indexOfAny("?#");
    auto path = end < 0 ? href : href[0 .. end];
    auto suffix = href[path.length .. $];
    if (!path.length)
        return page.output ~ suffix;

    if (page.spec.section == Section.api)
    {
        if (auto target = path in plan.byDdoc)
            return *target ~ suffix;
        return href;
    }

    auto source = projectPath(page.spec.path, path);
    if (auto target = source in plan.bySource)
        return *target ~ suffix;
    auto file = buildPath(root, source);
    enforce(file.exists, page.spec.path ~ " links to a missing path: " ~ href);
    auto kind = file.isDir ? "/tree/" : "/blob/";
    return site.repository ~ kind ~ urlPath(site.branch) ~ "/" ~ urlPath(source) ~ suffix;
}

private void prepareApi(Page page)
{
    auto article = page.content;
    auto heading = article.querySelector("h1");
    if (heading)
        heading.setAttribute("class", "module-name");

    // Ddoc can repeat a header ID. Keep each declaration's distinct anchor,
    // including the extra names emitted by documented overloads.
    Element[][string] groups;
    foreach (header; article.querySelectorAll(".ddoc_member_header"))
    {
        auto decl = header.nextElementSibling;
        auto link = header.querySelector("a");
        enforce(decl !is null && link !is null, "Invalid Ddoc header in " ~ page.spec.path);
        auto anchors = decl.querySelectorAll(".ddoc_anchor");
        enforce(anchors.length, "Missing declaration anchor in " ~ page.spec.path);
        groups[link.id] ~= header;
        string links;
        foreach (a; anchors)
        {
            auto id = escape(a.id);
            auto name = a.id.replaceAll(regex(r"\.\d+$"), "");
            links ~= `<a href="#` ~ id ~ `" id="` ~ id ~ `">` ~ escape(name) ~ "</a>";
            a.removeFromTree();
        }
        header.innerHTML = links;
        auto code = decl.querySelector(".declaration code");
        if (page.spec.hideAliases && code && code.innerText.strip.startsWith("alias "))
            decl.removeFromTree();
    }
    foreach (name, group; groups)
    {
        if (group.length < 2)
            continue;
        foreach (current; group)
        {
            string tabs = `<span class="variants">Overload `;
            foreach (i, header; group)
            {
                auto number = to!string(i + 1);
                auto id = escape(header.querySelector("a").id);
                auto active = current is header ? ` aria-current="true"` : "";
                tabs ~= `<a href="#` ~ id ~ `" title="` ~ escape(name) ~ " overload " ~
                    number ~ '"' ~ active ~ ">" ~ number ~ "</a>";
            }
            current.innerHTML = current.innerHTML ~ tabs ~ "</span>";
        }
    }
    foreach (h; article.querySelectorAll("h4"))
        if (["Discussion", "Declaration"].canFind(h.innerText.strip))
            h.removeFromTree();
    foreach (d; article.querySelectorAll(".declaration .dlang"))
    {
        d.tagName = "pre";
        d.innerText = d.innerText.strip;
    }
}

// Keep the entire row if any destination is missing from the generated navigation.
private void removeNavigation(Element body, string name)
{
    import arsd.dom : NodeType;
    import std.uri : encodeComponent;

    auto elements = body.childElements;
    if (!elements.length)
        return;
    size_t i = elements[0].tagName == "h1" ? 1 : 0;
    if (i >= elements.length || elements[i].tagName != "p")
        return;
    auto row = elements[i];
    bool[string] outline;
    bool needLink = true;
    size_t count;
    foreach (part; row.children)
    {
        if (part.nodeType == NodeType.Text)
        {
            auto separator = part.nodeValue.strip;
            if (!separator.length)
                continue;
            if (needLink || separator != "·")
                return;
            needLink = true;
            continue;
        }
        if (!needLink || part.tagName != "a" || !part.hasAttribute("href"))
            return;
        auto href = part.getAttribute("href");
        if (!count)
        {
            if (part.innerText != "Back to " ~ name || href != "index.html")
                return;
        }
        else
        {
            if (count == 1)
                foreach (heading; body.querySelectorAll("h2[id]"))
                    if (heading.id.length && heading.innerText.strip.length)
                        outline["#" ~ encodeComponent(heading.id)] = true;
            if (outline.length < 2 || href !in outline)
                return;
        }
        needLink = false;
        ++count;
    }
    if (!needLink)
        row.removeFromTree();
}

private void snippets(Element article, bool api)
{
    foreach (pre; article.querySelectorAll("pre"))
    {
        auto code = pre.querySelector("code");
        auto lang = api ? "d" : "text";
        if (code)
            foreach (token; code.getAttribute("class").split)
                if (token.startsWith("language-"))
                    lang = token[9 .. $].toLower;
        auto source = pre.innerText;
        // CommonMark and Ddoc terminate the last code line. Keep intentional blank
        // lines and leave transcripts with embedded inline code untouched.
        bool block = code ? code.parentNode is pre && code.innerText == source : api;
        if (block && source.endsWith("\n"))
            source = source[0 .. $ - 1];
        pre.innerHTML = `<code class="language-` ~ escape(lang) ~ `">` ~ escape(source) ~ "</code>";
        enforce(pre.innerText == source, "Formatting changed a code block");
        if (pre.parentNode.getAttribute("class") == "declaration")
            continue;
        string label;
        switch (lang)
        {
            case "d": label = "D"; break;
            case "bash": case "sh": label = "Shell"; break;
            case "powershell": label = "PowerShell"; break;
            case "json": label = "JSON"; break;
            case "sdl": label = "SDL"; break;
            case "stan": label = "Stan"; break;
            default: label = escape(lang);
        }
        pre.outerHTML = `<div class="snippet"><div class="bar">` ~ label ~
            `<button class="copy">` ~ icon("copy") ~ " Copy</button></div>" ~ pre.outerHTML ~ "</div>";
    }
    foreach (table; article.querySelectorAll("table"))
        table.outerHTML = `<div class="scroll" tabindex="0">` ~ table.outerHTML ~ "</div>";
}

package void prepare(Page page, SiteConfig site, Plan plan, string root)
{
    auto body = page.content;
    bool api = page.spec.section == Section.api;
    if (api)
    {
        prepareApi(page);
        headings(body);
    }
    if (page.spec.intro.length)
    {
        Element start;
        foreach (h; body.querySelectorAll("h2"))
            if (h.id == page.spec.startAt)
                start = h;
        enforce(start !is null && start.id == page.spec.startAt && start.parentNode is body,
            page.spec.path ~ " requires a top-level start heading");
        foreach (node; body.children.dup)
        {
            if (node is start)
                break;
            node.removeFromTree();
        }
    }
    foreach (a; body.querySelectorAll("a[href]"))
        a.setAttribute("href", resolve(a.getAttribute("href"), page, site, plan, root));
    if (!api && page.spec.section != Section.home)
        removeNavigation(body, site.name);
    snippets(body, api);
}

unittest
{
    import arsd.dom : Document;
    import std.exception : assertThrown;
    auto d = new Document("<html><body><h2>One</h2><h2>One</h2><h2 id='one-1'>Other</h2></body></html>");
    headings(d.querySelector("body"));
    assert(d.querySelectorAll("h2")[1].id == "one-2");
    Plan plan;
    SiteConfig site;
    Page p;
    p.spec.path = "docs/start.md";
    plan.bySource["README.md"] = "index.html";
    assert(resolve("../README.md#intro", p, site, plan, "") == "index.html#intro");
    assertThrown(resolve("../../secret", p, site, plan, ""));
    plan.byDdoc["model.html"] = "dstan.model.html";
    p.spec.section = Section.api;
    assert(resolve("model.html#Model", p, site, plan, "") == "dstan.model.html#Model");
}

unittest
{
    import arsd.dom : Document;

    Element parse(string html)
    {
        auto doc = new Document("<html><body><h1>Guide</h1><p>" ~ html ~
            `</p><h2 id="section">Section</h2><h3 id="detail">Detail</h3>
            <h2 id="share%">Share</h2><h2 id="blank"></h2></body></html>`);
        auto body = doc.querySelector("body");
        removeNavigation(body, "Demo");
        return body.querySelector("p");
    }

    enum back = `<a href="index.html">Back to Demo</a>`;
    auto shortGuide = new Document("<html><body><p>" ~ back ~
        ` · <a href="#one">One</a></p><h2 id="one">One</h2></body></html>`);
    removeNavigation(shortGuide.querySelector("body"), "Demo");
    assert(shortGuide.querySelector("p") !is null);

    assert(parse(back) is null);
    assert(parse(back ~ ` &middot; <a href="#section">Section</a>`) is null);
    enum links = back ~ ` · <a href="#section">Section</a> · `;
    assert(parse(links ~ `<a href="#share%25">Share</a>`) is null);
    foreach (href; ["https://example.org/data", "other.html", "#detail", "#blank", "#missing"])
        assert(parse(links ~ `<a href="` ~ href ~ `">More</a>`) !is null);
    assert(parse(back ~ ` and <a href="#section">Section</a>`) !is null);
    assert(parse("Back to Demo after setup, save your configuration first.") !is null);
    assert(parse(back ~ " to continue.") !is null);
    assert(parse(`<a href="other.html">Back to Demo</a>`) !is null);
}

unittest
{
    import arsd.dom : Document;
    auto doc = new Document(`<html><body><pre>before <code>inline</code> after</pre>
        <pre><code>a</code> + <code>b</code></pre></body></html>`);
    snippets(doc.querySelector("body"), false);
    auto blocks = doc.querySelectorAll("pre");
    assert(blocks[0].innerText == "before inline after");
    assert(blocks[1].innerText == "a + b");
}
