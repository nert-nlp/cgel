import Manual.FileAudit

/-! Raw input provides no independent linguistic assessments. Report
what can be checked and preserve an explicit unassessed status. -/
open Bank

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then throw (IO.userError "expected a .cgel path")
  let mut rc : UInt32 := 0
  for path in args do
    let parsed := Bank.Format.read (← IO.FS.readFile path)
    let .ok rs := parsed | do
      let msg := match parsed with | .error e => e | _ => ""
      IO.eprintln s!"{path} parse failure {msg}"
      rc := 1
      continue
    if let .error msg := Document.validate rs then
      IO.eprintln s!"{path} metadata failure {msg}"
      rc := 1
    for (r,i) in rs.zipIdx do
      let report := Manual.inspect r.tree
      IO.println s!"{path} record {i+1} — readings unassessed"
      IO.println (repr report)
      if report.structural.violations || !report.coordination.isEmpty ||
          !report.branching.isEmpty || !report.missingRelativeLinks.isEmpty || !report.tokenFailures.isEmpty ||
          report.punctuation == some false || report.graph == some false then rc := 1
      if report.projection.any (fun q => q.2 != .printedVP) then rc := 1
      if report.graph.isNone && rc == 0 then rc := 2
  return rc
