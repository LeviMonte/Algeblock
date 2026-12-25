//
//  MoreKinds.swift
//  Algeblock
//
//  More ways of asking, for the levels people spend the most time in: tables,
//  graphs in words, models to read, and pictures to use instead of formulas.
//

import Foundation

// MARK: - SAT

private let t_s1_table: ProblemTemplate = T("s1.table", "Statistics", "Find the right total before you divide",
  "A table gives you several totals. Which one belongs on the bottom depends on who the question is asking about.") { g in
    let v = (0..<4).map { _ in g.i(2, 30) }, w = g.i(0, 3)
    let (a, b) = [(v[0], v[0] + v[1]), (v[0], v[0] + v[2]), (v[3], v.reduce(0, +)), (v[2] + v[3], v.reduce(0, +))][w]
    let q = ["What fraction of the juniors play a sport?", "What fraction of the students who play a sport are juniors?", "What fraction of all the students are seniors who don't play a sport?", "What fraction of all the students are seniors?"][w]
    return Q("A school club asked its members about sports.\nJuniors: \(v[0]) play, \(v[1]) don't\nSeniors: \(v[2]) play, \(v[3]) don't\n\(q)", Rat(a, b), "Who is the question about? How many of them are there?", ["The group is \(b) students", "\(a) of them count", "\(a)/\(b) = \(Rat(a, b).s)"]) }

private let t_s1_model: ProblemTemplate = T("s1.model", "Linear Equation", "The part that repeats gets the variable",
  "A one-time amount is added once. An amount per something is multiplied by how many of them there are.") { g in
    let a = g.i(5, 60), b = g.i(2, 20); guard a != b else { return nil }
    let (s, x) = g.pick([("A plumber charges $\(a) to show up and $\(b) for each hour of work", "h hours"), ("A gym costs $\(a) to join and $\(b) a month", "m months"), ("A taxi charges $\(a) to start and $\(b) for each mile", "m miles"), ("A printer costs $\(a), and each ink refill costs $\(b)", "r refills")])
    let v = String(x.first!)
    return C("\(s). Which equation gives the total cost C for \(x)?", ["C = \(a) + \(b)\(v)", "C = \(b) + \(a)\(v)", "C = \(a + b)\(v)", "C = \(a)\(v) − \(b)"], "Which of the two amounts do you pay only once?", ["$\(a) is paid once", "$\(b) is paid \(v) times", "C = \(a) + \(b)\(v)"]) }

private let t_s2_meaning: ProblemTemplate = T("s2.meaning", "Slope", "Each number in a model says something about the story",
  "The number with nothing attached is the value at zero. The number multiplying the variable is the change for each single step.") { g in
    let a = 10 * g.i(5, 90), b = g.i(2, 30), w = g.i(0, 1) == 0
    let (thing, unit, start, rate) = g.pick([("the water in a tank, in liters, t minutes after a drain opens", "minute", "liters in the tank at the start", "liters leaving each minute"), ("the money on a bus card, in dollars, after t rides", "ride", "dollars on the card at the start", "dollars each ride costs"), ("the pages left in a book after t hours of reading", "hour", "pages in the book at the start", "pages read each hour")])
    return C("The equation y = \(a) − \(b)t gives \(thing). What does the \(w ? a : b) mean?", w ? ["The \(start)", "The \(rate)", "How many \(unit)s it takes to reach 0", "The amount left at the end"] : ["The \(rate)", "The \(start)", "How many \(unit)s it takes to reach 0", "The amount left after one \(unit)"], w ? "What is y when t is 0?" : "What happens to y when t goes up by 1?", [w ? "At t = 0, y = \(a)" : "Each time t goes up by 1, y drops by \(b)", w ? "So it's the starting amount" : "So it's the rate"]) }

private let t_s2_sysword: ProblemTemplate = T("s2.sysword", "Systems", "Two facts, two equations",
  "One sentence usually counts things and the other adds up their worth. Pretending everything was the cheap kind shows how much is left to explain.") { g in
    let x = g.i(3, 60), y = g.i(3, 60), p = g.i(2, 15), q = g.i(2, 15); guard p > q else { return nil }
    let (item, one, two) = g.pick([("tickets", "adult", "student"), ("tickets", "floor", "balcony"), ("shirts", "large", "small")])
    return Q("A group sold \(x + y) \(item) for $\(p * x + q * y). Each \(one) one cost $\(p) and each \(two) one cost $\(q). How many \(one) \(item) did they sell?", x, "If they had all been \(two) \(item), how much money would there be?", ["All \(two): \(x + y)·\(q) = $\((x + y) * q)", "Missing: $\((p - q) * x), and each \(one) one adds $\(p - q)", "\((p - q) * x)/\(p - q) = \(x)"]) }

private let t_s3_form: ProblemTemplate = T("s3.form", "Quadratics", "Different forms show different things",
  "Factored form shows where it hits zero, vertex form shows the highest or lowest point, and standard form shows the starting value. They're all the same parabola.") { g in
    let h = g.nz(9), d = g.i(1, 6), w = g.i(0, 2); let r = h - d, s = h + d, k = -d * d; guard r != 0, s != 0 else { return nil }
    func f(_ z: Int) -> String { "(x\(tail(-z)))" }
    let std = "y = " + poly([1, -2 * h, h * h + k]), fac = "y = \(f(r))\(f(s))", ver = "y = \(f(h))²\(tail(k))"
    let off = "y = x(x\(tail(-2 * h)))\(tail(h * h + k))"; guard off != std else { return nil }
    return C("The parabola \(std) can be written in other ways. Which way shows its \(["x-intercepts", "lowest point", "y-intercept"][w]) as numbers you can read right off?", [[fac, std, ver, off], [ver, std, fac, off], [std, fac, ver, "y = \(f(h))(x\(tail(-h)))\(tail(k))"]][w], ["Where is a product equal to zero?", "What's the smallest a square can be?", "What do you get when x = 0?"][w], [["A product is 0 when a factor is 0", "So \(fac) shows x = \(m(r)) and x = \(m(s))"], ["A square is never below 0", "So \(ver) shows the point (\(m(h)), \(m(k)))"], ["At x = 0 only the last number is left", "So \(std) shows \(m(h * h + k))"]][w]) }

private let t_s3_lintable: ProblemTemplate = T("s3.lintable", "Function", "A straight line needs only two points",
  "If equal steps in x always give equal steps in y, one step tells you the slope and any row gives you the rest.") { g in
    let a = g.nz(9), b = g.nz(20), x0 = g.i(-5, 5), st = g.i(2, 5), n = g.i(6, 20); func y(_ x: Int) -> Int { a * x + b }
    let xs = [x0, x0 + st, x0 + 2 * st], w = g.i(0, 1); guard !xs.contains(n), !xs.contains(0) else { return nil }
    let tb = xs.map { "x = \(m($0)): f(x) = \(m(y($0)))" }.joined(separator: "\n")
    return w == 0 ? Q("Some values of a linear function f are below.\n\(tb)\nWhat is f(\(n))?", y(n), "How much does f change when x goes up by 1?", ["Slope = \(m(a * st))/\(st) = \(m(a))", "f(x) = \(terms([(a, "x"), (b, "")]))", "f(\(n)) = \(m(y(n)))"])
                  : Q("Some values of a linear function f are below.\n\(tb)\nWhere does the graph of f cross the y-axis? Give the y-value.", b, "How much does f change when x goes up by 1?", ["Slope = \(m(a * st))/\(st) = \(m(a))", "f(0) = \(m(y(x0))) − (\(m(a)))(\(m(x0))) = \(m(b))"]) }

private let t_s4_identity: ProblemTemplate = T("s4.identity", "Quadratics", "If it's true for every x, choose the x that helps",
  "An identity holds for all x, so you can pick the value that wipes out what you don't care about, or just match coefficients.") { g in
    let a = g.nz(9), b = g.nz(9), c = g.nz(9), d = g.nz(9), w = g.i(0, 1); let A = a * c, B = a * d + b * c, K = b * d; guard B != 0 else { return nil }
    return w == 0 ? Q("(\(terms([(a, "x"), (b, "")])))(\(co(c, "x")) + k) = \(poly([A, B, K])) for every x. What is k?", d, "What do you get on both sides when x = 0?", ["At x = 0: \(m(b))·k = \(m(K))", "k = \(m(d))"])
                  : Q("(\(terms([(a, "x"), (b, "")])))(\(terms([(c, "x"), (d, "")]))) = px² + qx + r for every x. What is p + q + r?", A + B + K, "Which value of x turns the right side into p + q + r?", ["Put x = 1", "(\(m(a + b)))(\(m(c + d))) = \(m(A + B + K))"]) }

private let t_s4_nosol: ProblemTemplate = T("s4.nosol", "Quadratics", "Below the vertex there's nothing to hit",
  "x² + bx has a lowest value. Ask it to equal anything less and there are no real solutions. That's what a negative discriminant means.") { g in
    let b = 2 * g.nz(20), a = g.i(1, 4), h = b / 2; guard (h * h) % a == 0 else { return nil }
    let edge = h * h / a
    return Q("The equation \(poly([a, b])) + c = 0 has no real solutions, and c is an integer.".replacingOccurrences(of: poly([a, b]), with: terms([(a, "x²"), (b, "x")])) + " What is the smallest c could be?", edge + 1, "What makes a quadratic have exactly one solution? Which way do you go from there?", ["No real solutions: b² − 4ac < 0", "\(b * b) < \(4 * a)c, so c > \(edge)", "Smallest integer: \(edge + 1)"]) }

private let t_s4_recip: ProblemTemplate = T("s4.recip", "Quadratics", "Square the whole thing and the cross term is a constant",
  "(x + 1/x)² = x² + 2 + 1/x². The x's in the middle cancel each other, so knowing the sum tells you the sum of squares without ever finding x.") { g in
    let k = g.i(3, 30), a = g.i(1, 9), w = g.i(0, 2), minus = g.i(0, 1) == 0
    // x ± a/x = k
    let sq = minus ? k * k + 2 * a : k * k - 2 * a; guard sq > 0, a < k * k / 4 else { return nil }
    let given = "x \(minus ? "−" : "+") \(a)/x = \(k)"
    if w == 0 { return Q("If \(given), what is x² + \(a * a)/x²?", sq, "What happens to the middle term if you square both sides?", ["(x \(minus ? "−" : "+") \(a)/x)² = x² \(minus ? "−" : "+") \(2 * a) + \(a * a)/x²", "\(k * k) \(minus ? "+" : "−") \(2 * a) = \(sq)"]) }
    if w == 1 { let q = sq * sq - 2 * a * a; return Q("If \(given), what is x⁴ + \(ipow(a, 4))/x⁴?", q, "Can you do the same trick twice?", ["x² + \(a * a)/x² = \(sq)", "Square again: \(sq * sq) − \(2 * a * a) = \(q)"]) }
    let o = minus ? k * k + 4 * a : k * k - 4 * a
    return Q("If \(given), what is (x \(minus ? "+" : "−") \(a)/x)²?", o, "Expand both squares. How do they differ?", ["The two squares differ only in the middle term, by \(4 * a)", "\(k * k) \(minus ? "+" : "−") \(4 * a) = \(o)"]) }

private let t_s4_areavol: ProblemTemplate = T("s4.areavol", "Geometry", "Go through the length factor",
  "Areas grow with the square of the length factor and volumes with the cube. You can't jump from one to the other without finding the length factor first.") { g in
    let p = g.i(1, 5), q = g.i(1, 6), w = g.i(0, 1); guard p < q, Rat(p, q).d == q else { return nil }
    // A sphere holds the most for its surface: 36πV² ≤ A³. Real shapes hold less.
    let A = g.i(5, 60), V = g.i(1, 45); guard 130 * V * V <= A * A * A, 2500 * V * V >= A * A * A else { return nil }
    let m0 = w == 0 ? A : V, k = w == 0 ? V : A
    let s = g.pick(["cones", "cylinders", "pyramids", "bottles", "boxes"])
    return w == 0 ? Q("Two similar \(s) have surface areas of \(p * p * m0) cm² and \(q * q * m0) cm². The smaller one has a volume of \(p * p * p * k) cm³. What is the volume of the larger one, in cm³?", q * q * q * k, "What is the ratio of their lengths?", ["Areas: \(p * p)/\(q * q), so lengths: \(p)/\(q)", "Volumes: \(p * p * p)/\(q * q * q)", "\(p * p * p * k)·\(q * q * q)/\(p * p * p) = \(q * q * q * k)"])
                  : Q("Two similar \(s) have volumes of \(p * p * p * m0) cm³ and \(q * q * q * m0) cm³. The larger one has a surface area of \(q * q * k) cm². What is the surface area of the smaller one, in cm²?", p * p * k, "What is the ratio of their lengths?", ["Volumes: \(p * p * p)/\(q * q * q), so lengths: \(p)/\(q)", "Areas: \(p * p)/\(q * q)", "\(q * q * k)·\(p * p)/\(q * q) = \(p * p * k)"]) }

private let t_s4_roundtrip: ProblemTemplate = T("s4.roundtrip", "Rates", "Average speed is total distance over total time",
  "You spend longer at the slow speed, so it counts for more. Averaging the two speeds ignores that and always comes out too high.") { g in
    let a = g.i(4, 90), b = g.i(4, 90), w = g.i(0, 1); guard a != b else { return nil }; let v = Rat(2 * a * b, a + b); guard v.d <= 6 else { return nil }
    if w == 0 { return Q("Someone rides to a lake at \(a) km/h and comes back the same way at \(b) km/h. What was their average speed for the whole trip, in km/h?", v, "Which speed did they spend more time at? Try picking an easy distance.", ["One way d: total time = d/\(a) + d/\(b)", "2d ÷ (d/\(a) + d/\(b)) = 2·\(a)·\(b)/(\(a) + \(b))", "= \(v.s) km/h"]) }
    guard v.d == 1 else { return nil }
    return Q("Someone rides to a lake at \(a) km/h. How fast must they come back the same way to average \(v.s) km/h for the whole trip, in km/h?", b, "What does the average say about the total time for one unit of distance each way?", ["2/\(v.s) = 1/\(a) + 1/v", "1/v = \((Rat(2, v.n) - Rat(1, a)).s)", "v = \(b) km/h"]) }

private let t_s4_midline: ProblemTemplate = T("s4.touch", "Quadratics", "Touching once means one repeated solution",
  "Set the two equal. If they only touch, the quadratic you get is a perfect square, so its discriminant is zero.") { g in
    let r = g.nz(12), m0 = g.nz(12), a = g.i(1, 3), c = g.i(-60, 60)
    // y = ax² + bx + c touches y = m0 x + k at x = r
    let b = m0 - 2 * a * r, k = c - a * r * r, w = g.i(0, 1); guard b != 0 else { return nil }
    return w == 0 ? Q("The line y = \(co(m0, "x")) + k touches the parabola y = \(poly([a, b, c])) at exactly one point. What is k?", k, "Set them equal. What must the discriminant be?", ["\(poly([a, b - m0, c])) − k = 0 must have one solution", "\((b - m0) * (b - m0)) = 4·\(a)·(\(m(c)) − k)", "k = \(m(k))"])
                  : Q("The line y = \(terms([(m0, "x"), (k, "")])) touches the parabola y = \(poly([a, b, c])) at exactly one point. What is the x-value of that point?", r, "Set them equal. What kind of quadratic has only one solution?", ["\(poly([a, b - m0, c - k])) = 0", "= \(a == 1 ? "" : "\(a)")(x\(tail(-r)))²", "x = \(m(r))"]) }

let satBasicMore = [t_s1_table, t_s1_model], satIntermediateMore = [t_s2_meaning, t_s2_sysword]
let satAdvancedMore = [t_s3_form, t_s3_lintable, t_s4_sumsol, t_s4_volume, t_s4_expmodel, t_s4_identity], satExpertMore = [t_s4_nosol, t_s4_recip, t_s4_areavol, t_s4_roundtrip, t_s4_midline]

// MARK: - Algebra

private let t_a1_consec: ProblemTemplate = T("a1.consec", "Reasoning", "Balance around the middle",
  "Evenly spaced numbers average out to the middle one. So the total is just the middle times how many there are.") { g in
    let n = g.pick([3, 5, 7]), st = g.i(1, 3), c = g.i(10, 150), w = g.i(0, 1); let lo = c - st * (n / 2), hi = c + st * (n / 2); guard st < 3 || c % 3 == 0, st < 2 || st == 3 || true else { return nil }
    let kind = st == 1 ? "consecutive integers" : st == 2 ? (lo % 2 == 0 ? "consecutive even integers" : "consecutive odd integers") : "consecutive multiples of 3"
    return Q("The sum of \(n) \(kind) is \(n * c). What is the \(w == 0 ? "smallest" : "largest") one?", w == 0 ? lo : hi, "What must the middle number be?", ["Middle = \(n * c)/\(n) = \(c)", "\(n / 2) step\(n == 3 ? "" : "s") of \(st) \(w == 0 ? "down" : "up"): \(w == 0 ? lo : hi)"]) }

private let t_a1_pattern: ProblemTemplate = T("a1.pattern", "Reasoning", "What stays, and what gets added each time?",
  "If a pattern grows by the same amount every step, it's a line: the growth times the step number, plus whatever was there before step 1.") { g in
    let a = g.i(2, 12), b = g.i(1, 20), n = g.i(10, 90), w = g.i(0, 1)
    let s = (1...3).map { "\(a * $0 + b)" }.joined(separator: ", "), thing = g.pick(["tiles", "matchsticks", "dots"])
    return w == 0 ? Q("A pattern made of \(thing) keeps growing by the same amount. The first three figures use \(s) \(thing). How many does figure \(n) use?", a * n + b, "How many are added each time? What would figure 0 have?", ["Each figure adds \(a)", "Figure 0 would have \(b)", "\(a)·\(n) + \(b) = \(a * n + b)"])
                  : Q("A pattern made of \(thing) keeps growing by the same amount. The first three figures use \(s) \(thing). Which figure uses exactly \(a * n + b)?", n, "How many are added each time? What would figure 0 have?", ["Each figure adds \(a), and figure 0 would have \(b)", "(\(a * n + b) − \(b))/\(a) = \(n)"]) }

private let t_a1_scale: ProblemTemplate = T("a1.scale", "Linear Equation", "Take the same thing off both sides",
  "A balanced scale stays balanced if you do the same thing to each side. That's all an equation is.") { g in
    let x = g.i(2, 60), a = g.i(3, 9), b = g.i(1, 6), p = g.i(1, 90); guard a > b else { return nil }; let q = (a - b) * x + p; guard q <= 400 else { return nil }
    return Q("A scale balances. On the left are \(a) equal bags and a \(p) g weight. On the right are \(b) of the same bag\(b == 1 ? "" : "s") and a \(q) g weight. How much does one bag weigh, in grams?".replacingOccurrences(of: "\(b) of the same bag and", with: "\(b) of the same bags and"), x, "What can you take off both sides without tipping it?", ["Take \(b) bag\(b == 1 ? "" : "s") off each side: \(a - b) bag\(a - b == 1 ? "" : "s") + \(p) g = \(q) g", "Take off \(p) g: \(a - b) bag\(a - b == 1 ? "" : "s") = \(q - p) g", "One bag = \(x) g"]) }

private let t_a2_stream: ProblemTemplate = T("a2.stream", "Systems of Equations", "The current helps one way and hurts the other",
  "Speed over the ground is boat plus current going down and boat minus current going up. Adding those two speeds cancels the current.") { g in
    let b = g.i(3, 40), c = g.i(1, 20), t1 = g.i(1, 6), t2 = g.i(1, 6), w = g.i(0, 1); guard b > c else { return nil }
    return Q("A boat goes \((b + c) * t1) km downstream in \(t1) hour\(t1 == 1 ? "" : "s") and \((b - c) * t2) km upstream in \(t2) hour\(t2 == 1 ? "" : "s"). \(w == 0 ? "How fast is the current" : "How fast would the boat go in still water"), in km/h?", w == 0 ? c : b, "What is the boat's speed over the ground each way?", ["Down: b + c = \(b + c). Up: b − c = \(b - c)", w == 0 ? "Subtract: 2c = \(2 * c)" : "Add: 2b = \(2 * b)", "\(w == 0 ? c : b) km/h"]) }

private let t_a3_compose: ProblemTemplate = T("a3.compose", "Functions", "Work from the inside out",
  "f(g(x)) means g goes first and f gets whatever g made. To undo the pair, peel off the outside one first.") { g in
    let a = g.nz(6), b = g.nz(12), c = g.nz(6), d = g.nz(12), x = g.nz(9), w = g.i(0, 1); let G = c * x + d, v = a * G + b
    let f = terms([(a, "x"), (b, "")]), h = terms([(c, "x"), (d, "")])
    return w == 0 ? Q("f(x) = \(f) and g(x) = \(h). If f(g(x)) = \(m(v)), what is x?", x, "What must g(x) be, so that f turns it into \(m(v))?", ["f(something) = \(m(v)) needs something = \(m(G))", "\(h) = \(m(G))", "x = \(m(x))"])
                  : Q("f(x) = \(f) and g(x) = \(h). f(g(x)) and g(f(x)) are never equal, no matter what x is. How much bigger is f(g(x))? (Give a negative number if it's smaller.)", (a * d + b) - (c * b + d), "Write both out. What happens to the x's?", ["f(g(x)) = \(terms([(a * c, "x"), (a * d + b, "")]))", "g(f(x)) = \(terms([(a * c, "x"), (c * b + d, "")]))", "Difference: \(m((a * d + b) - (c * b + d)))"]).flatMap { (a * d + b) == (c * b + d) ? nil : $0 } }

let algebraBasicMore = [t_a1_consec, t_a1_pattern, t_a1_scale], algebraIntermediateMore = [t_a2_stream], algebraAdvancedMore = [t_a3_compose]

// MARK: - Derivatives

private let t_d1_avg: ProblemTemplate = T("d1.avg", "Limits", "Average rate is a slope between two points",
  "The derivative is what this turns into when the two points slide together. Between far-apart points, it's just rise over run.") { g in
    let a = g.nz(5), b = g.nz(9), c = g.nz(9), p = g.i(-4, 5), q = g.i(-4, 9); guard p < q else { return nil }
    return Q("Find the average rate of change of f(x) = \(poly([a, b, c])) from x = \(m(p)) to x = \(m(q)).", a * (p + q) + b, "Which two points on the graph does this connect?", ["f(\(m(q))) = \(m(polyVal([a, b, c], q))), f(\(m(p))) = \(m(polyVal([a, b, c], p)))", "Rise over run: \(m(polyVal([a, b, c], q) - polyVal([a, b, c], p)))/\(q - p) = \(m(a * (p + q) + b))"]) }

private let t_d1_sign: ProblemTemplate = T("d1.sign", "Reasoning", "f′ is the slope, not the height",
  "A function can be high and falling, or below zero and climbing. The sign of f′ only says which way it's headed.") { g in
    let x = g.i(-9, 9), h = g.nz(20), s = g.nz(12)
    let above = h > 0, up = s > 0
    let o = [(true, true), (true, false), (false, true), (false, false)].map { "The graph is \($0.0 ? "above" : "below") the x-axis and \($0.1 ? "rising" : "falling")" }
    let right = "The graph is \(above ? "above" : "below") the x-axis and \(up ? "rising" : "falling")"
    return C("f(\(m(x))) = \(m(h)) and f′(\(m(x))) = \(m(s)). What's true at x = \(m(x))?", [right] + o.filter { $0 != right }, "Which of the two numbers is a height, and which is a slope?", ["f = \(m(h)) is the height: \(above ? "above" : "below") the axis", "f′ = \(m(s)) is the slope: \(up ? "rising" : "falling")"]) }

private let t_d1_approx: ProblemTemplate = T("d1.approx", "Tangent Lines", "A table gives you slopes too",
  "The slope between neighbors on each side is usually the best guess for the slope in the middle, because the errors on the two sides nearly cancel.") { g in
    let x = g.i(1, 20), st = g.i(1, 5), a = g.i(-40, 60), b = g.i(-40, 60), c = g.i(-40, 60); guard a != c, b != a else { return nil }
    let v = Rat(c - a, 2 * st); guard x > st else { return nil }
    return Q("Some values of a smooth function are below.\nf(\(x - st)) = \(m(a))\nf(\(x)) = \(m(b))\nf(\(x + st)) = \(m(c))\nEstimate f′(\(x)) using the points on either side of it.", v, "What's the slope of the line joining the outer two points?", ["(\(m(c)) − (\(m(a))))/(\(x + st) − \(x - st))", "= \(m(c - a))/\(2 * st) = \(v.s)"]) }

private let t_d3_closed: ProblemTemplate = T("d3.closed", "Optimization", "Check the ends too",
  "On a closed interval the biggest value is either where the slope is zero or at an edge. Forgetting the edges is the classic way to lose this one.") { g in
    let r = g.i(-3, 3), s = g.i(-3, 6), k = g.i(-20, 20), p = g.i(-6, 2), q = g.i(1, 8); guard r < s, p < q, (r + s) % 2 == 0, p <= r, r <= q else { return nil }
    let cs = [2, -3 * (r + s), 6 * r * s, k], big = g.i(0, 1) == 0
    let cand = ([p, q, r] + (s <= q ? [s] : [])), vals = cand.map { polyVal(cs, $0) }; let v = big ? vals.max()! : vals.min()!
    return Q("Find the \(big ? "largest" : "smallest") value of f(x) = \(poly(cs)) for \(m(p)) ≤ x ≤ \(m(q)).", v, "Where could the \(big ? "highest" : "lowest") point be, besides where the slope is zero?", ["f′ = 6\(r == 0 ? "x" : "(x\(tail(-r)))")\(s == 0 ? "x" : "(x\(tail(-s)))"), zero at x = \(m(r)) and \(m(s))", zip(cand, vals).sorted { $0.0 < $1.0 }.map { "f(\(m($0.0))) = \(m($0.1))" }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined(separator: ", "), "\(big ? "Largest" : "Smallest"): \(m(v))"]) }

let derivativesBasicMore = [t_d1_avg, t_d1_sign, t_d1_approx], derivativesAdvancedMore = [t_d3_closed]

// MARK: - Integrals

private let t_i1_geom: ProblemTemplate = T("i1.geom", "Constant Rule", "Sometimes the graph is a shape you already know",
  "An integral is an area. If the region is a triangle or a piece of a circle, the area formula is faster than any antiderivative.") { g in
    let w = g.i(0, 1)
    if w == 0 { let r = g.i(1, 30), half = g.i(0, 1) == 0; let v = Rat(r * r, half ? 2 : 4)
        return Q("Find the integral of √(\(r * r) − x²) from x = \(half ? "−\(r)" : "0") to x = \(r). Give your answer divided by π.", v, "Square both sides of y = √(\(r * r) − x²). What shape is it?", ["x² + y² = \(r * r), top half: a circle of radius \(r)", "\(half ? "Half" : "A quarter") of π·\(r * r)", "Divided by π: \(v.s)"]) }
    let k = g.i(1, 9), h = g.i(1, 20), b = g.i(1, 20), a = g.i(0, 12); let v = Rat(k * (b * b + a * a), 2)
    return Q("Find the integral of \(k == 1 ? "" : "\(k)")|x − \(h)| from x = \(h - a) to x = \(h + b).".replacingOccurrences(of: "x = -", with: "x = −"), v, "Sketch it. What shapes are under the V?", [a == 0 ? "One triangle: base \(b), height \(k * b)" : "Two triangles: bases \(a) and \(b), heights \(k * a) and \(k * b)", a == 0 ? "½·\(b)·\(k * b) = \(v.s)" : "½·\(a)·\(k * a) + ½·\(b)·\(k * b) = \(v.s)"]) }

private let t_i1_riemann: ProblemTemplate = T("i1.riemann", "Integral Properties", "An integral starts out as a stack of rectangles",
  "Height times width, added up. Using left edges on a rising curve comes out too small, and right edges too big. Thinner rectangles close the gap.") { g in
    let a = g.i(1, 4), c = g.i(0, 9), n = g.pick([3, 4, 5]), st = g.i(1, 2), left = g.i(0, 1) == 0, over = g.i(0, 1) == 0
    let xs = (0..<n).map { ($0 + (left ? 0 : 1)) * st }, sum = xs.reduce(0) { $0 + (a * $1 * $1 + c) * st }
    if over && a > 0 { return C("You estimate the area under f(x) = \(poly([a, 0, c])) from x = 0 to x = \(n * st) with \(n) equal rectangles, using their \(left ? "left" : "right") edges for the heights. How does the estimate compare to the real area?", left ? ["Too small", "Too big", "Exactly right", "It depends on the number of rectangles"] : ["Too big", "Too small", "Exactly right", "It depends on the number of rectangles"], "Is the curve rising or falling? Where does each rectangle's top corner touch it?", ["The curve rises from 0 to \(n * st)", left ? "Each left edge is the lowest height in its strip" : "Each right edge is the highest height in its strip", left ? "Too small" : "Too big"]) }
    return Q("Estimate the area under f(x) = \(poly([a, 0, c])) from x = 0 to x = \(n * st) with \(n) equal rectangles, using their \(left ? "left" : "right") edges for the heights.", sum, "How wide is each rectangle? Where do you measure each height?", ["Width \(st), heights at x = \(xs.map { "\($0)" }.joined(separator: ", "))", "Heights: \(xs.map { "\(a * $0 * $0 + c)" }.joined(separator: ", "))", "Total: \(sum)"]) }

private let t_i1_graph: ProblemTemplate = T("i1.graph", "Integral Properties", "Distance counts everything; displacement lets it cancel",
  "Area under a velocity graph is how far you moved, and area below the axis is moving backward. Total distance adds it, displacement takes it away.") { g in
    let v1 = g.i(1, 20), t1 = g.i(1, 12), v2 = g.i(1, 20), t2 = g.i(1, 12), w = g.i(0, 1); guard v1 * t1 != v2 * t2 else { return nil }
    return Q("A robot rolls forward at \(v1) m/s for \(t1) s, then backward at \(v2) m/s for \(t2) s. \(w == 0 ? "How far is it from where it started" : "How far did it travel in all"), in meters?", w == 0 ? abs(v1 * t1 - v2 * t2) : v1 * t1 + v2 * t2, "Draw velocity against time. Which rectangle is below the axis?", ["Forward: \(v1 * t1) m. Backward: \(v2 * t2) m", w == 0 ? "|\(v1 * t1) − \(v2 * t2)| = \(abs(v1 * t1 - v2 * t2)) m" : "\(v1 * t1) + \(v2 * t2) = \(v1 * t1 + v2 * t2) m"]) }

private let t_i2_trap: ProblemTemplate = T("i2.trap", "Applications", "Join the dots and add up the trapezoids",
  "Averaging the left and right heights in each strip cancels most of what each one gets wrong by itself.") { g in
    let h = g.i(1, 6), v = (0..<4).map { _ in g.i(1, 40) }, s = g.i(0, 20); let a = Rat(h * (v[0] + 2 * v[1] + 2 * v[2] + v[3]), 2)
    let (what, u) = g.pick([("a pump's flow rate, in liters per minute", "liters"), ("a car's speed, in meters per second", "meters"), ("a factory's output, in parts per hour", "parts")])
    return Q("Readings of \(what), were taken every \(h) \(u == "liters" ? "min" : u == "meters" ? "s" : "h").\nAt \(s): \(v[0])\nAt \(s + h): \(v[1])\nAt \(s + 2 * h): \(v[2])\nAt \(s + 3 * h): \(v[3])\nUse three trapezoids to estimate the total number of \(u).", a, "What's the area of one strip if its top is a slanted line?", ["Each strip: \(h)·(average of its two heights)", "\(h)/2·(\(v[0]) + 2·\(v[1]) + 2·\(v[2]) + \(v[3]))", "= \(a.s)"]) }

private let t_i3_washer: ProblemTemplate = T("i3.washer", "Volumes", "Outer disk minus inner disk",
  "Each slice is a disk with a hole. Its area is πR² − πr². Squaring the difference R − r instead is the classic mistake.") { g in
    let a = g.i(1, 6), b = g.i(1, 4), k = g.i(0, 4); // y = ax above y = bx², meeting at x = a/b
    let x = Rat(a, b); guard x.d <= 2 else { return nil }
    let x3 = x * x * x, v = Rat(a * a) * x3 / Rat(3) - Rat(b * b) * x3 * x * x / Rat(5) + Rat(2 * k) * (Rat(a) * x * x / Rat(2) - Rat(b) * x3 / Rat(3))
    return Q("The region between y = \(co(a, "x")) and y = \(co(b, "x²")) is spun around the line y = \(k == 0 ? "0" : "−\(k)"). Find the volume divided by π.", v, "In one slice, what is the outer radius? The inner radius?", ["They meet at x = 0 and x = \(x.s)", "R = \(co(a, "x"))\(tail(k)), r = \(co(b, "x²"))\(tail(k))", "∫ (R² − r²) dx = \(v.s)"]) }

private let t_i3_cross: ProblemTemplate = T("i3.cross", "Volumes", "Volume is cross-section area, added up",
  "It doesn't have to be spun. If you know the area of every slice, integrate it, whatever shape the slices are.") { g in
    let a = g.i(1, 6), L = g.i(1, 9), w = g.i(0, 3)
    // base between y = 0 and y = a√x, 0..L
    let A = Rat(a * a * L * L, 2), f = [Rat(1), Rat(1, 2), Rat(1, 4), Rat(2)][w], v = A * f
    let shape = ["squares", "right triangles with two equal legs, one of them lying in the base", "right triangles whose height is half their base, with that base lying in the region", "rectangles twice as tall as they are wide, with their width lying in the region"][w]
    return Q("The base of a solid is the region under y = \(co(a, "√x")) from x = 0 to x = \(L). Slices perpendicular to the x-axis are \(shape). Find the volume.", v, "How wide is the slice at x? What's its area?", ["Width s = \(co(a, "√x"))", "Area = \(["s²", "½s²", "¼s²", "2s²"][w]) = \(f == Rat(1) ? "" : f.s + "·")\(a * a == 1 ? "" : "\(a * a)")x", "Volume = \(v.s)"]) }

let integralsBasicMore = [t_i1_geom, t_i1_riemann, t_i1_graph], integralsIntermediateMore = [t_i2_trap], integralsAdvancedMore = [t_i3_washer, t_i3_cross]
