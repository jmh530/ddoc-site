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
    site.repository = value(v, "$", "repository", true);
    enforce(site.repository.startsWith("https://") && site.repository.length > 8 &&
        !"/?#".canFind(site.repository[8]) && !site.repository.canFind(' '),
        "$.repository must start with https:// and include a host");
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
