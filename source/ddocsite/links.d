/** URL rules shared by page discovery, rendering and final validation. */
module ddocsite.links;

import std.algorithm : canFind, startsWith;
import std.ascii : isAlpha, isAlphaNum;
import std.exception : enforce;
import std.path : buildNormalizedPath, dirName;
import std.string : replace;
import std.uri : decodeComponent, encodeComponent;

// A colon in a query or fragment does not identify a scheme.
package bool external(string url)
{
    if (url.startsWith("//"))
        return true;
    if (!url.length || !isAlpha(url[0]))
        return false;
    foreach (c; url[1 .. $])
    {
        if (c == ':')
            return true;
        if (!isAlphaNum(c) && !"+-.".canFind(c))
            break;
    }
    return false;
}

package string projectPath(string origin, string path)
{
    auto decoded = decodeComponent(path);
    enforce(decoded.length && !decoded.startsWith("/") && !decoded.canFind('\\') &&
        !decoded.canFind(':') && !decoded.canFind('\0'), origin ~ " has an invalid local path: " ~ path);
    auto source = buildNormalizedPath(dirName(origin), decoded).replace("\\", "/");
    enforce(source != ".." && !source.startsWith("../", "/"),
        origin ~ " links outside the project: " ~ path);
    return source;
}

package string urlPath(string source)
{
    return encodeComponent(source).replace("%2F", "/");
}

unittest
{
    import std.exception : assertThrown;
    foreach (url; ["//example.org", "mailto:a@b", "https://example.org", "a+1.b-c:ok"])
        assert(external(url));
    foreach (url; ["", "a.md#x:y", "a.md?q=x:y", "#x:y", "a/b:c", "1:foo"])
        assert(!external(url));
    assert(projectPath("docs/start.md", "../plot%201.svg") == "plot 1.svg");
    assert(urlPath("graphs/plot #1.svg") == "graphs/plot%20%231.svg");
    assertThrown(projectPath("README.md", "%2E%2E/secret"));
}
