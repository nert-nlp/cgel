import Manual.Source

open Bank Bank.Graph Bank.Manual
namespace Integration

def expect (ok : Bool) (msg : String) : IO Unit :=
  unless ok do throw (IO.userError msg)

def checks (t : Tree) (rs : List Reading) (p : Path := []) :=
  passes t {assessments := [⟨p,some rs⟩]}

def nom (s : String) := branch .Nom [head (leaf .N s)]
def np (s : String) := branch .NP [head (nom s)]
def dp (s : String) := branch .DP [head (leaf .D s)]
def wrap (m t : Tree) := Tree.node t.cat [edge .Marker m,head t] {}
def group (ts : List Tree) := Tree.node (.one .coordination) (ts.map (edge .Coordinate)) {}

-- Expanded controls for (28), its footnote and (37). Supply lexical
-- analyses independently of the parsed tags and lemmas.
def package (id : String) (t : Tree) (host : Path) (k : Reading) : Submission :=
  let choices := (positions t).map fun x =>
    let d : Decision := if x.path == host then .applies k [] else match x.tree with
      | .word _ w _ =>
        let form := w.text.getD ""
        let m : MorphEvidence := match form with
          | "looks" => ⟨"look",some "VBZ",none⟩
          | "401" | "300" => ⟨form,some "CD",none⟩
          | "feeling" => ⟨"feel",some "VBG",none⟩
          | "consider" => ⟨"consider",some "VBP",none⟩
          | "him" => ⟨"he",none,none⟩
          | "be" => ⟨"be",some "VB",none⟩
          | "was" => ⟨"be",some "VBD",none⟩
          | "touched" => ⟨"touch",some "VBN",none⟩
          | _ => ⟨form,none,none⟩
        .applies (.morphology m) []
      | _ => .ordinary
    (⟨x.path,d,pending t x.path⟩ : Assignment)
  ⟨id,choices,none⟩

def run : IO Unit := do
  let .ok [d,c,p] := Bank.Format.read (← IO.FS.readFile "Manual/fixtures/packaging.cgel")
    | throw (IO.userError "packaging parse")
  let direct := package "direct" d.tree [1] (.predicationAt .direct [2])
  let cat := package "catenative" c.tree [1] (.predicationAt .catenative [2,0,1,1])
  let pass := package "passive" p.tree [1,1,0] (.passiveAt [[2]] [[1]])
  expect (fileOK [d,c,p] [direct,cat,pass]) "packaging file"
  expect (!fileOK [c] [package "catenative" c.tree [1] (.predicationAt .direct [2])] &&
    !fileOK [p] [package "passive" p.tree [1,1,0] (.passive 1 true)] &&
    !fileOK [p] [package "passive" p.tree [1,1,0] (.passiveAt [[1]] [[2]])])
    "predicate and passive positions"
  let .ok [r89,r90,r91,r92,money,face] := Bank.Format.read
    (← IO.FS.readFile "Manual/fixtures/orthography.cgel") | throw (IO.userError "orthography parse")
  let a89 := package "substitution" r89.tree [0,0,0] (.morphology ⟨"we",none,some "our"⟩)
  let a90 := package "insertion" r90.tree [0,0,0] (.analysis ⟨.Npro,"he",.ordinary,some "he"⟩)
  let a91 := package "extra" r91.tree [0,0] (.correction .extra)
  let a92 := package "punctuation" r92.tree [0] (.analysis ⟨.V,"microwave",.verb .pastParticiple,none⟩)
  let amount := package "currency" money.tree [] (.currency ["over","300"] "$")
  let reaction := package "emoji" face.tree [1] (.emoji "🙂")
  for (r,s) in [(r89,a89),(r90,a90),(r91,a91),(r92,a92),(money,amount),(face,reaction)] do
    expect (fileOK [r] [s]) ("orthography " ++ s.id)
  expect (fileOK [r89,r90,r91,r92,money,face] [a89,a90,a91,a92,amount,reaction] &&
    !fileOK [r89] [package "substitution" r89.tree [0,0,0] (.morphology ⟨"out",none,some "our"⟩)] &&
    !fileOK [r90] [package "insertion" r90.tree [0,0,0] (.correction .extra)] &&
    !fileOK [r91] [package "extra" r91.tree [0,0] (.morphology ⟨"the",none,some ""⟩)] &&
    !fileOK [money] [package "currency" money.tree [] (.currency ["300"] "$")] &&
    !fileOK [face] [package "emoji" face.tree [1,0] (.emoji "🙂")]) "orthography controls"
  -- §2.5.4. Synthetic, fully expanded input tests both slash orders.
  let raw := "(VP :Head (V :t \"gave\" :xpos \"VBD\" :l \"give\") :Obj+PredComp/Comp (Coordination " ++
    ":Coordinate (NP+AdjP :Obj (NP :Head (Nom :Head (N :t \"A\"))) :PredComp (AdjP :Head (Adj :t \"new\"))) " ++
    ":Coordinate (NP+PP :Marker (Coordinator :t \"and\") :Head (NP+PP " ++
    ":Obj (NP :Head (Nom :Head (N :t \"B\"))) :Comp (PP :Head (P :t \"away\"))))))"
  let .ok [mixed] := Bank.Format.read raw | throw (IO.userError "nonce parse")
  let .ok [rev] := Bank.Format.read (raw.replace "PredComp/Comp" "Comp/PredComp")
    | throw (IO.userError "nonce control")
  expect (checks mixed.tree [.rightNonce] [1] && !checks rev.tree [.rightNonce] [1])
    "ordered composite roles"
  let .ok [b] := Bank.Format.read (← IO.FS.readFile "Manual/fixtures/figure-b1.cgel")
    | throw (IO.userError "B.1 parse")
  let .ok [h] := Document.validate [b] | throw (IO.userError "B.1 headers")
  expect (!Document.ordered [h,h]) "duplicate ID"
  expect (!Document.ordered [h,{h with id := "other", number := 3}]) "order"
  expect (Document.ordered [h,{h with id := "other", number := 5}]) "order control"
  expect (!Document.agrees {h with sent := h.sent.replace "--" ""} b.tree) "gap loss"
  for hs in [b.headers.tail,b.headers ++ ["# text = extra"],["# broken"]] do
    if let .ok _ := Document.decode hs then throw (IO.userError "bad metadata")
  let det : Arc := ⟨[1,0],.simple .Det,[1,0,0,0]⟩
  let rel : Arc := ⟨[1,1,1,0],.simple .Head,[1,1,1,0,0,0]⟩
  expect (automatic b.tree == some [det,rel]) "B.1 extra branches"
  expect ((arcs b.tree [det,rel]).contains ⟨[1,0,0],.simple .Head,det.child⟩ &&
    (arcs b.tree [det,rel]).contains ⟨[1,1,1,0,0],.simple .Prenucleus,rel.child⟩) "primary"
  expect (!resolves b.tree [rel,det] && !ranked [⟨[1],.simple .Head,[]⟩]) "invalid branches"
  -- Figure B.1 and the corresponding diagram B.2 disagree on a VP.
  -- Make a separate control. Keep the parsed fixture untouched.
  let .node c [(.simple .Prenucleus,.node _ [(.simple .Head,.word .Vaux w _)] ix),body] info := b.tree
    | throw (IO.userError "B.1 front")
  let bare := Tree.node c [edge .Prenucleus (.word .Vaux w ix),body] info
  expect ((Bank.Manual.inspect b.tree).projection == [([0],.printedVP)] &&
    !checks b.tree [.sai] && !checks b.tree [.lexical .D "that"] (det.child ++ [0]))
    "printed VP must remain visible"
  expect (checks bare [.sai] && checks bare [.projectionCase .inverted] [0] &&
    Document.agrees h bare && automatic bare == some [det,rel]) "B.2 control"
  let inv : Reading := .gapWitness ⟨[0],[1],.Head,.auxiliary⟩
  let fused : Reading := .gapWitness ⟨rel.child,[1,1,1,0,0,1],.ObjDir,.fusedRelative⟩
  expect (checks bare [inv] [1,1,0] && checks bare [fused] [1,1,1,0,0,1,1,1] &&
    !checks bare [fused] [1,1,0] && !checks bare [.gapWitness ⟨[0],[1],.Obj,.auxiliary⟩] [1,1,0])
    "B.2 gap endpoints"
  let annotate := fun (includeInv : Bool) => (positions bare).map fun x =>
    let d : Decision := match x.tree with
      | .word .Vaux _ _ => .applies (.morphology ⟨"be",some "VBZ",none⟩) []
      | .word .V _ _ => .applies (.morphology ⟨"call",some "VBP",none⟩) []
      | .word _ tok _ => .applies (.morphology ⟨tok.text.getD "",none,none⟩) []
      | _ => if x.tree.cat != .one .gap then .ordinary else
        if x.path != [1,1,0] then .applies fused [] else
        if includeInv then .applies inv [] else .ordinary
    (⟨x.path,d,pending bare x.path⟩ : Assignment)
  let submitted := fun flag => fileOK [{b with tree := bare}] [⟨h.id,annotate flag,none⟩]
  let reference : Source.Reference := ⟨"Tree IsThatWhatYouCall-0",4,
    "Is that what you call WH-movement?",
    [.word "is",.word "that",.gap,.word "what",.word "you",.word "call",.gap,
      .word "WH-movement" [.token "WH",.token "-",.token "movement"],.punctuation "?"]⟩
  let subs : List Submission := [⟨h.id,annotate true,none⟩]
  let .ok canonical := Bank.Format.write [{b with tree := bare}]
    | throw (IO.userError "B.2 serialization")
  let verify := fun (input : String) (ref : Source.Reference) =>
    match Source.certify input subs [ref] with | .ok _ => true | _ => false
  let resplit := canonical.replace ":subt \"WH\" :subt \"-\"" ":subt \"W\" :subt \"H-\""
  let .ok [resplitTree] := Bank.Format.read resplit | throw (IO.userError "resplit")
  expect (verify canonical reference && !verify canonical {reference with number := 5} &&
    !verify canonical {reference with text := "is that what you call WH-movement?"} &&
    !verify (canonical.replace "Is that" "Is  that") reference &&
    !verify (canonical.replace "Is that" "Was that") reference &&
    !verify (canonical.replace ":subt \"WH\"" ":subt \"WX\"") reference &&
    !verify resplit reference && fileOK [resplitTree] subs) "exact source and external segmentation"
  let invalidText := {b with tree := bare,headers := b.headers.map (·.replace "Is that" "Was that")}
  expect (!fileOK [invalidText] subs && !Source.file [{b with tree := bare}] subs [] &&
    !Source.file [{b with tree := bare}] subs [reference,reference]) "text and source coverage"
  expect (Sharing.infer bare == some [det,rel] &&
    fileOK [{b with tree := bare}] [⟨h.id,annotate true,some [det,rel]⟩] &&
    !fileOK [{b with tree := bare}] [⟨h.id,annotate true,some [rel,det]⟩])
    "B.2 shared nodes in record order"
  expect (submitted true && !submitted false) "every gap needs evidence"
  expect (!passes bare {} && !passes bare {assessments := [⟨[],none⟩]} &&
    !checks bare [] && !checks bare [.lexical .D "that"] [99] &&
    !checks bare [.lexical .D "that",.lexical .N "that"] (det.child ++ [0])) "unassessed or failed"
  let unindexed := Tree.node c [edge .Prenucleus (.word .Vaux w {}),body] info
  expect (Projection.issues unindexed == [([0],.unlinkedAux)]) "unlinked auxiliary"
  let single := branch .VP [head (.word .Vaux {text := some "will",xpos := some "MD"} {})]
  let marked := wrap (leaf .Coordinator "or") single
  let auxs := Tree.node (.one .coordination) [edge .Coordinate single,edge .Coordinate marked] ix
  let fronted := Tree.node c [edge .Prenucleus auxs,body] info
  expect (checks fronted [.sai] && checks fronted [.projectionCase .coordinateVP] [0,0,0] &&
    checks fronted [.projectionCase .coordinateVP] [0,1,1,0])
    "coordinated auxiliary VPs in inversion"
  let direct := branch .VP [edge .Marker (leaf .Coordinator "or"),
    head (.word .Vaux {text := some "will",xpos := some "MD"} {})]
  expect (Projection.issues (group [single,direct]) == [([1],.missingInnerVP)] &&
    (Projection.issues (group [single,marked])).isEmpty) "marked coordinate requires VP layer"
  -- (85) Whether is lexical only in this coordination context.
  let why := branch .AdvP [head (leaf .Adv "why")]
  let wh := group [leaf .Sdr "whether",wrap (leaf .Coordinator "and") why]
  let inner := branch .Clause [head single]
  let makeWh := fun r => branch .Clause [(r,wh),head inner]
  expect (checks (makeWh Coord.whetherRole) [.whether] [0] &&
    !checks (makeWh (.simple .Marker)) [.basic] [0] &&
    !(Coord.issues (makeWh (.simple .Marker))).isEmpty &&
    !checks wh [.located .rootGroup]) "whether context"
  let init := wrap (leaf .Coordinator "but") (np "Kim")
  let supplementary := branch .NP [head (nom "Pat"),edge .Supplement init]
  expect (checks init [.located .initial] && !checks init [.located .supplement] &&
    checks supplementary [.located .supplement] [1] &&
    !checks supplementary [.initialMarker] [1] &&
    checks (group [np "Pat",init]) [.located .coordinate] [1])
    "same marked phrase at root, supplement and coordinate"
  let neg := branch .AdvP [edge .Mod (branch .AdvP [head (leaf .Adv "not")]),head (leaf .Adv "only")]
  let contrast := fun m => group [branch .Clause [edge .Mod m,head single],
    wrap (leaf .Coordinator "but") inner]
  expect (checks (contrast neg) [.notOnly [] false] &&
    !checks (contrast why) [.notOnly [] false]) "not only requires negative modifier"
  let flatName := Tree.node (.one (.lex .N))
    (["Osama","bin","Laden"].map fun s => edge .Flat (leaf .N s)) {}
  let fullName := branch .NP [head (branch .Nom [head flatName])]
  expect (checks fullName [.flat .N] [0,0] && checks fullName [.projectionCase .flat] [0,0,1] &&
    checks fullName [.projectionCase .ordinary] [0,0]) "inner and outer flat projections"
  let quoted := branch .VP [head (.word .V {text := some "Let",xpos := some "VB"} {}),
      edge .Obj (leaf .Npro "It"),edge .Comp (branch .Clause [head (branch .VP
        [head (.word .Vaux {text := some "Be",xpos := some "VB"} {})])])]
  let titleNom := branch .Nom [edge .Compounding quoted]
  let title := branch .NP [head titleNom]
  expect (checks title [.title [ph .VP]] && checks title [.projectionCase .quotedObject] [0,0,1] &&
    !checks quoted [.projectionCase .quotedObject] [1] &&
    (Projection.issues titleNom).contains ([0],.badSource)) "direct pronoun in (3)"
  let badName := branch .NP [head (branch .Nom [edge .Compounding (np "Kim")])]
  expect ((Projection.issues badName).contains ([0,0],.badSource)) "ordinary NP as sole source"
  let low := branch .Nom [edge .ModHead (dp "two")]
  let mid := branch .Nom [head low,edge .Mod (branch .PP [head (leaf .P "outside")])]
  let high := branch .Nom [head mid,edge .Mod (branch .PP [head (leaf .P "here")])]
  expect (automatic mid == some [⟨[],.simple .Mod,[0,0]⟩]) "unique Mod"
  expect ((automatic high).isNone && resolves high [⟨[],.simple .Mod,[0,0,0]⟩] &&
    resolves high [⟨[0],.simple .Mod,[0,0,0]⟩] &&
    !resolves high [⟨[0,0],.simple .Mod,[0,0,0]⟩]) "ambiguous Mod"
  let outer : Arc := ⟨[],.simple .Mod,[0,0,0]⟩
  let inner : Arc := ⟨[0],.simple .Mod,[0,0,0]⟩
  let room := branch .Nom [head mid]
  let useArc := fun (a : Arc) => passes room
    {attachments := some [a], assessments := [⟨[0,0,0,0],some [.lexical .D "two"]⟩]}
  expect ((Bank.Manual.inspect mid).expandedIssues == some [[]] &&
    (Bank.Manual.inspect high).graph == some false && (Sharing.solutions high).isEmpty &&
    !(checks mid [.lexical .D "two"] [0,0,0])) "occupied parent"
  expect (Sharing.infer room == some [outer] && (Bank.Manual.inspect room).graph == some true &&
    checks room [.lexical .D "two"] [0,0,0,0] && useArc outer && !useArc inner)
    "only the vacant Nom can receive the shared Mod"
  let etc := branch .NP [head (branch .Nom [edge .MarkerHead (leaf .Coordinator "etc.")])]
  let items := group [np "cats",etc]
  expect (automatic items == some [⟨[1],.simple .Marker,[1,0,0]⟩] &&
    checks items [.etcFinal]) "etc."
  let toVP := branch .VP [head (branch .VP [edge .MarkerHead (leaf .Sdr "to")])]
  let stranded := branch .Clause [head toVP]
  expect (checks stranded [.strandedTo] [0,0,0] && (automatic toVP).isNone &&
    automatic stranded == some [⟨[0],.simple .Marker,[0,0,0]⟩]) "stranded to"
  let paired := group [wrap (dp "both") (np "cats"),wrap (leaf .Coordinator "and") (np "dogs")]
  expect (checks paired [.paired "both" "and"] && !checks paired [.paired "either" "or"]) "markers"
  let ord := branch .AdjP [edge .Mod (dp "two"),head (leaf .Adj "hundredth")]
  let ordinal : Reading := .numeral [("two",.basic 2),("hundredth",.magnitude 100)] .Adj 200
  expect (checks ord [ordinal,.factorMagnitude] &&
    !checks (branch .NP [edge .Det ord,head (nom "item")]) [ordinal] [0] &&
    !checks (branch .NP [head (branch .Nom [edge .DetHead ord])]) [ordinal] [0,0])
    "numeral role must agree with final category"
  let page := branch .Nom [edge .Mod (nom "page"),head (nom "27")]
  expect (checks page [.enumeration "page" "27"] && !checks page [.enumeration "27" "page"]) "enumerator"
  let double := branch .PP [head (leaf .P "from"),edge .Obj (np "Boston"),
    edge .Comp (branch .PP [head (leaf .P "to"),edge .Obj (np "Providence")])]
  expect (checks double [.doublePP]) "(15)"
  let badPP := branch .PP [head (leaf .P "from"),edge .Comp (np "Boston"),edge .Obj (np "Providence")]
  expect (noViolation badPP && (Bank.Manual.inspect badPP).branching == [[]] &&
    !checks badPP [.basic]) "double PP exception requires the illustrated frame"
  let subject := branch .VP [head (.word .V {text := some "feeling",lemma := some "feel", xpos := some "VBG"} {}),edge .PredComp (branch .AdjP [head (leaf .Adj "better")])]
  let folded := branch .NP [head (branch .Nom [edge .DetHead (dp "this")])]
  let testRecord := fun (s : String) (t : Tree) (p : Path) (k : Reading) =>
    fileOK [⟨["# sent_id = ex","# sent_num = 1","# text = " ++ s,"# sent = " ++ s],t⟩]
      [package "ex" t p k]
  let missingDet := Reading.omitted .determiner [.Det]
  expect (testRecord "trouble" (np "trouble") [] missingDet &&
    testRecord "this" folded [0,0,0] (.morphology ⟨"this",none,none⟩) &&
    !testRecord "this" folded [] missingDet) "ellipsis excludes a restored determiner"
  expect (testRecord "feeling better" subject [] .subjectEllipsis &&
    !fileOK [d] [package "direct" d.tree [1] .subjectEllipsis]) "VP fragment versus embedded VP"
  let why := branch .AdvP [head (leaf .Adv "why")]
  expect (testRecord "why" why [] (.reply .openQuestion .AdvP) &&
    testRecord "yesterday" (np "yesterday") [] (.reply .declarative .NP) &&
    !testRecord "why" why [] (.reply .openQuestion .NP)) "remnant type"
  expect (!checks (branch .VP [head (leaf .V "eat")]) [.subjectEllipsis]) "missing verb XPOS"
  let repaired := Tree.word .Npro {text := some "out", correct := some "our", lemma := some "we"} {}
  expect (checks (branch .Nom [head repaired]) [.correction (.spelling "our" "we")] [0]) "(89)"
  let seller := branch .NP [head (branch .Nom [edge .Mod (nom "flower"),head (leaf .N "seller")])]
  expect (checks seller [.projected,.endpoint .np] [0,1] &&
    checks seller [.projected,.endpoint .nominalModifier] [0,0,0] &&
    !checks seller [.endpoint .np] [0,0,0] && checks seller [.attributive] [0])
    "Nom spine and attributive modifier"
  let flow := Tree.word .V {text := some "flowing",lemma := some "flow",xpos := some "VBG"} {}
  let speed := branch .AdvP [head (leaf .Adv "quickly")]
  let offset := branch .AdvP [head (.word .Adv {text := some "quickly",after := [","]} {})]
  let adjunct := branch .VP [edge .Mod offset,head flow,edge .Supplement speed]
  expect (checks adjunct [.adjunctKind .manner []] [0] &&
    !checks adjunct [.adjunctKind .commentary []] [0] &&
    checks adjunct [.adjunctKind .commentary []] [2] &&
    !checks adjunct [.adjunctKind .commentary [0]] [2])
    "punctuation does not determine function or anchor"
  let flowing := branch .VP [edge .Mod speed,head flow]
  let water := branch .Nom [edge .Mod flowing,head (leaf .N "water")]
  expect (checks water [.projected,.endpoint .nominalModifier] [0,1] &&
    checks (branch .Clause [head flowing]) [.endpoint .clause] [0,1] &&
    checks flowing [.endpoint .standalone] [1] && !checks flowing [.endpoint .clause] [1])
    "VP modifier and clause cases"
  let simple : Bank.Format.Record := ⟨["# sent_id = a","# sent_num = 1","# text = Kim","# sent = Kim"],np "Kim"⟩
  let annotations : List Assignment := [
    {path := [], decision := .ordinary}, {path := [0], decision := .ordinary},
    {path := [0,0], decision := .applies (.morphology ⟨"Kim",none,none⟩) []}]
  let analyzed : Assignment := {path := [0,0],decision := .applies (.analysis ⟨.N,"Kim",.ordinary,none⟩) []}
  let sub : Submission := {id := "a",assignments := annotations}
  expect (fileOK [simple] [{sub with assignments := annotations.take 2 ++ [analyzed]}] &&
    !fileOK [simple] [{sub with assignments := annotations.take 2 ++
      [{analyzed with decision := .applies (.analysis ⟨.N,"Kim",.cardinal,none⟩) []}]}])
    "file morphology evidence"
  expect (fileOK [simple] [sub] && !fileOK [simple] [] &&
    !fileOK [simple] [{sub with id := "b"}] &&
    !fileOK [simple] [{sub with assignments := annotations.tail}] &&
    !fileOK [simple] [{sub with assignments := annotations.reverse}] &&
    !fileOK [simple] [{sub with assignments := annotations.map (fun a => {a with decision := .ordinary})}])
    "whole file, sites and lexical evidence"
  IO.println "Integrated CGELBank checks passed"

end Integration

def main : IO Unit := Integration.run
