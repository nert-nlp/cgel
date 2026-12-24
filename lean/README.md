# CGELBank annotation checks in Lean

This optional companion to the [CGELBank Annotation Manual v1.2](https://arxiv.org/abs/2305.17347v3)
makes structural rules executable and records which decisions require an annotator.
The Python validator and the treebank work without Lean.

## Run the checks

With Lean 4.28.0 installed (see `lean-toolchain`), run these commands from the repository root.
The scripts use a POSIX shell, awk, Lean and its standard library. They build in a temporary directory.

```sh
cd lean
./Manual/check.sh
./Manual/check.sh --audit Manual/fixtures/figure-b1.cgel
```

The first command after `cd` checks the proofs, examples, negative controls and references
in the [section index](Manual/coverage.tsv). The second prints diagnostics for a raw tree.
Paths start at zero and include every child. Exit 1 indicates an input or structural
failure, 2 indicates unresolved sharing in the absence of a failure, and 0 can still
include review items. The raw audit leaves linguistic readings unassessed.

## Examples for review

* **Inversion.** The fixture preserves the VP above *is* in Figure B.1.
  Look for `printedVP` at path `[0]`. The diagnostic is advisory in the raw audit.
  [The full test](Manual/ManualTests.lean) checks the alternative in Figure B.2
  against §§2.2.1 and 4.3. It puts the index on the bare auxiliary and preserves
  both fusion links.
* **Fusion.** [SharingTests](Manual/SharingTests.lean) restores the determiner
  branch across two Nom levels in (20). [Sharing](Manual/Sharing.lean) assumes
  that restored edges count towards branching limits. Under that assumption
  a shared modifier cannot join a Nom already containing a Head and a Mod.
  `Sharing.infer_iff` characterizes success as a unique valid assignment among
  the candidates from [Graph](Manual/Graph.lean). [Spine.reconstruct](Manual/Unique.lean)
  proves that every record passing `recordOK` has exactly one valid fusion
  graph, even when an analyst supplied the links. This result depends on
  counting restored edges towards the binary limit. It concerns a fixed
  primary tree and makes no uniqueness claim about the analysis of a string.
* **Independent checks.** [Independence](Manual/Independence.lean) gives
  ten inputs, each failing exactly one of the ten blocks in `recordOK`.
  Within the sharing block, validity already implies the depth check.
  Some examples use `native_decide` and rely on the Lean compiler.
* **Projection.** [CrossTests](Manual/CrossTests.lean) checks visible structure
  in 63 examples across chapters 3–5. Triangles stand for omitted interiors.
  Separate examples check the unary VP coordinates in Appendix A and reject
  an NP heading a VP even when the noun itself projects correctly.

## What a certificate establishes

[Readings](Manual/Readings.lean) defines the analyses an annotator can supply.
[FileAudit](Manual/FileAudit.lean) requires decisions at every position, evidence
for words and gaps, and acknowledgment of local review items. An ordinary reading
asserts that no special construction applies. Correct identification of readings,
lexical senses and attachment possibilities remains the annotator's responsibility.

[Source](Manual/Source.lean) also requires independent reference text and normalized
units. Given a successful check, `Source.certificate` proves that the output parses
back to the same typed records. The proofs concern the encoded rules. The correspondence
between those rules and the manual is open to linguistic review.
