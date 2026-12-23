import Manual.Chapter6Tests
import Manual.FileAudit

namespace Bank.OrthographyTests
open ChapterSix Tests Misc Orthography
#guard evidence w89 ⟨"we",none,some "our"⟩
#guard !evidence w89 ⟨"we",none,some "out"⟩
#guard !evidence {w89 with lemma := none} ⟨"we",none,some "our"⟩
#guard evidence w90 ⟨"he",none,some "he"⟩ && !evidence w90 ⟨"he",none,none⟩
#guard edit w91 == .deleted && !evidence w91 ⟨"the",none,some ""⟩
#guard label w89 == "out (our)" && label w90 == "(he)" && label w91 == "the ()"
#guard label w92 == "microwaved"
#guard label {text := some "Kim’s",before := ["("],after := [")"]} == "Kim’s"
#guard label {text := some "murder-suicide",after := ["."]} == "murder-suicide"
#guard (diagram (.word .V w92 {}) []).map (fun g => g.1.map (·.caption)) == some [some "microwaved"]
#guard (display ⟨⟨[],none,gap "x"⟩,[]⟩).caption == some "–"
#guard !(boundaries [official,{tok "who" with before := ["("]}])
#guard boundaries [{tok "A" with before := ["“","("]}, {tok "B" with before := ["[","“"]}]
#guard !boundaries [{tok "A" with after := ["["]},tok "B"]
#guard boundaries [{tok "A" with after := [",","("]},tok "B"]
#guard !boundaries [{tok "A" with after := ["("]}]

-- (93a–c) Local token runs. Cue extraction must not substitute a
-- different supplementary phrase or count its internal punctuation.
def cueTree (a b c : Token) := branch .Clause [
  edge .Subj (.word .N a {}),edge .Supplement (.word .N b {}),head (.word .V c {})]
def marked := cueTree official anonymity (tok "said")
#guard supplements marked == [([1],true,true)]
#guard supplements (cueTree (tok "Policy") {tok "Bureau" with before := ["(","“"],after := ["”",")"]} (tok "defined")) == [([1],true,true)]
#guard supplements (cueTree {tok "time" with after := [";"]} {tok "however" with after := [","]}
    (tok "it’s")) == [([1],true,true)]
#guard supplements (cueTree (tok "A") (tok "B") (tok "C")) == [([1],false,false)]
#guard (Manual.inspect marked).supplementCues == [([1],true,true)]
#guard (Manual.inspect (.word .V w92 {})).terminalCue == some true
#guard (Manual.inspect (.word .N {text := some "x",after := [""]} {})).tokenFailures == [[]]
#guard (Manual.inspect (.word .N {text := some "x",lemma := some ""} {})).tokenFailures == [[]]

#guard Coord.range (ChapterFive.range87 "-") .hyphen
#guard !Coord.range (ChapterFive.range87 "/") .hyphen
#guard Coord.range (leaf .N "Austria-Hungary") (.compound "Austria-Hungary")
#guard !Coord.range (leaf .N "Austria-Hungary") .hyphen
#guard currency (dollars quantity) ["over","300"] "$"
#guard !currency (dollars quantity) ["300","over"] "$"
#guard !currency ungrouped ["over","300"] "$"
#guard !currency (branch .NP [edge .Det quantity,head (branch .Nom [head (leaf .Npro "$")])])
    ["over","300"] "$"
#guard emoji (edge .Supplement symbol) "🙂" && !emoji (edge .Vocative symbol) "🙂"
end Bank.OrthographyTests
