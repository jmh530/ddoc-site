# Changelog

See [GitHub Releases](https://github.com/jmh530/ddoc-site/releases) for
published versions. The latest entry may describe a pending release.

## 0.3.0

- Use `--string-import DIR` with `check` and `build` to pass a string import
  directory to DMD (`-J`). Repeat the option for additional directories.
- Follow the [quick start](https://jmh530.github.io/ddoc-site/#quick-start)
  on the new ddoc-site documentation site.

Existing manifests and commands work unchanged. If a directory supplies
both modules and text files, pass it to both `--import` and `--string-import`.

## 0.2.2

- Keep focused links and their outlines visible in wide tables when
  navigating with Tab or Shift+Tab. Only the table scrolls horizontally.

## 0.2.1

- Keep keyboard focus visible below the sticky header and article toolbar
  when moving backward through code blocks and tables with Shift+Tab.

## 0.2.0

- The header links to each configured section. The desktop sidebar lists
  only pages in the current section and disappears on the overview page.
  The mobile menu still lists all pages.
- A collapsible **On this page** outline replaces the right sidebar.
  API outlines and lists with more than eight entries start collapsed.
  Use `$(H2 ...)` in a Ddoc module introduction to include a heading.
- After you scroll past the outline, a compact toolbar shows the current
  section. On narrow screens, the page icon in the header opens the outline.
- Wide tables scroll within the article. Edge shadows indicate more
  content, and navigation links are easier to tap on small screens.

Existing manifests work unchanged. Rebuild your site to use the new
layout. If your introduction styles the generated header or sidebars,
check those styles against the new layout.

## 0.1.0

Initial release. Use `check` to validate a JSON manifest and its inputs,
then `build` to generate a static site from Markdown and Ddoc. Sites
include search, overload links, syntax highlighting and local assets.
