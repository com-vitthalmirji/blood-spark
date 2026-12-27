#!/bin/bash
# Build the GitHub Pages site: README + GUIDE at the root, a live API reference
# at /api. Both are regenerated from the source Markdown and `blood map --docs`
# on every run; nothing here is hand-maintained, matching Blood's own "query
# live docs, do not copy an inventory into markdown" convention.
#
# set -o pipefail matters here: `blood map | awk | npx marked | wrap > file`
# would otherwise report success (wrap's own exit code) even if `blood map`
# itself failed partway through and produced nothing useful.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-site}"
repo="https://github.com/com-vitthalmirji/blood-spark"
# Pinned, not floating: a silent marked/mermaid upgrade should never be able to
# change the published site on an unrelated commit.
marked_version="18.4.4"
mermaid_version="13.0.0"

rm -rf "$out"
mkdir -p "$out/api"

wrap() {
  title="$1"
  nav="$2"
  cat <<HTML
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$title</title>
<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/github-markdown-css@5/github-markdown.min.css">
<style>
  body { box-sizing: border-box; min-width: 200px; max-width: 880px; margin: 0 auto; padding: 24px 45px 60px; }
  nav { margin-bottom: 24px; font-size: 14px; }
  nav a { margin-right: 16px; }
  .mermaid { text-align: center; }
</style>
</head>
<body class="markdown-body">
<nav>$nav</nav>
HTML
  cat
  cat <<HTML
<script type="module">
  import mermaid from "https://cdn.jsdelivr.net/npm/mermaid@${mermaid_version}/dist/mermaid.esm.min.mjs";
  mermaid.initialize({ startOnLoad: false });
  await mermaid.run({ querySelector: "code.language-mermaid" });
</script>
</body></html>
HTML
}

nav_guide='<a href="./">Guide</a><a href="api/">API</a><a href="'"$repo"'">Source</a>'
nav_api='<a href="../">Guide</a><a href="./">API</a><a href="'"$repo"'">Source</a>'

# Rewrite relative markdown links to the GitHub source tree: the published site
# only ships these two pages, not the rest of the repository. A link ending in
# "/" names a directory and needs /tree/, not /blob/. Leading "../" segments
# (docs/guide.md's own links, relative to its real file location) are stripped
# first so the result is root-relative before the repo URL is prepended.
rewrite_links() {
  perl -pe "
    s{\]\((?!https?://|#)(?:\.\./)*([^)]+/)\)}{](${repo}/tree/main/\$1)}g;
    s{\]\((?!https?://|#)(?:\.\./)*([^)]+)\)}{](${repo}/blob/main/\$1)}g;
  "
}

{ rewrite_links <README.md; echo; echo '---'; echo; rewrite_links <docs/guide.md; } \
  | npx -y marked@${marked_version} \
  | wrap "blood-spark" "$nav_guide" \
  > "$out/index.html"

blood map native/relation.blood native/main.blood --docs \
  | awk -f tools/format-api.awk \
  | npx -y marked@${marked_version} \
  | wrap "blood-spark API" "$nav_api" \
  > "$out/api/index.html"

echo "built $out/index.html and $out/api/index.html"
