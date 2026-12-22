# Example sites

Start with [Thermometer](basic/ddoc-site.json). It has a custom introduction,
a Markdown guide with an SVG and a D module with two overloads. It works
from this checkout without any other repositories. See the
[build instructions](../README.md#build-and-try-it).

## Optional library examples

The other manifests describe separate projects. They can change as those
projects evolve. Use a matching checkout of each library. The automated
tests do not depend on them.

The following example assumes you are in the ddoc-site checkout, with
dfft, mir-algorithm and mir-core in sibling directories. The dfft checkout
must include `site/intro.html` and `site/README.md`.

~~~sh
./build/ddoc-site build examples/dfft.json --root ../dfft --output build/dfft-preview --import ../mir-algorithm/source --import ../mir-core/source
~~~

For the other libraries, change the manifest, root and output directory.
Keep the two Mir imports and add each path below with a separate `--import`.
Relative imports start at the selected library root. Absolute paths work too.

| Manifest | Example root | Additional import paths |
| --- | --- | --- |
| [dfft](dfft.json) | `../dfft` | None |
| [DPosterior](dposterior.json) | `../dposterior` | `mir/source`, `functional/source` |
| [DStan](dstan.json) | `../dstan` | `../dposterior/source` |
| [CmdStanD](cmdstand.json) | `../cmdstand` | `mir/source` |

These examples were checked with mir-algorithm 3.22.5 and mir-core 1.7.4.
Use the versions expected by your library checkout.
