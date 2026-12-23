import Manual.Source
import Manual.Chapter6Tests

namespace Bank.SourceTests
open ChapterSix Tests
#guard Surface.segmentation {text := some "Kim's",subtokens := [.token "Kim",.token "'s"]}
#guard !Surface.segmentation {text := some "Kim's",subtokens := [.token "Kim",.token "s"]}
#guard !Surface.segmentation {text := some "Kim",subtokens := [.token "Kim"]}
#guard !Surface.segmentation {text := some "Kim",subtokens := [.token "Kim",.token ""]}
#guard !Surface.segmentation {w90 with subtokens := [.token "h",.token "e"]}
#guard Surface.segmentation {text := some "well-known",subtokens :=
  [.token "well",.punct "-",.token "known"]}
#guard !Surface.tokenOK {text := some "--",subtokens := [.punct "-",.punct "-"]}
#guard Surface.agrees "(microwaved?)," (.word .V w92 {})
#guard !Surface.agrees "(microwaved)?," (.word .V w92 {})
#guard Surface.agrees "OUT" (.word .Npro w89 {}) && !Surface.agrees "our" (.word .Npro w89 {})
#guard Source.units (.word .Npro w90 {}) == []
#guard Source.units (.word .D w91 {}) == [.word "the"]
#guard Surface.agrees "over $300" (dollars quantity)
#guard Surface.agrees "over 300 $" (dollars quantity)
#guard !Surface.agrees "over $301" (dollars quantity)
#guard !Surface.agrees "house my" (branch .NP [edge .Det (ChapterTwo.dp "my"),head (ChapterThree.nominal "house")])
#guard Surface.agrees "can't" (branch .VP [head (leaf .Vaux "ca"),edge .Mod (adverb "n't")])
#guard !Surface.agrees "can" (ChapterThree.tri .VP "can")
end Bank.SourceTests
