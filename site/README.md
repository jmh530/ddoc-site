# ddoc-site

## Quick start

Install [DMD and DUB](https://dlang.org/download.html). The manifest below
uses the first level-one heading in `README.md` as the page title. If you're
starting in an empty directory, save this example as `README.md`.

~~~markdown
# Example

## Getting started

Welcome to the project.
~~~

Save the following as `ddoc-site.json` alongside `README.md`. Replace the
project name and repository URL with your own.

~~~json
{
  "name": "Example",
  "repository": "https://github.com/owner/example",
  "home": { "path": "README.md" }
}
~~~

Run both commands from the directory containing the manifest.

~~~sh
dub run ddoc-site -- check
dub run ddoc-site -- build --output build/site
~~~

Open `build/site/index.html` in a browser. If you used the example above,
search for **Getting started** to jump to that heading. For each new
build, choose an unused output directory.

## Add an API reference

List the D source files you want to document in the manifest's
[`api` array](../README.md#add-pages). The generator runs DMD to turn
each module's Ddoc comments into a reference page.

The [Thermometer manifest](../examples/basic/ddoc-site.json) combines a
guide with a [D module](../examples/basic/source/temperature.d). Build the
[standalone example](../README.md#build-and-try-it) and search for
`fahrenheit` to see how two overloads share a search result. For a larger
example, explore the [dfft documentation](https://jmh530.github.io/dfft/).

## Publish your site

Upload the entire output directory to a static host, including the
[license notices](../README.md#licensing). This site uses the generator
from the same checkout as its [manifest](../ddoc-site.json). See the
[GitHub Pages workflow](../.github/workflows/docs.yml) for the build and
deployment steps.
