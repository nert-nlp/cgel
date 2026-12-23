import Manual.Orthography
import Manual.Ellipsis
import Manual.Packaging
import Manual.Document
import Manual.Dependency
import Manual.CoordContext
import Manual.Projection
import Manual.Lexical
import Manual.Branching
import Manual.NumeralLaws

/-! An analyst supplies the intended reading and its location in the original
tree. Paths count all children including peripheral ones. Missing sites
fail even for negative conditions such as an omitted complement. -/
namespace Bank.Manual
open Graph Construction

def edgeAt (x : Position) (test : Edge → Bool) :=
  x.incoming.any fun r => test (r,x.tree)

def form (t : Tree) : Option String := do
  let ws ← Misc.tokens t
  return String.intercalate " " (ws.filterMap Misc.corrected)

-- §2.4.3. Check the two identified parts in their specified order.
def enumerated (t : Tree) (entity identifier : String) :=
  attributive t && match daughters t with
  | [(_,a),(.simple .Head,b)] =>
    form a == some entity && form b == some identifier && !entity.isEmpty && !identifier.isEmpty
  | _ => false

def derivedTitle (t : Tree) (sources : List Cat) :=
  t.cat == ph .NP && match daughters t with
  | [(.simple .Head,n)] => n.cat == ph .Nom && Lexical.sourcesOK sources &&
    ((daughters n).map Prod.snd).map Tree.cat == sources &&
    (daughters n).all (roleIs .Compounding)
  | _ => false

-- §5.2.6. Check both actual markers when the pair is specified.
def markers (t : Tree) (first last : String) :=
  Coord.correlative t && (Coord.pair t).any fun (a,b) =>
    (Coord.wrapper a).any (fun (m,_) => (form m).map String.toLower == some first) &&
    (Coord.wrapper b).any (fun (m,_) => (form m).map String.toLower == some last)

inductive Reading where
  | classification (kind : Nonce.ConstructionKind)
  | lexical (category : Lex) (surface : String)
  | morphology (e : MorphEvidence)
  | analysis (a : Lexical.Analysis)
  | dictionary (k : Lexical.SmallCategory) (lemma : String)
  | multiword (sense : Lexical.Sense)
  | projectionCase (k : Projection.Case)
  | projected | endpoint (e : Lexical.Endpoint)
  | ordinaryName
  | complexLexeme
  | compound (parts : List String)
  | flat (category : Lex)
  | enumeration (entity identifier : String)
  | title (sources : List Cat)
  | numeral (dictionary : List (String × Numeral.UnitKind)) (category : Lex) (value : Nat)
  | adjunct (kind : AdjunctReading) (anchor : Path)
  | adjunctKind (k : Attachment.Kind) (anchor : Path)
  | lowModifier (cs : Attachment.Comparison)
  | lowIndirect (cs : Attachment.Comparison)
  | intervening (f : Fn) | postposed (f : Fn)
  | attributive | factorMagnitude
  | doublePP
  | fusedRelative (basic : Fn)
  | indirect (lowerEligible : List Bool)
  | predicationAt (kind : Predication) (predicate : Path)
  | existentialAt (displaced : Path) (others : List Path)
  | extraposedAt (subject : Path)
  | cleftAt (focus post : Path) (k : Packaging.Tail)
  | passiveAt (comps stranded : List Path)
  | dislocationAt (p : Path)
  | predication (kind : Predication)
  | moved (side : Side) (basic : Fn)
  | inversion | triggered (basic : Fn) | existential | extraposition
  | cleft (relative : Bool) | passive (slot : Nat) (stranded : Bool) | dislocation (slot : Nat)
  | gapWitness (w : Dependency.Witness)
  | movement (side : Side) (basic : Fn) (gap : Path)
  | doubleInversion (basic : Fn) (dependent subject : Path)
  | question (phrase : Path) (basic : Fn) (gap : Option Path)
  | hollowAt (antecedent embedded gap : Path) (basic : Fn)
  | absence (k : Dependency.NoGap)
  | noCoreferenceIndex (a b : Path)
  | sai | triggersSAI (basic : Fn) | initialAdjunct (trigger : Bool)
  | sdi (basic : Fn) | relative (kind : Gaps.Relative) (basic : Fn)
  | openFront (basic : Fn) | inSitu (basic : Fn) (slot : Nat)
  | comparative (omitted : Fn) | subjectless
  | hollow (antecedent embedded : Path) (basic : Fn) | delayed
  | located (kind : Coord.Location)
  | nominalChoice (choice : Coord.NominalChoice)
  | sharedDependent (kind : Coord.SharedDependent)
  | delayedRoles (roles : List Fn)
  | gappedMarker (groupSite antecedent : Path)
  | expansion (site : Path) (supplement : Bool)
  | remnantGroup | endAttachment (site : Path)
  | nested | range (kind : Coord.Range)
  | basic | asyndetic | ofCategory (c : Cat) | shared (c : Cat) (dep : Fn)
  | delayedNP | externalRelative | internalPP | initialMarker | layeredGroup
  | correlative | paired (first last : String) | stacked | expanded
  | rightNonce | remnants | gapped | postposedCoordinate | supplementAt (slot : Nat)
  | notOnly (site : Path) (inverted : Bool) | whether | etcFinal | sourceGoal | rangeMarker
  | strandedAux | strandedTo | omitted (kind : Ellipsis) (roles : List Fn)
  | reply (kind : Reply) (p : Phrase) | subordinate (site : Path) (p : Phrase)
  | subjectEllipsis | remnant (p : Phrase) | reducedComplement (p : Phrase)
  | correction (decision : Misc.Decision)
  | currency (amount : List String) (symbol : String) | emoji (s : String)
  deriving Repr

def holds (x : Position) (r : Reading) : Bool :=
  let t := x.tree
  match r with
  | .classification k => Nonce.classification t k
  | .lexical c s => spelling c s t
  | .morphology e => match t with
    | .word c w _ => matchesMorphology c w e && Orthography.evidence w e
    | _ => false
  | .analysis a => Lexical.realizes a t
  | .dictionary k l => Lexical.entry k l t
  | .multiword s => Lexical.item s t
  | .projectionCase k => Projection.classify x == k
  | .projected => Lexical.projectedAt x
  | .endpoint e => Lexical.endpoint x == some e
  | .ordinaryName => Lexical.ordinaryName t
  | .complexLexeme => Bank.complexLexeme t
  | .compound parts => parts.length >= 2 && parts.all (!·.isEmpty) && match t with
    | .word _ w _ => w.text == some (String.intercalate " " parts) &&
        w.correct == some (String.intercalate "-" parts)
    | _ => false
  | .flat c => t.cat == .one (.lex c) && (flatChecks c (daughters t)).isEmpty
  | .enumeration a b => enumerated t a b
  | .title cs => derivedTitle t cs
  | .numeral dict c n => Numeral.compatible x.incoming c &&
      (dict.map Prod.fst).eraseDups.length == dict.length &&
      Numeral.evaluate (fun s => dict.lookup s) c t == some n
  | .adjunct a p => x.ancestors.head?.any (·.path == p) &&
      (adjunctDefault a).any (fun f => x.incoming == some (.simple f))
  | .adjunctKind k p => Attachment.anchored x k p
  | .lowModifier cs => Attachment.postModifier t cs
  | .lowIndirect cs => Attachment.indirect t cs
  | .intervening f => Attachment.intervening t f
  | .postposed f => Branching.postposed t f
  | .attributive => Bank.attributive t
  | .factorMagnitude => Bank.factorMagnitude t
  | .doublePP => Branching.doublePP t
  | .fusedRelative f => fusedRelative t f
  | .indirect es => indirect t es
  | .predicationAt k p => Packaging.predicationAt t k p
  | .existentialAt p ps => Packaging.existentialAt t p ps
  | .extraposedAt p => Packaging.extraposedAt t p
  | .cleftAt a b k => Packaging.cleftAt t a b k
  | .passiveAt ps qs => Packaging.passiveAt t ps qs
  | .dislocationAt p => Packaging.dislocationAt t p
  | .predication k => (positions t).any (fun p => Packaging.predicationAt t k p.path)
  | .moved s f => moved t s f
  | .inversion => inversion t
  | .triggered f => triggered t f
  | .existential => existential t
  | .extraposition => extraposition t
  | .cleft b => Packaging.cleftReading t b
  | .passive i b => Packaging.passiveSlot t i b
  | .dislocation i => Packaging.dislocationAt t [i]
  | .gapWitness w => Dependency.atGap x w
  | .movement s f p => Dependency.movement t s f p
  | .doubleInversion f a b => Dependency.doubleInversion t f a b
  | .question p f g => Dependency.question t p f g
  | .hollowAt a b p f => Dependency.hollowAt t a b p f
  | .absence k => Dependency.absence t k
  | .noCoreferenceIndex a b => Dependency.noCoreferenceIndex t a b
  | .sai => Gaps.sai t
  | .triggersSAI f => Gaps.triggersSAI t f
  | .initialAdjunct b => Gaps.initialAdjunct t b
  | .sdi f => Gaps.sdi t f
  | .relative k f => Gaps.relative t k f
  | .openFront f => Gaps.openFront t f
  | .inSitu f i => Gaps.inSitu t f i
  | .comparative f => Gaps.noGapAt t f
  | .subjectless => Gaps.subjectless t
  | .hollow a b f => Gaps.hollow t a b f
  | .delayed => Gaps.delayed t
  | .located k => Coord.located x k
  | .nominalChoice k => Coord.nominalChoice t k
  | .sharedDependent k => Coord.sharedDependent t k
  | .delayedRoles fs => Coord.delayedRoles t fs
  | .gappedMarker g a => (Gaps.atPath t g).any fun group =>
      (Gaps.atPath t a).any (fun ant => Coord.gappedMarker group ant)
  | .expansion p b => Coord.expansion t p b
  | .remnantGroup => Coord.remnantGroup t
  | .endAttachment p => Coord.endAttachment t p
  | .nested => Coord.nested t
  | .range k => Coord.range t k
  | .basic => Coord.basic t
  | .asyndetic => Coord.asyndetic t
  | .ofCategory c => Coord.ofCategory t c
  | .shared c f => Coord.shared t c f
  | .delayedNP => Coord.delayedNP t
  | .externalRelative => Coord.externalRelative t
  | .internalPP => Coord.internalPP t
  | .initialMarker => Coord.located x .initial
  | .layeredGroup => Coord.layeredGroup t
  | .correlative => Coord.correlative t
  | .paired a b => markers t a b
  | .stacked => Coord.stacked t
  | .expanded => Coord.expanded t
  | .rightNonce => edgeAt x Coord.rightNonce
  | .remnants => Coord.remnants t
  | .gapped => Coord.gapped t
  | .postposedCoordinate => Coord.postposedCoordinate t
  | .supplementAt i => Coord.supplementAt t i
  | .notOnly p b => Coord.negativePair t p b
  | .whether => Coord.whetherSite x.toFrame x.ancestors
  | .etcFinal => Coord.etcFinal t
  | .sourceGoal => Coord.sourceGoal t
  | .rangeMarker => Coord.rangeMarker t
  | .strandedAux => Misc.strandedAux t && overt t
  | .strandedTo => strandedToAt x
  | .omitted k fs => omittedAt x k fs
  | .reply k p => reply x k p
  | .subordinate path p => subordinate t path p
  | .subjectEllipsis => subjectFragment x
  | .remnant p => Misc.remnant p t && overt t
  | .reducedComplement p => (Packaging.slots t (· == .simple .Comp)).any (fun q => subordinate t q p)
  | .correction d => match t with
    | .word _ w _ => Misc.agrees w d
    | _ => false
  | .currency a s => Orthography.currency t a s
  | .emoji s => edgeAt x (fun e => Misc.emoji e s)

end Bank.Manual
