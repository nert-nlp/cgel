import Manual.Format

open Bank Bank.Format

def requireTrue (b : Bool) (msg : String) : IO Unit :=
  unless b do throw (IO.userError msg)

def unpack {α : Type} : Except String α → IO α
  | .ok x => pure x
  | .error e => throw (IO.userError e)

def roundTrip (src : String) : IO (List Record) := do
  let rs ← unpack (Bank.Format.read src)
  let out ← unpack (write rs)
  let again ← unpack (Bank.Format.read out)
  requireTrue (sameFile rs again) "changed fields"
  requireTrue ((← unpack (write again)) == out) "unstable canonical form"
  return rs

-- Manual v1.2, Fig. B.1, p. 83. Preserve the printed VP over V_aux.
def figure : Record :=
  let np := fun t => branch .NP [head (branch .Nom [head t])]
  let aux := Tree.word .Vaux {text := some "is", lemma := some "be", xpos := some "VBZ"} {}
  let front := Tree.node (ph .VP) [head aux] {idx := some "x"}
  let subj := branch .NP [head (branch .Nom [edge .DetHead (branch .DP [head (leaf .D "that")])])]
  let what := Tree.node (ph .NP) [head (branch .Nom [head (leaf .Npro "what")])] {idx := some "y"}
  let last := Tree.word .N {text := some "WH-movement", after := ["?"],
                              subtokens := [.token "WH", .token "-", .token "movement"]} {}
  let call := Tree.word .V {text := some "call", xpos := some "VBP"} {}
  let vp := branch .VP [head call, edge .ObjDir (.gap {idx := some "y"}), edge .ObjInd (np last)]
  let rel := branch .ClauseRel [edge .HeadPrenucleus what,
    head (branch .ClauseRel [edge .Subj (np (leaf .Npro "you")), head vp])]
  let pred := branch .NP [head (branch .Nom [edge .Mod rel])]
  let mainVP := branch .VP [head (.gap {idx := some "x"}), edge .PredComp pred]
  ⟨["# sent_id = Tree IsThatWhatYouCall-0", "# sent_num = 4",
    "# text = Is that what you call WH-movement?", "# sent = is that -- what you call -- WH-movement"],
   branch .Clause [edge .Prenucleus front, head (branch .Clause [edge .Subj subj, head mainVP])]⟩

def main (args : List String) : IO Unit := do
  let rs ← roundTrip (← IO.FS.readFile "Manual/fixtures/figure-b1.cgel")
  requireTrue (sameFile rs [figure]) "Figure B.1 mismatch"
  let src := "# extra = é\r\n(NP+PP :note \"\\\"α\\\\\" :Obj+Mod/Comp (N :p \"(\" :t \"a-b\" :subt \"a\" :subp \"-\" :subt \"b\" :p \")\" :p \".\"))\r\n\r\n(N_pro :correct \"he\" :p \"!\")\n(N :t \"x\" :correct \"\")"
  let w := Tree.word .N {text := some "a-b", before := ["("], after := [")","."],
                              subtokens := [.token "a",.punct "-",.token "b"]} {}
  let role := Role.nonce ⟨.Obj,[]⟩ ⟨.Mod,[.Comp]⟩ []
  let t := Tree.node (.nonce (.phrase .NP) (.phrase .PP) []) [(role,w)] {note := some "\"α\\"}
  requireTrue (sameFile (← roundTrip src) [⟨["# extra = é"],t⟩,
    ⟨[],.word .Npro {text := none, correct := some "he", before := ["!"]} {}⟩,
    ⟨[],.word .N {text := some "x", correct := some ""} {}⟩]) "feature mismatch"
  for bad in ["", "# header", "(Alien)", "(NP :Bad (GAP))", "(GAP :t \"x\")",
      "(N :t \"x\" :t \"y\")", "(N :t \"x\" :bad \"y\")", "(N :t \"\\q\")",
      "(N :t \"x\" :Head (GAP))", "(NP :Head (GAP)", "(GAP))", "(GAP) junk"] do
    if let .ok _ := Bank.Format.read bad then throw (IO.userError s!"accepted {bad}")
  if let .ok _ := write [⟨[],.triangle (ph .NP) "hidden" {}⟩] then
    throw (IO.userError "serialized triangle")
  IO.println "Appendix B passed (Fig. B.1, features, malformed inputs, triangle rejection)"
  for path in args do
    let records ← roundTrip (← IO.FS.readFile path)
    IO.println s!"{path} passed ({records.length} records)"
