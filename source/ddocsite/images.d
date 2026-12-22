/** Collect referenced local images before writing the staged output. */
module ddocsite.images;

import arsd.dom : Element;
import ddocsite.links : external, projectPath, urlPath;
import ddocsite.pages : inputFile;
import std.exception : enforce;
import std.file : copy, mkdirRecurse;
import std.path : buildPath, dirName;
import std.string : indexOfAny, toLower;

package struct Images
{
    private string[string] sources;
    private string[string] spellings;

    void collect(Element article, string origin, string root)
    {
        foreach (img; article.querySelectorAll("img[src]"))
        {
            auto src = img.getAttribute("src");
            if (external(src))
                continue;
            auto end = src.indexOfAny("?#");
            auto path = end < 0 ? src : src[0 .. end];
            auto source = projectPath(origin, path);
            auto key = source.toLower;
            if (auto prior = key in spellings)
                enforce(*prior == source, "Image name collision: " ~ *prior ~ " and " ~ source);
            else
            {
                spellings[key] = source;
                sources[source] = inputFile(root, source, origin ~ " image");
            }
            img.setAttribute("src", "assets/" ~ urlPath(source) ~ src[path.length .. $]);
        }
    }

    void writeTo(string stage)
    {
        foreach (name, file; sources)
        {
            auto target = buildPath(stage, "assets", name);
            mkdirRecurse(dirName(target));
            copy(file, target);
        }
    }
}
