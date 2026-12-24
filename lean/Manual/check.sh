#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
mkdir -p "$out/Manual"
export LEAN_PATH="$out"
for unit in Manual/Core Manual/Nonce Manual/Format Manual/Lexicon Manual/NumeralLaws Manual/Links Manual/Constructions Manual/Gaps Manual/Coordination Manual/Misc Manual/Graph Manual/Taxonomy Manual/CoordContext Manual/Dependency Manual/Attachment Manual/Branching Manual/Sharing Manual/Lexical Manual/Orthography Manual/Packaging Manual/Ellipsis Manual/Projection Manual/Surface Manual/Document Manual/Readings Manual/Conformance Manual/FileAudit Manual/Source Manual/Spine Manual/Unique Manual/Independence; do
  lean -DwarningAsError=true -o "$out/$unit.olean" "$unit.lean"
done
if [ "${1-}" = --audit ]; then
  shift
  lean -DwarningAsError=true --run Manual/Audit.lean "$@"
  exit
fi
lean -DwarningAsError=true --run Manual/Audit.lean Manual/fixtures/figure-b1.cgel >/dev/null
for unit in Manual/Tests Manual/LexicalTests Manual/Chapter3Tests Manual/PackagingTests Manual/SharingTests Manual/Chapter4Tests Manual/DependencyTests Manual/Chapter5Tests Manual/BranchingTests Manual/CoordContextTests Manual/Chapter6Tests Manual/EllipsisTests Manual/OrthographyTests Manual/SourceTests Manual/CrossTests; do
  lean -DwarningAsError=true -o "$out/$unit.olean" "$unit.lean"
done
# Resolve every ledger reference in the same build as the example checks.
{
  for module in Source Taxonomy PackagingTests SharingTests Chapter3Tests LexicalTests CrossTests; do
    echo "import Manual.$module"
  done
  awk -F '\t' 'NR > 1 {
    if (NF != 6 || seen[$1]++ || ($4 == "conditional" && !$5)) exit 1
    n = split($5, names, " ")
    for (i = 1; i <= n; i++) if (!ref[names[i]]++) print "#check Bank." names[i]
  } END { if (NR != 115) exit 1 }' Manual/coverage.tsv
} > "$out/Ledger.lean"
lean -DwarningAsError=true "$out/Ledger.lean" > "$out/ledger.log" || {
  cat "$out/ledger.log"
  exit 1
}
lean -DwarningAsError=true --run Manual/FormatTests.lean "$@"
lean -DwarningAsError=true --run Manual/ManualTests.lean
