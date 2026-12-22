# Releasing ddoc-site

The first planned release is **0.1.0**. It provides the `check` and `build`
commands, JSON manifests, Markdown and Ddoc pages, local assets and search.
The manifest and generated HTML may evolve during the 0.x series.

## Validate a candidate

1. Start from a clean checkout with a fresh `DUB_HOME`. Run the
   [build](README.md#build-and-try-it) and [development checks](README.md#development)
   on Windows and Ubuntu. Confirm `dub.selections.json` is unchanged.
2. Run `dub build --build=release --compiler=dmd` and repeat the CLI test.
   Open the example directly from disk and check the search, theme and
   overload links. Preview it through a static server as well.
3. Check the [resource notices](resources/README.md) against the selected
   versions. Include the notices listed in the [README](README.md#licensing)
   in any executable distribution.
4. Test the package from outside the checkout. In a temporary DUB home,
   use `dub add-local /absolute/path/to/ddoc-site 0.1.0` and run the command
   below from a copy of `examples/basic` with no existing `site` directory.

~~~sh
dub run ddoc-site@0.1.0 -- build --output site
~~~

Check that the three pages are in the example's `site` directory.

## Publish

After the repository is public and hosted CI passes on the intended commit,
confirm the package name is available and follow the
[DUB publishing guide](https://dub.pm/dub-guide/publishing/). Register
the repository and publish the version tag `v0.1.0` on the tested commit.
DUB takes the package version from the tag.

After indexing, repeat the example with a new DUB home and no local
registration. Publish the tested command and any compatibility notes
with the release.
