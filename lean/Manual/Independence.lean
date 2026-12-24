import Manual.FileAudit

/-! Leave one conjunct out of recordOK. The domain is typed records with
a proposed submission, before document-level validation. -/
namespace Bank.Independence
open Graph Manual

inductive Rule where
  | core | branching | relatives | coordination | projection | indices
  | punctuation | token | sharing | decisions
  deriving Repr, DecidableEq

def rules : List Rule := [.core,.branching,.relatives,.coordination,.projection,.indices,
  .punctuation,.token,.sharing,.decisions]

def test (t : Tree) (s : Submission) : Rule → Bool
  | .core => noViolation t
  | .branching => (Branching.issues t).isEmpty
  | .relatives => (Dependency.missingRelatives t).isEmpty
  | .coordination => (Coord.issues t).isEmpty
  | .projection => (Projection.issues t).isEmpty
  | .indices => (links t).isEmpty
  | .punctuation => Misc.punctuation t == some true
  | .token => (positions t).all tokenOK
  | .sharing => (s.choices.orElse fun _ => Sharing.infer t).any (Sharing.valid t)
  | .decisions => completeAt t s.assignments

theorem exact_split (r : Bank.Format.Record) (s : Submission) :
    recordOK r s ↔ ∀ k, test r.tree s k := by
  simp only [recordOK,Bool.and_eq_true]
  constructor
  · intro h k
    rcases h with ⟨⟨⟨⟨⟨⟨⟨⟨⟨a,b⟩,c⟩,d⟩,e⟩,f⟩,g⟩,i⟩,j⟩,l⟩
    cases k <;> first | exact a | exact b | exact c | exact d | exact e | exact f | exact g | exact i | exact j | exact l
  · intro h
    exact ⟨⟨⟨⟨⟨⟨⟨⟨⟨h .core,h .branching⟩,h .relatives⟩,h .coordination⟩,h .projection⟩,
      h .indices⟩,h .punctuation⟩,h .token⟩,h .sharing⟩,h .decisions⟩

-- Constructed input for the sharing check.
namespace SharingExample
def adj (s : String) := branch .AdjP [head (leaf .Adj s)]
def lower := branch .Nom [edge .ModHead (adj "dead")]
def modified (t : Tree) := branch .NP [edge .Det (branch .DP [head (leaf .D "the")]),
  head (branch .Nom [edge .Mod (adj "living"),head t])]
def short := modified lower
end SharingExample

def submission (t : Tree) : Submission :=
  ⟨"probe",(positions t).map fun x =>
    let d : Decision := match x.tree with
      | .word _ w _ => .applies (.morphology ⟨w.text.getD "",w.xpos,none⟩) []
      | _ => .ordinary
    (⟨x.path,d,pending t x.path⟩ : Assignment),none⟩

def n := branch .Nom [head (leaf .N "car")]
def np := branch .NP [head n]

def sample : Rule → Tree
  | .core => branch .Nom [head n,head n]
  | .branching => branch .PP [head (leaf .P "from"),edge .Comp np,edge .Obj np]
  | .relatives => branch .ClauseRel [head (branch .VP [head
      (.word .V {text := some "run",xpos := some "VB"} {})])]
  | .coordination => branch .Nom [edge .Coordinate n,head n]
  | .projection => branch .VP [head np]
  | .indices => .node (ph .NP) [head n] {idx := some "x"}
  | .punctuation => branch .Nom [head (.word .N {text := some "car",after := ["("]} {})]
  | .token => branch .Nom [head (.word .N {text := some "car",after := [""]} {})]
  | .sharing => SharingExample.short
  | .decisions => np

def evidence (k : Rule) :=
  if k == .decisions then (⟨"probe",[],none⟩ : Submission)
  else submission (sample k)

def failures (k : Rule) := rules.filter fun j => !test (sample k) (evidence k) j
set_option maxRecDepth 8000
set_option maxHeartbeats 4000000

theorem isolates (k : Rule) : failures k = [k] := by
  cases k <;> first | decide +kernel | native_decide

theorem independent (k : Rule) :
    ∃ t s, (∀ j, j ≠ k → test t s j) ∧ ¬test t s k := by
  have key (j : Rule) : test (sample k) (evidence k) j = false ↔ j = k := by
    have all : j ∈ rules := by cases j <;> decide
    have e : j ∈ failures k ↔ j = k := by rw [isolates]; simp
    simpa [failures,all] using e
  refine ⟨sample k,evidence k,fun j ne => ?_,?_⟩
  · cases h : test (sample k) (evidence k) j with
    | true => rfl
    | false => exact (ne ((key j).mp h)).elim
  · rw [(key k).mpr rfl]; decide

-- Within the sharing block, ranking is already implied.
theorem redundantRank (t : Tree) (xs : List Arc) : graphOK t xs = Sharing.valid t xs := by
  by_cases v : Sharing.valid t xs
  · simp [graphOK,v,resolved_rank (Sharing.resolved v)]
  · simp [graphOK,v]

#print axioms independent
#print axioms redundantRank
end Bank.Independence
