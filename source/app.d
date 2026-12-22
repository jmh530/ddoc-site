module app;

import ddocsite.config : parseConfig;
import ddocsite.pages : planSite;
import std.file : readText;
import std.getopt : getopt;
import std.path : dirName;
import std.stdio : stderr, writeln, writefln;

private enum usage = "Usage: ddoc-site check [manifest] [--root DIR] [--compiler DMD] [--import DIR] ...";

private int main(string[] args)
{
    string compiler = "dmd";
    string root;
    string[] imports;
    string manifest = "ddoc-site.json";
    try
    {
        auto opts = getopt(args, "root", &root, "compiler", &compiler, "import", &imports);
        if (opts.helpWanted)
        {
            writeln(usage);
            return 0;
        }
        if (args.length < 2 || args[1] != "check" || args.length > 3)
        {
            stderr.writeln(usage);
            return 2;
        }
        if (args.length == 3)
            manifest = args[2];
        if (!root.length)
            root = dirName(manifest);
        auto site = parseConfig(readText(manifest));
        auto plan = planSite(site, root, compiler, imports);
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
