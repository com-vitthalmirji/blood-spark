#!/bin/sh
# Push the updated Homebrew formula to a release branch for a maintainer to open as a PR.
# main accepts changes only through pull requests, and CI does not run on a pull request
# opened with the workflow token, so the workflow stops at the branch.
# Usage (in CI, from a checkout of main): packaging/publish-formula.sh TAG DIST_DIRECTORY
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
tag=$1
dist=$(cd "$2" && pwd)
branch=release/homebrew-$tag
cd "$root"

sh packaging/update-formula.sh "$tag" "$dist"
if git diff --quiet -- Formula/bspark.rb; then
    echo "Formula/bspark.rb already matches $tag"
    exit 0
fi

git add Formula/bspark.rb
git -c user.name="github-actions[bot]" \
    -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
    commit -q -m "docs: update the Homebrew formula for $tag [skip release]"
# The branch belongs to this script, so a rerun of the same release replaces it.
git push --force origin "HEAD:refs/heads/$branch"

url=${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-com-vitthalmirji/blood-spark}/compare/main...$branch?expand=1
echo "::notice title=Homebrew formula needs a pull request::$url"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    printf '\nHomebrew still serves the previous release. [Open the formula pull request](%s).\n' "$url" >> "$GITHUB_STEP_SUMMARY"
fi
