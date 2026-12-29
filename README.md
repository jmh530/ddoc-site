# ddoc-site

Build a static documentation site from Markdown guides and Ddoc comments.
The generated pages include navigation, search, overload links and code
examples with copy buttons. Open the generated `index.html` directly or serve
the output directory from a static host.

Follow the [ddoc-site quick start](https://jmh530.github.io/ddoc-site/#quick-start)
to build your first site. Explore the [dfft documentation](https://jmh530.github.io/dfft/)
to see Markdown guides and a searchable Ddoc API reference in one site.

## Run with DUB

Install [DMD and DUB](https://dlang.org/download.html). From the directory
containing your [ddoc-site.json](#start-with-one-page), run the
[published package](https://code.dlang.org/packages/ddoc-site) directly.

~~~sh
dub run ddoc-site -- check
dub run ddoc-site -- build --output build/site
~~~

Open `build/site/index.html`. Use a new output directory for each build.
For reproducible builds, pin the version you tested, for example
`dub run ddoc-site@0.2.2 -- check`. See the [changelog](CHANGELOG.md)
for differences between releases.

In examples that start with `ddoc-site`, substitute `dub run ddoc-site --`
to use the published package.

## Build and try it

The test suite uses DMD 2.114.0 on Windows and Ubuntu. From this checkout,
build the generator and try the [standalone example](examples/basic).
DUB downloads the pinned dependencies on the first build.

~~~sh
dub build --compiler=dmd
./build/ddoc-site check examples/basic/ddoc-site.json
./build/ddoc-site build examples/basic/ddoc-site.json --output build/preview
~~~

In PowerShell, use `./build/ddoc-site.exe`. Open `build/preview/index.html`
and search for **Quick start** or **Get started**. Both lead to the same
heading. Choose a fresh output directory for each preview.

For use from other directories, copy the executable into a directory on
your PATH. It includes the site resources. API pages require DMD at
generation time. Pass `--compiler` with its absolute path if it is not on
your PATH. A Markdown-only site needs just the executable.

## Start with one page

Save this as `ddoc-site.json` next to your README. The example uses the
first level-one heading in `README.md` as the page title. If your README
has no level-one heading, set `title` in the `home` object.

~~~json
{
    "name": "Example",
    "repository": "https://github.com/owner/example",
    "home": { "path": "README.md" }
}
~~~

Run `ddoc-site check` from that directory. You can also give the command
a manifest path. The project root defaults to the manifest's parent
directory. Use `--root DIR` to point to a different project directory.

## Build the site

From your project directory, run the following with the executable on your PATH.

~~~sh
ddoc-site build --output build/site
~~~

The `build` command accepts the same manifest, project root, compiler and
import arguments as `check`. The output path is relative to the current
working directory. Choose a new directory for each build. The generator
validates the pages before publishing the directory and leaves existing
directories untouched.

The site embeds trusted Markdown and HTML from the project. Keep local
links relative to the source file. Links to published pages follow their
new filenames. Other existing project files and directories link to the
configured repository and branch using GitHub-style `blob` and `tree`
URLs. In a custom introduction, write page
links relative to the generated home page.

## Include images

Use a relative path from the file containing the image. For example, in
`docs/usage.md`, write `![Spectrum](plots/spectrum.svg)` to include
`docs/plots/spectrum.svg`. The build copies the file to
`assets/docs/plots/spectrum.svg` and rewrites the image URL.

The same rule applies to `<img src="...">` in Ddoc and custom HTML
introductions. Keep image files inside the project and avoid symbolic
links. Missing local images stop the build. External image URLs stay
unchanged. The generator does not collect CSS backgrounds or `srcset`
alternatives.

The executable includes the page template, styles, icons and a local
Prism 1.30.0 bundle (core, C-like, D, Bash, PowerShell and JSON).
Source examples remain readable without JavaScript. Search, highlighting
and copy controls run in the browser.

## Add pages

The [example configurations](examples/README.md) show how to organize larger sites.
Use forward slashes in project-relative source paths. Keep the source files
inside the project root and avoid symbolic links.

| Field | Meaning |
| --- | --- |
| `name` | Display name of the project |
| `repository` | HTTPS repository URL without a query or fragment. Trailing slashes are removed. |
| `branch` | Source reference for repository links, defaulting to `master` |
| `home` | Markdown page at `index.html` |
| `guides` | Ordered array of Markdown guides |
| `api` | Ordered array of D source files to document |
| `project` | Ordered array of other Markdown pages |

The header links to the overview and the first page of each nonempty
section. The sidebar lists the current section. On narrow screens the
navigation menu lists all pages.

On pages other than the overview, **On this page** lists level-two
headings and top-level API symbols in source order. Use `$(H2 ...)` in a
Ddoc module introduction to include a heading. Outlines with fewer than
two entries are omitted. API outlines and lists longer than eight entries
start collapsed. After you scroll past the outline, a compact toolbar
shows the current page and section. Choose **On this page** to jump to
another section. On narrow screens, use the page icon in the header.
Press Escape to close the menu.

Each page needs a `path`. Set `title` to override the first Markdown heading
or D module name. Optional `icon` values are `home`, `terminal`, `wave`,
`layers`, `alert`, `box`, `plug`, `code`, `history` and `branch`.

- Guides and project pages default to their lowercase filename stem plus
  `.html`. Use `slug` to change the stem. For example, set `slug` to
  `preview` to publish `site/README.md` at `preview.html`.
- On the home page, use `intro` and `startAt` together to specify a custom
  HTML introduction and the ID of the level-two heading where the guide
  resumes. The checker verifies the file and heading. The navigation menu labels
  that heading **Quick start**. Search accepts both names. Include any
  custom styles and scripts directly in the trusted HTML introduction.
- API pages use the full module name. For example, `posterior.mir` maps to
  `posterior.mir.html`. Set `overview` to `true` for a documented module that
  only reexports other modules. Set `hideAliases` to `true` to omit alias
  signatures on that page while keeping their descriptions and anchors.
  This is useful for generated aliases such as those in dfft.mir.

## Set import paths for API pages

Both `check` and `build` run DMD with its default HTML theme and three
macro overrides. Use trusted projects and compiler inputs.

- ddoc-site passes `-Isource` to DMD by default. Use `--import DIR`
  to add a module search path (`-I`).
- If a module reads a file at compile time with an expression such as
  `import("config.h")`, use `--string-import DIR` to add the directory
  containing that file (`-J`). ddoc-site adds no string import paths by
  default, even for `source` or directories listed with `--import`.

Repeat either option for additional directories. Use absolute paths or
paths relative to the project root. Quote paths that contain spaces.
If a directory supplies both modules and text files, pass it to both
options.

~~~sh
ddoc-site check --import "shared files" --string-import "shared files"
ddoc-site build --output build/site --import "shared files" --string-import "shared files"
~~~

## Scope of the checks

The command checks the manifest, input files, titles, duplicate destinations,
API declaration IDs and local links between Ddoc pages. DMD names its output
after each source file, so two API sources with the same basename are rejected.
All checks must succeed before the page list is printed.

The JSON reader uses Phobos strict parsing. Repeated property names keep the
last value. The build also checks local Markdown links, images, generated
page anchors and search destinations. External URLs are not fetched.

Each repeated heading gets its own anchor and search result at levels
two and three. Overloads of one API member share a search result. The
template reserves its own IDs, including `ddoc-site-main`,
`ddoc-site-sidebar` and `ddoc-site-results`.

## Development

To preview ddoc-site's own documentation, build the executable and run
`./build/ddoc-site build --output build/docs` from the checkout. Open
`build/docs/index.html`. The [manifest](ddoc-site.json) uses this README
as the user guide.

Run the following commands from the checkout after building the executable.
The last test uses Node.js 22 or later with no npm dependencies.

~~~sh
dub test --compiler=dmd
dmd -unittest -main -run examples/basic/source/temperature.d
node tests/site.mjs
~~~

The CLI test builds the standalone example in a temporary directory and
checks the generated links, images, overloads and search results. It also
tests module and string imports in a temporary D project. You can pass
the DMD executable path as its first argument. See the
[release checklist](RELEASING.md) for package validation.

## Licensing

ddoc-site uses the [Boost Software License 1.0](LICENSE). Your documentation
keeps its own license. When publishing a site, keep both notice files that
the generator writes alongside `index.html`:

- `ddoc-site-license.txt` covers the ddoc-site template, styles and scripts.
- `prism-license.txt` contains the [MIT license for Prism](resources/prism-license.txt).

The generator uses `arsd-official:dom` (Boost 1.0) to process HTML and
`commonmark-d` (MIT) to convert Markdown. When distributing the executable,
include [LICENSE](LICENSE), the [commonmark-d notice](resources/commonmark-d-license.md)
and the [Prism notice](resources/prism-license.txt). See
[site resources](resources/README.md) for the bundle contents and sources.
