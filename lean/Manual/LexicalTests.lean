import Manual.FileAudit
import Manual.Tests
namespace Bank.Lexical
open ChapterTwo Manual

-- §2.3. Basic paradigms, plus controls that preserve the spelling.
def verbToken (x : Lex) (s l tagName : String) :=
  Tree.word x {text := some s, lemma := some l, xpos := some tagName} {}
def verbExample (v : VerbForm) (s aux l xpos : String) :=
  realizes ⟨.V,"eat",.verb v,none⟩ (verbToken .V s "eat" xpos) &&
  realizes ⟨.Vaux,l,.verb v,none⟩ (verbToken .Vaux aux l xpos)
example : verbExample .plainPresent "eat" "are" "be" "VBP" := by decide
example : verbExample .thirdSingular "eats" "is" "be" "VBZ" := by decide
example : verbExample .preterite "ate" "was" "be" "VBD" := by decide
example : verbExample .plain "eat" "be" "be" "VB" := by decide
example : verbExample .gerundParticiple "eating" "having" "have" "VBG" := by decide
example : verbExample .pastParticiple "eaten" "been" "be" "VBN" := by decide
example : !verbExample .plain "eat" "be" "be" "VBP" := by decide
example : realizes ⟨.Vaux,"can",.modal .present,none⟩ (verbToken .Vaux "can" "can" "MD") := by decide
example : realizes ⟨.Vaux,"can",.modal .preterite,none⟩ (verbToken .Vaux "could" "can" "MD") := by decide
example : !realizes ⟨.V,"can",.modal .present,none⟩ (verbToken .V "can" "can" "MD") := by decide
example : realizes ⟨.D,"two",.cardinal,none⟩ (.word .D {text := some "two", xpos := some "CD"} {}) := by decide
example : !realizes ⟨.D,"two",.cardinal,none⟩ (leaf .D "two") := by decide
example : realizes ⟨.N,"a",.listMarker,none⟩ (.word .N {text := some "a", xpos := some "LS"} {}) := by decide
example : !realizes ⟨.N,"a",.ordinary,none⟩ (.word .N {text := some "a", xpos := some "LS"} {}) := by decide
example : realizes ⟨.Npro,"we",.ordinary,some "our"⟩
  (.word .Npro {text := some "out",correct := some "our",lemma := some "we"} {}) := by decide
example : !realizes ⟨.Npro,"we",.ordinary,some "our"⟩
  (.word .Npro {text := some "out",correct := some "our"} {}) := by decide

-- §§2.4.1–2. Dictionary mappings and sense distinctions.
example : entry .determiner "some" (leaf .D "some") := by decide
example : !entry .determiner "some" (leaf .N "some") := by decide
#guard item .provided (leaf .P "As long as")
#guard item .provided (leaf .P "so long as")
#guard !item .provided (leaf .P "as soon as")
#guard item .once (leaf .P "as soon as")
#guard !item .inventory (leaf .P "as long as")
#guard item .fraction (leaf .N "twenty first")
#guard item .ordinal (leaf .Adj "twenty first")
#guard !item .fraction (leaf .Adj "twenty first")
#guard item .inventory (leaf .Sdr "whether or no")
#guard item .inventory (leaf .Coordinator "as well as")

-- §§2.2, 2.4.3. Ordinary, flat, and zero-derived titles.
def ordinary := branch .NP [head (branch .Nom [edge .Mod (branch .Nom [head (leaf .N "Yanhee")]),
  head (leaf .N "Hospital")])]
example : ordinaryName ordinary := by decide
example : !ordinaryName named := by decide
example : !ordinaryName (titleNP [quotedVP]) := by decide
example : derivedTitle (titleNP [quotedVP]) [ph .VP] := by decide
example : !derivedTitle (titleNP [ordinary]) [ph .NP] := by decide
example : derivedTitle (titleNP [leaf .P "If",.triangle (ph .PP) "on a Winter’s Night" {},ordinary])
    [.one (.lex .P),ph .PP,ph .NP] := by decide
end Bank.Lexical

namespace Bank.Attachment
open Graph Tests

def fast := branch .AdvP [head (leaf .Adv "quickly")]
def run := branch .VP [head (leaf .V "run")]
def canRun := branch .VP [head (leaf .Vaux "can"),edge .Comp (branch .Clause [head run])]
def high := branch .VP [head canRun,edge .Mod fast]
example : lower high = some [[0],[0,1],[0,1,0]] := by decide
example : !postModifier high [([0],.category),([0,1],.category),([0,1,0],.eligible)] := by decide
example : !postModifier high [] := by decide
example : postModifier (branch .VP [head (leaf .V "run"),edge .Mod fast]) [] := by decide
example : lower (branch .VP [head (.triangle (ph .VP) "can run" {}),edge .Mod fast]) =
    none := by decide

def mayNot := branch .VP [head (leaf .Vaux "may"),edge .Mod (branch .AdvP [head (leaf .Adv "not")])]
def mayNotGo := branch .VP [head mayNot,edge .Comp (branch .Clause [head (vp "go")])]
example : intervening mayNotGo .Comp := by decide
example : !postposed mayNotGo .Comp := by decide
def earlier := branch .VP [head (leaf .V "eat"),edge .Obj (.gap {idx := some "x"})]
def later (i : String) := branch .VP [head (branch .VP [head earlier,edge .Mod fast]),
  edge .Postnucleus (.triangle (ph .NP) "the apples" {idx := some i})]
example : postposed (later "x") .Obj := by decide
example : !postposed (later "y") .Obj := by decide
example : !postposed (later "x") .Comp := by decide
def result := branch .NP [head (np "loss"),edge .CompInd (branch .Clause [head run])]
example : indirect result [([0],.unlicensed),([0,0],.category)] := by decide
example : !indirect result [([0],.unlicensed)] := by decide
example : !indirect result [([0],.unlicensed),([0,0],.eligible)] := by decide
end Bank.Attachment
