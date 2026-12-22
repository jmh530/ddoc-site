# ddoc-site

Check the Markdown guides and D API documentation for a static site before
rendering it. The current command prints a list of source paths, destination
filenames and page titles. It does not generate or publish a finished site.

## Try it

Build with DUB and DMD, then check a project from this directory.

~~~sh
dub build
dub test
build/ddoc-site check examples/dfft.json --root ../dfft \
  --import build/mir-algorithm/source --import build/mir-core/source
~~~

On Windows the executable is `build/ddoc-site.exe`. The dfft example assumes
the local documentation prototype is present, including `site/intro.html`,
`site/README.md` and the two Mir import directories shown above. Use
`--compiler` with an absolute path to select a specific DMD executable.

## Start with one page

Save this as `ddoc-site.json` next to your README.

~~~json
{
    "name": "Example",
    "repository": "https://github.com/owner/example",
    "home": { "path": "README.md" }
}
~~~

Run `ddoc-site check` from that directory with the executable on your PATH.
You can also give the command a manifest path. The default project root is
the manifest's parent directory. A Markdown-only project needs no compiler
after the tool has been built.

## Add pages

The [example configurations](examples) show how to organize larger sites.
Use forward slashes in project-relative source paths. Keep the source files
inside the project root and avoid symbolic links.

| Field | Meaning |
| --- | --- |
| `name` | Display name of the project |
| `repository` | HTTPS URL of the source repository |
| `branch` | Source reference for future repository links, defaulting to `master` |
| `home` | Markdown page at `index.html` |
| `guides` | Ordered array of Markdown guides |
| `api` | Ordered array of D source files to document |
| `project` | Ordered array of other Markdown pages |

Each page needs a `path`. Set `title` to override the first Markdown heading
or D module name. Optional `icon` values are `home`, `terminal`, `wave`,
`layers`, `alert`, `box`, `plug`, `code`, `history` and `branch`.

- Guides and project pages default to their lowercase filename stem plus
  `.html`. Use `slug` to change the stem. For example, set `slug` to
  `preview` to publish `site/README.md` at `preview.html`.
- On the home page, use `intro` and `startAt` together to specify a custom
  HTML introduction and the ID of the level-two heading where the guide
  resumes. The checker verifies the file and heading.
- API pages use the full module name. For example, `posterior.mir` maps to
  `posterior.mir.html`. Set `overview` to `true` for a documented module that
  only reexports other modules.

The checker uses DMD's default HTML theme with three macro overrides. It
includes `source` by default. Repeat `--import` for other import directories.
Relative import paths resolve from the project root. For example, DPosterior
needs `mir/source` and `functional/source` as well as its Mir dependencies.
Use trusted projects and compiler inputs.

## Scope of the checks

The command checks the manifest, input files, titles, duplicate destinations,
API declaration IDs and local links between Ddoc pages. DMD names its output
after each source file, so two API sources with the same basename are rejected.
All checks must succeed before the page list is printed.

The JSON reader uses Phobos strict parsing. Repeated property names keep the
last value. The checker does not verify external URLs, Markdown links or
cross-page fragments. Those checks belong to the later rendering stage.
