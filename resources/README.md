# Site resources

The page template, book mark, SVG symbols, styles and site scripts are
part of ddoc-site and use the [project license](../LICENSE). The symbol
IDs in `icons.svg` are also used by the template and page configuration.

## Prism

`prism.js` contains six minified components from the
[Prism 1.30.0 npm package](https://www.npmjs.com/package/prismjs/v/1.30.0).
To reproduce it, keep the version and license comment on the first line.
Join the following files from `components/` in order, trimming each file
and separating consecutive files with a semicolon and a newline.

1. `prism-core.min.js`
2. `prism-clike.min.js`
3. `prism-d.min.js`
4. `prism-bash.min.js`
5. `prism-powershell.min.js`
6. `prism-json.min.js`

When updating Prism, copy the package's `LICENSE` to `prism-license.txt`
and check the version and language list in the main README.

## Generator dependencies

`commonmark-d-license.md` is the MIT notice from `commonmark-d` 1.0.10.
Keep it with binary distributions. The generator also uses the Boost-licensed
DOM, character encoding and core modules from `arsd-official` 12.1.3.
Neither D package is needed in the browser.
