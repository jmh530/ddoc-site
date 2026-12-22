/** Read a documentation site's JSON manifest. */
module ddocsite.config;

import std.algorithm : canFind, endsWith, startsWith;
import std.conv : text;
import std.exception : enforce;
import std.json : JSONOptions, JSONType, JSONValue, parseJSON;
import std.string : split, strip;

/// Sections appear in this order. API entries use D source files.
enum Section { home, guides, api, project }

/// One page as supplied by the author. Empty optional strings mean "use the default".
struct PageSpec
{
    Section section;
    string field;
    string path;
    string title;
    string icon;
    string slug;
    string intro;
    string startAt;
    bool overview;
    bool hideAliases;
}

/// Source repository metadata and the ordered navigation entries.
struct SiteConfig
{
    string name;
    string repository;
    string branch;
    PageSpec[] pages;
}

private void checkObject(JSONValue v, string field, string[] allowed)
{
    enforce(v.type == JSONType.object, field ~ " must be an object");
    foreach (key, value; v.object)
        enforce(allowed.canFind(key), "Unknown field " ~ field ~ "." ~ key);
}

private string value(JSONValue v, string field, string key, bool required = false)
{
    auto p = key in v;
    auto location = field ~ "." ~ key;
    enforce(p !is null || !required, "Missing " ~ location);
    if (!p)
        return null;
    enforce(p.type == JSONType.string && p.str.strip.length,
        location ~ " must be a nonempty string");
    return p.str;
}

package void checkPath(string path, string field)
{
    enforce(!path.canFind('\\') && !path.canFind(':') && !path.canFind('\0'),
        field ~ " must be a relative path with forward slashes");
    foreach (part; path.split("/"))
        enforce(part.length && part != "." && part != ".." &&
            !part.endsWith(" ", "."), field ~ " has an invalid path component");
}

private PageSpec readPage(JSONValue v, Section section, string field)
{
    string[] keys = ["path", "title", "icon"];
    final switch (section)
    {
        case Section.home: keys ~= ["intro", "startAt"]; break;
        case Section.api: keys ~= ["overview", "hideAliases"]; break;
        case Section.guides:
        case Section.project: keys ~= "slug"; break;
    }
    checkObject(v, field, keys);
    PageSpec p;
    p.section = section;
    p.field = field;
    p.path = value(v, field, "path", true);
    checkPath(p.path, field ~ ".path");
    auto ext = section == Section.api ? ".d" : ".md";
    enforce(p.path.endsWith(ext), field ~ ".path must end in " ~ ext);
    p.title = value(v, field, "title");
    p.icon = value(v, field, "icon");
    if (p.icon.length)
        enforce(["home", "terminal", "wave", "layers", "alert", "box", "plug",
            "code", "history", "branch"].canFind(p.icon), field ~ ".icon is unknown");
    p.slug = value(v, field, "slug");
    p.intro = value(v, field, "intro");
    p.startAt = value(v, field, "startAt");
    enforce((p.intro.length > 0) == (p.startAt.length > 0),
        field ~ ".intro and startAt must be specified together");
    if (p.intro.length)
        checkPath(p.intro, field ~ ".intro");
    static foreach (key; ["overview", "hideAliases"])
    {
        if (auto flag = key in v)
        {
            enforce(flag.type == JSONType.true_ || flag.type == JSONType.false_,
                field ~ "." ~ key ~ " must be a boolean");
            __traits(getMember, p, key) = flag.boolean;
        }
    }
    return p;
}

// The repository is a base URL for both blob and tree links.
private string repositoryBase(string url)
{
    import std.algorithm : all, findSplit;
    import std.conv : to;
    import std.exception : collectException;
    import std.regex : matchFirst, regex;
    import std.socket : Internet6Address;
    import std.uni : isAlphaNum, isWhite;

    enum scheme = "https://";
    enforce(url.startsWith(scheme), "$.repository must start with https://");
    foreach (dchar c; url)
        enforce(c > ' ' && c != 127 && !isWhite(c) && c != '\\',
            "$.repository contains whitespace, a control character or a backslash");
    enforce(!url.canFind('?') && !url.canFind('#'),
        "$.repository must not include a query or fragment");

    auto authority = url[scheme.length .. $].findSplit("/")[0];
    // A bracketed IPv6 address can itself contain colons.
    auto parts = authority.matchFirst(regex(r"^(\[[0-9a-fA-F:.]+\]|[^:]+)(?::([0-9]+))?$"));
    enforce(!parts.empty, "$.repository must include a host and an optional numeric port");
    auto host = parts[1];
    enum invalidHost = "$.repository must include a valid host";
    if (host.startsWith("[") && host.endsWith("]"))
        enforce(collectException(Internet6Address.parse(host[1 .. $ - 1])) is null, invalidHost);
    else
    {
        if (host.endsWith("."))
            host = host[0 .. $ - 1];
        enforce(host.length, invalidHost);
        foreach (label; host.split("."))
            enforce(label.length && label[0] != '-' && label[$ - 1] != '-' &&
                label.all!(c => isAlphaNum(c) || c == '-'), invalidHost);
    }
    if (parts[2].length)
        enforce(collectException(parts[2].to!ushort) is null, "$.repository has an invalid port");
    while (url.endsWith("/"))
        url = url[0 .. $ - 1];
    return url;
}

unittest
{
    import std.exception : assertThrown;
    foreach (base; ["https://example.org/demo", "https://localhost:8443",
        "https://[::1]:443/project", "https://git.example.org/group/repo%23name"])
        assert(repositoryBase(base ~ "//") == base);
    foreach (bad; ["http://example.org", "https://", "https:///repo", "https://:443",
        "https://example.org/demo#readme", "https://example.org/demo?tab=code",
        "https://example.org:port", "https://example.org:65536", "https://example.org:",
        "https://[bad]", "https://host name", "https://a..b", "https://example.org/\nrepo",
        "https://.", "https://-bad.example", "https://example.org\\repo"])
        assertThrown(repositoryBase(bad));
}

/**
Read a site configuration without touching the filesystem.

Params:
    source = JSON text containing name, repository and home. The branch
        defaults to master. Each optional section defaults to an empty array.
Returns:
    A SiteConfig with the home page first, followed by guides, API and project
    pages in their configured order.
Throws:
    Exception for malformed JSON, unknown fields, invalid types or paths.
*/
SiteConfig parseConfig(string source)
{
    auto v = parseJSON(source, -1, JSONOptions.strictParsing);
    checkObject(v, "$", ["name", "repository", "branch", "home", "guides", "api", "project"]);
    SiteConfig site;
    site.name = value(v, "$", "name", true);
    site.repository = repositoryBase(value(v, "$", "repository", true));
    site.branch = value(v, "$", "branch");
    if (!site.branch.length)
        site.branch = "master";
    enforce("home" in v, "Missing $.home");
    site.pages ~= readPage(v["home"], Section.home, "$.home");
    foreach (section; [Section.guides, Section.api, Section.project])
    {
        auto key = text(section);
        if (auto items = key in v)
        {
            auto field = "$." ~ key;
            enforce(items.type == JSONType.array, field ~ " must be an array");
            foreach (i, item; items.array)
                site.pages ~= readPage(item, section, text(field, "[", i, "]"));
        }
    }
    return site;
}

unittest
{
    import std.exception : assertThrown, collectException;
    enum prefix = q{"name":"Demo","repository":"https://example.org/demo","home":{"path":"README.md"}};
    auto c = parseConfig("{" ~ prefix ~ "}");
    assert(c.pages.length == 1 && c.branch == "master");
    assert(parseConfig(q{{"name":"Demo","repository":"https://example.org/demo/",
        "home":{"path":"README.md"}}}).repository == "https://example.org/demo");
    auto ex = collectException(parseConfig("{" ~ prefix ~ `,"guides":[{"path":"a.md","titel":"A"}]}`));
    assert(ex && ex.msg.canFind("$.guides[0].titel"));
    foreach (bad; [
        q{"guides":[{"path":"../escape.md"}]},
        q{"guides":[{"path":"C:/absolute.md"}]},
        q{"guides":[{"path":"/absolute.md"}]},
        q{"guides":[{"path":"a.md","title":null}]},
        q{"guides":[{"path":"a.md","icon":"missing"}]},
        q{"api":[{"path":"a.d","overview":"true"}]},
        q{"api":[{"path":"a.md"}]},
        q{"branch":""}, q{"project":{}}, q{"api":[{"path":"a.d","slug":"bad"}]}])
        assertThrown(parseConfig("{" ~ prefix ~ "," ~ bad ~ "}"));
    assertThrown(parseConfig("{" ~ prefix ~ "} {}"));
}
