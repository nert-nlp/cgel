import Manual.Lexicon

namespace Bank.Numeral

-- §2.4.4, pp. 13–14. A nonempty suffix of an additive coordination.
-- Only the final coordinate can be marked or end in a non-D lexeme.
-- A suffix of length one retains the features of that coordinate.
inductive Sum : List (Role × Part) → Value → Prop
  | final (v : Value) : Sum [(.simple .Coordinate,.group v)] v
  | more {xs : List (Role × Part)} {v rest : Value}
      (det : v.last = .D) (plain : v.marked = false) (tail : Sum xs rest) :
      Sum ((.simple .Coordinate,.group v)::xs)
        {rest with n := v.n + rest.n, basic := false, marked := false}

theorem Sum.nonempty {xs v} (h : Sum xs v) : xs ≠ [] := by
  cases h <;> simp

theorem Sum.computes {xs v} (h : Sum xs v) : additions xs = some v := by
  induction h with
  | final => rfl
  | @more xs v rest det plain tail ih =>
    cases xs with
    | nil => exact False.elim (tail.nonempty rfl)
    | cons a as => simp [additions,det,plain,ih,guard]

theorem sum_of_additions (xs : List (Role × Part)) (v : Value)
    (h : additions xs = some v) : Sum xs v := by
  unfold additions at h
  split at h
  · cases h
    exact .final _
  · rename_i u w ws
    simp [Option.bind_eq_some_iff,guard] at h
    obtain ⟨⟨det,plain⟩,rest,eq,rfl⟩ := h
    exact .more det plain (sum_of_additions (w::ws) rest eq)
  · contradiction
termination_by xs.length

theorem additions_iff (xs : List (Role × Part)) (v : Value) :
    additions xs = some v ↔ Sum xs v := ⟨sum_of_additions xs v,Sum.computes⟩

#print axioms additions_iff
end Bank.Numeral

namespace Bank.Numeral
-- §2.4.4. The direct function of the entire complex numeral restricts
-- its rightmost lexeme. Elsewhere the nominal or ordinal use is supplied.
def compatible (role : Option Role) (x : Lex) : Bool :=
  match role with
  | some (.simple .Det) | some (.simple .DetHead) | some (.simple .ModHead) => x == .D
  | _ => x == .D || x == .N || x == .Adj

theorem determiner_final (f : Fn) (x : Lex)
    (h : f = .Det ∨ f = .DetHead ∨ f = .ModHead) :
    compatible (some (.simple f)) x ↔ x = .D := by
  rcases h with rfl | rfl | rfl <;> simp [compatible]

-- Connect the additive rule to the actual coordination node, excluding
-- singletons even though the internal suffix relation permits them.
theorem coordination_iff (lookup : Reading) (es : List Edge) (i : Info) (v : Value) :
    readPart lookup (.node (.one .coordination) es i) = .group v ↔
    2 ≤ es.length ∧ Sum (readParts lookup es) v := by
  have len (xs : List Edge) : (readParts lookup xs).length = xs.length := by
    induction xs with
    | nil => rfl
    | cons a as ih => cases a; simp [readParts,ih]
  rw [readPart, ← additions_iff]
  unfold reduce
  simp only [beq_self_eq_true, len, ite_true]
  split
  · rename_i lt
    simp [Nat.not_le.mpr lt]
  · rename_i ge
    simp only [Nat.le_of_not_lt ge, true_and]
    cases additions (readParts lookup es) <;> simp

#print axioms coordination_iff
end Bank.Numeral

namespace Bank.Numeral

-- Both directions for multiplication, including the admissible magnitude
-- range and category agreement, for an already identified lexical head.
theorem factor_iff (c : Cat) (v : Value) (x : Lex) (n : Nat) (w : Value) :
    reduce c [(.simple .Mod,.group v),(.simple .Head,.atom x (.magnitude n))] = .group w ↔
    numericCat c x ∧ v.last = .D ∧ v.marked = false ∧ 100 ≤ n ∧
      w = ⟨v.n * n,x,false,false⟩ := by
  by_cases coord : c = .one .coordination
  · subst c
    cases x <;> simp [reduce,additions,numericCat,projects]
  · simp [reduce,coord]
    split <;> simp_all <;> grind

theorem mark_iff (v w : Value) :
    mark v = .group w ↔ v.basic ∧ 1 ≤ v.n ∧ v.n ≤ 99 ∧ v.marked = false ∧
      w = {v with marked := true} := by
  unfold mark
  split <;> simp_all <;> grind

#print axioms factor_iff
#print axioms mark_iff
end Bank.Numeral
