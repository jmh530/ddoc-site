# Releasing ddoc-site

Review the changes since the previous tag. Update the [changelog](CHANGELOG.md)
with the new version, user-visible changes and any migration steps.
Replace `X.Y.Z` below with the version being tested.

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

## Test the package

In a temporary `DUB_HOME`, register the checkout with
`dub add-local /absolute/path/to/ddoc-site X.Y.Z`. Keep the same
`DUB_HOME` and run these commands from a copy of `examples/basic`
outside the checkout with no existing `site` directory.

~~~sh
dub run ddoc-site@X.Y.Z -- check
dub run ddoc-site@X.Y.Z -- build --output site
~~~

Confirm that `site` contains `index.html`, `usage.html` and `temperature.html`.

## Publish

1. Confirm that Windows and Ubuntu CI pass on the tested commit and
   that the changelog entry matches the version you plan to tag.
2. Publish a GitHub release tagged `vX.Y.Z` at that commit. Include the
   changelog entry and the versioned DUB command in the release notes.
3. Once the version appears on [DUB](https://code.dlang.org/packages/ddoc-site),
   repeat both package commands from a fresh example copy with a new
   `DUB_HOME`. Skip `dub add-local` so the test uses the published package.
