module app;

import ddocsite.config : parseConfig;
import ddocsite.pages : planSite;
import ddocsite.render : writeSite;
import std.file : readText;
import std.getopt : getopt;
import std.path : dirName;
import std.stdio : stderr, writeln, writefln;

private enum usage = "Usage: ddoc-site check|build [manifest] [--output DIR] [--root DIR] [--compiler DMD]
                 [--import DIR]... [--string-import DIR]...

  --import DIR         Add a module import directory (-I) alongside source.
  --string-import DIR  Add a string import directory (-J). None are added by default.";

private int main(string[] args)
{
    string compiler = "dmd";
    string root;
    string output;
    string[] imports;
    string[] stringImports;
    string manifest = "ddoc-site.json";
    try
    {
        auto opts = getopt(args, "output", &output, "root", &root, "compiler", &compiler,
            "import", &imports, "string-import", &stringImports);
        if (opts.helpWanted)
        {
            writeln(usage);
            return 0;
        }
        if (args.length < 2 || args.length > 3 ||
            (args[1] != "check" && args[1] != "build"))
        {
            stderr.writeln(usage);
            return 2;
        }
        if ((args[1] == "build") != (output.length != 0))
        {
            stderr.writeln("Only build takes --output DIR, and it is required.");
            return 2;
        }
        if (args.length == 3)
            manifest = args[2];
        if (!root.length)
            root = dirName(manifest);
        auto site = parseConfig(readText(manifest));
        auto plan = planSite(site, root, compiler, imports, stringImports);
        if (args[1] == "build")
        {
            writeSite(site, plan, root, output);
            writefln("Built %s pages for %s in %s.", plan.pages.length, site.name, output);
            return 0;
        }
        foreach (page; plan.pages)
            writefln("%s\t%s\t%s", page.spec.path, page.output, page.title);
        writefln("Checked %s pages for %s.", plan.pages.length, site.name);
        return 0;
    }
    catch (Exception err)
    {
        stderr.writeln(manifest, ": ", err.msg);
        return 1;
    }
}
