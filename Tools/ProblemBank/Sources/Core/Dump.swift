import Foundation
#if !canImport(SwiftUI)
public func runDump(_ out: String, _ only: String?) {
    var entries: [(String,[UInt16])] = []; var lines: [String] = []; var allIDs = Set<String>()
    func esc(_ s:String)->Any { s }
    let fh: FileHandle = { FileManager.default.createFile(atPath: out+"/bank.jsonl", contents:nil); return FileHandle(forWritingAtPath: out+"/bank.jsonl")! }()
    for p in ProblemBank.pools {
        var seen = Set<String>(); var found: [[(Int,MathProblem)]] = []
        for t in p.templates {
            precondition(allIDs.insert(t.id).inserted, t.id)
            var mine: [(Int,MathProblem)] = []
            for s in 0..<65536 where mine.count < 2500 {
                guard let q = ProblemBank.build(t, seed: s, subject: p.subject, level: p.level) else { continue }
                var k = q.displayPrimary+"|"+q.lowerBound+"|"+q.upperBound
                if case .choice(let o,_) = q.answerType, o.count > 0 { k += "" }
                if seen.insert(k).inserted { mine.append((s,q)) }
            }
            found.append(mine)
        }
        // water-fill to 10,000, plus one of each kind for Learn to show worked out
        let goal = 10_000 + p.templates.count
        var lo = 0, hi = 2500
        while lo < hi { let mid = (lo+hi)/2; if found.reduce(0,{ $0+min($1.count,mid) }) >= goal { hi = mid } else { lo = mid+1 } }
        var take = found.map { min($0.count, lo) }; var extra = take.reduce(0,+) - goal
        for i in take.indices where extra > 0 && take[i] == lo { take[i] -= 1; extra -= 1 }
        print("\(p.subject.rawValue) \(p.level.displayName): \(take.reduce(0,+)) from \(p.templates.count) types, cap \(lo) ; small:", zip(p.templates,found).filter{ $0.1.count<60 }.map{ "\($0.0.id)=\($0.1.count)" })
        for (i,t) in p.templates.enumerated() {
            let use = Array(found[i].prefix(take[i])); entries.append((t.id, use.map{ UInt16($0.0) }))
            for (s,q) in use {
                var o: [String:Any] = ["id":t.id,"s":s,"t":q.displayPrimary,"lo":q.lowerBound,"hi":q.upperBound,"a":q.answerDisplay,"e":q.explanation,"h":q.hint,"sub":p.subject.rawValue,"l":p.level.rawValue,"c":q.category.rawValue]
                if case .choice(let op,_) = q.answerType { o["o"] = op }
                lines.append(String(data: try! JSONSerialization.data(withJSONObject:o,options:[.sortedKeys]),encoding:.utf8)!)
            }
        }
        fh.write((lines.joined(separator:"\n")+"\n").data(using:.utf8)!); lines = []
    }
    try! ProblemBank.encode(entries).write(to: URL(fileURLWithPath: out+"/ProblemBank.bin"))
    print("types:", allIDs.count)
}
#endif
