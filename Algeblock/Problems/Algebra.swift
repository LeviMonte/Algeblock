//
//  Algebra.swift — equations through sequences, counting, complex numbers and number theory.
//

import Foundation

private let t_a1_lin: ProblemTemplate = T("a1.lin", "Linear Equation", "Undo what was done to x, in reverse order",
  "An equation is a balance. Doing the same thing to both sides keeps it level, so you can peel off layers until x stands alone.") { g in
    let a = g.nz(12), x = g.nz(12), b = g.nz(30); guard a != 1 else { return nil }; return Q("Solve for x: \(poly([a, b])) = \(m(a * x + b))", x, "What was the last thing done to x?", ["\(b > 0 ? "Subtract" : "Add") \(abs(b)): \(co(a, "x")) = \(m(a * x))", "x = \(m(x))"]) }

private let t_a1_both: ProblemTemplate = T("a1.both", "Linear Equation", "Collect the x's on one side",
  "Subtracting the smaller x-term from both sides is just removing equal weights from a balance.") { g in
    let a = g.nz(9), c = g.nz(9), x = g.nz(9), b = g.nz(20); guard a != c else { return nil }
    return Q("Solve for x: \(poly([a, b])) = \(poly([c, a * x + b - c * x]))", x, "Which x-term would you rather get rid of?", ["\(m(a - c))x = \(m((a - c) * x))", "x = \(m(x))"]) }

private let t_a1_dist: ProblemTemplate = T("a1.dist", "Linear Equation", "Parentheses say: treat this as one thing",
  "You can distribute, or divide the outside number away first. Pick whichever keeps the numbers small.") { g in
    let a = g.nz(9), b = g.nz(9), x = g.nz(9), c = g.nz(20); guard x + b != 0 else { return nil }
    return Q("Solve for x: \(m(a))(x\(tail(b)))\(tail(c)) = \(m(a * (x + b) + c))", x, "Do you need to distribute, or is there a quicker first move?", ["\(m(a))(x\(tail(b))) = \(m(a * (x + b)))", "x\(tail(b)) = \(m(x + b))", "x = \(m(x))"]) }

private let t_a1_frac: ProblemTemplate = T("a1.frac", "Linear Equation", "Clear the fractions first",
  "Multiplying both sides by a common denominator changes the numbers, not the solution.") { g in
    let p = g.i(2, 6), q = g.i(2, 9), k = g.nz(6); guard p != q else { return nil }; let x = p * q * k, r = q * k + p * k
    return Q("Solve for x: x/\(p) + x/\(q) = \(m(r))", x, "What number do both \(p) and \(q) divide into?", ["Multiply by \(p * q): \(q)x + \(p)x = \(m(r * p * q))", "\(p + q)x = \(m(r * p * q))", "x = \(m(x))"]) }

private let t_a1_think: ProblemTemplate = T("a1.think", "Reasoning", "You can solve for the expression itself",
  "If you're asked for 6x + 9 and you know 2x + 3, just triple it. Finding x is a detour.") { g in
    let a = g.i(2, 7), b = g.nz(9), k = g.i(2, 9), v = g.nz(25), c = g.nz(12)
    return Q("If \(poly([a, b])) = \(m(v)), what is \(poly([a * k, b * k + c]))?", v * k + c, "Do you need x at all?", ["\(poly([a * k, b * k])) = \(k)·(\(m(v))) = \(m(v * k))", "Then \(c > 0 ? "add" : "subtract") \(abs(c)): \(m(v * k + c))"]) }

private let t_a1_ages: ProblemTemplate = T("a1.ages", "Linear Equation", "Name the unknown, then translate each sentence",
  "The difference between two ages never changes. Both people get older at the same rate.") { g in
    let k = g.i(2, 6), y = g.i(2, 20), n = g.i(1, 20), k0 = g.i(2, 9); let d = (k - 1) * (y + n), old = y + d; _ = k0; guard d >= 18, d <= 42, y <= 18 else { return nil }
    return Q("A mother is \(d) years older than her son. In \(n) year\(n == 1 ? "" : "s") she will be exactly \(k) times his age. How old is the son now?", y, "What about their ages never changes?", ["In \(n) years: s + \(d) + \(n) = \(k)(s + \(n))", "\(co(k - 1, "s")) = \(d) + \(n) − \(k * n)", "s = \(y)"]) }

private let t_a1_rate: ProblemTemplate = T("a1.rate", "Rates", "Add rates, not times",
  "Two workers together do more per hour. The fraction of the job done each hour adds up, but the hours themselves don't.") { g in
    let a = g.i(2, 40), b = g.i(2, 40); let v = Rat(a * b, a + b); guard v.d <= 3, a != b else { return nil }
    return Q("One pump empties a pool in \(a) hours and another empties it in \(b) hours. How many hours do they take working together?", v, "Will the answer be more or less than \(min(a, b))? What can you add?", ["Per hour: 1/\(a) + 1/\(b) = \((Rat(1, a) + Rat(1, b)).s) of the pool", "Time = \(v.s) hours"]) }

private let t_a1_ineq: ProblemTemplate = T("a1.ineq", "Linear Equation", "Multiplying by a negative flips the inequality",
  "3 < 5, but −3 > −5. Negation mirrors the number line, so the order reverses.") { g in
    let a = g.i(2, 9), n = g.nz(15), r = g.i(1, a), b = g.nz(20); // −a x + b > c  → x < (b−c)/a ; largest integer
    let c = b - (a * n + r); // x < n + r/a → largest integer n
    return Q("What is the largest whole number (integer) x with \(poly([-a, b])) > \(m(c))?", n, "What happens to > when you divide by \(m(-a))?", ["\(m(-a))x > \(m(c - b))", "x < \(Rat(a * n + r, a).s)", "Largest integer: \(m(n))"]) }

let algebraBasic: [ProblemTemplate] = [
    t_a1_lin, t_a1_both, t_a1_dist, t_a1_frac, t_a1_think, t_a1_ages, t_a1_rate, t_a1_ineq,
]

private let t_a2_factor: ProblemTemplate = T("a2.factor", "Factoring", "Find two numbers that multiply to c and add to b",
  "(x + p)(x + q) = x² + (p + q)x + pq. Factoring reads that backward. Then a product is zero only when a factor is.") { g in
    let p = g.nz(12), q = g.nz(12); guard p > q, p + q != 0 else { return nil }
    return Q("Find the larger solution of \(poly([1, -(p + q), p * q])) = 0.", p, "Which two numbers multiply to \(m(p * q)) and add to \(m(-(p + q)))?", ["(x\(tail(-p)))(x\(tail(-q))) = 0", "x = \(m(p)) or x = \(m(q))"]) }

private let t_a2_factor2: ProblemTemplate = T("a2.factor2", "Factoring", "With a leading coefficient, split the middle term",
  "Look for two numbers that multiply to a·c and add to b. Then group, and a shared factor appears.") { g in
    let a = g.i(2, 6), p = g.nz(9), q = g.nz(9); let r = Rat(-p, a); guard r.d == a, r != Rat(-q) else { return nil }
    return Q("One solution of \(poly([a, a * q + p, p * q])) = 0 is an integer. Find the other solution.", r, "What multiplies to \(m(a * p * q)) and adds to \(m(a * q + p))?", ["(\(poly([a, p])))(x\(tail(q))) = 0", "Integer root: \(m(-q))", "Other: \(r.s)"]) }

private let t_a2_disc: ProblemTemplate = T("a2.disc", "Quadratic Formula", "The discriminant counts solutions before you solve",
  "The ± only matters if what's under the root is positive. Zero gives one solution, and negative gives none.") { g in
    let a = g.i(1, 9), h = g.i(1, 12), s = g.i(1, 6); let b = 2 * a * h; _ = s
    return Q("For what value of k does the equation \(co(a, "x²")) + \(b)x + k = 0 have exactly one real solution?", a * h * h, "What must be under the square root for the ± to disappear?", ["b² − 4ac = 0", "\(b * b) = \(4 * a)k", "k = \(a * h * h)"]) }

private let t_a2_quadform: ProblemTemplate = T("a2.quadform", "Quadratic Formula", "The formula is completing the square, done once and for all",
  "−b/2a is the center of the parabola. The root part is how far each solution sits from it.") { g in
    let a = g.i(1, 6), p = g.nz(9), r = g.i(1, 12); let hi = Rat(p + r, a), lo = Rat(p - r, a) // a x² − 2p x + (p²−r²)/a
    guard (p * p - r * r) % a == 0, a > 1 || (p * p - r * r) != 0 else { return nil }; let c = (p * p - r * r) / a
    let big = g.i(0, 1) == 0
    return Q("Find the \(big ? "larger" : "smaller") solution of \(poly([a, -2 * p, c])) = 0.", big ? hi : lo, "Before the ±: where's the center of the two solutions?", ["b² − 4ac = \(4 * p * p) − (\(m(4 * a * c))) = \(4 * r * r)", "x = (\(m(2 * p)) ± \(2 * r))/\(2 * a)", "\(big ? "Larger" : "Smaller"): \((big ? hi : lo).s)"]) }

private let t_a2_vieta: ProblemTemplate = T("a2.vieta", "Quadratic Formula", "The coefficients already know the sum and product",
  "Expanding (x − r)(x − s) puts −(r + s) and rs right in the equation. You can use the solutions without finding them.") { g in
    let S = g.nz(12), P = g.nz(12), w = g.i(0, 2); guard S * S - 4 * P > 0 else { return nil }
    let eq = poly([1, -S, P])
    switch w {
    case 0: return Q("If r and s are the solutions of \(eq) = 0, find r² + s².", S * S - 2 * P, "Can you build r² + s² from r + s and rs?", ["r + s = \(m(S)), rs = \(m(P))", "r² + s² = (r + s)² − 2rs", "= \(S * S) − (\(m(2 * P))) = \(m(S * S - 2 * P))"])
    case 1: return Q("If r and s are the solutions of \(eq) = 0, find 1/r + 1/s.", Rat(S, P), "What do you get if you combine the two fractions?", ["1/r + 1/s = (r + s)/(rs)", "= \(m(S))/(\(m(P)))", "= \(Rat(S, P).s)"])
    default: return Q("If r and s are the solutions of \(eq) = 0, find (r − s)².", S * S - 4 * P, "How does (r − s)² differ from (r + s)²?", ["(r − s)² = (r + s)² − 4rs", "= \(S * S) − (\(m(4 * P)))", "= \(S * S - 4 * P)"]) } }

private let t_a2_sys: ProblemTemplate = T("a2.sys", "Systems of Equations", "Combine equations so one variable cancels",
  "Both equations are true at once, so any sum of multiples of them is also true. Choose the multiples that remove a letter.") { g in
    let x = g.nz(9), y = g.nz(9), a = g.nz(6), b = g.nz(6), c = g.nz(6), d = g.nz(6); guard a * d != b * c else { return nil }
    let wx = g.i(0, 1) == 0
    return Q("\(terms([(a, "x"), (b, "y")])) = \(m(a * x + b * y)) and \(terms([(c, "x"), (d, "y")])) = \(m(c * x + d * y)). Find \(wx ? "x" : "y").", wx ? x : y, "What could you multiply each equation by so the \(wx ? "y" : "x")'s cancel?", {
            // Scale each equation by the other's coefficient on the letter that goes.
            let (p, q) = wx ? (d, b) : (c, a), e1 = a * x + b * y, e2 = c * x + d * y, k = wx ? a * d - c * b : b * c - d * a
            return ["First equation × \(m(p)), second × \(m(q)), then subtract", "\(co(k, wx ? "x" : "y")) = \(m(e1 * p)) − \(e2 * q < 0 ? "(\(m(e2 * q)))" : m(e2 * q)) = \(m(e1 * p - e2 * q))", "\(wx ? "x" : "y") = \(m(wx ? x : y))"] }()) }

private let t_a2_sysexpr: ProblemTemplate = T("a2.sysexpr", "Systems of Equations", "Look at what you're asked for before solving",
  "Sometimes adding the two equations gives the answer directly. The individual values never matter.") { g in
    let p = g.i(1, 6), q = g.i(1, 6), k = g.i(2, 6), s = g.nz(20), u = g.nz(20); guard p != q else { return nil }; // px+qy=…, qx+py=…
    let T0 = (p + q) * s; _ = u
    let A = g.i(-30, 60)
    return Q("\(co(p, "x")) + \(co(q, "y")) = \(m(A)) and \(co(q, "x")) + \(co(p, "y")) = \(m(T0 - A)). Find \(k)x + \(k)y.", k * s, "What happens if you just add the equations?", ["Add: \(p + q)(x + y) = \(m(T0))", "x + y = \(m(s))", "\(k)(x + y) = \(m(k * s))"]) }

private let t_a2_nosol: ProblemTemplate = T("a2.nosol", "Systems of Equations", "Parallel lines never meet",
  "Same direction, different position: the left sides are multiples but the right sides aren't, so no point satisfies both.") { g in
    let a = g.nz(9), b = g.nz(9), t = g.nz(6), c = g.nz(12), d = g.nz(30); guard d != t * c, t != 1 else { return nil }
    return Q("For what value of k does the system \(terms([(a, "x"), (b, "y")])) = \(m(c)), kx \(b * t > 0 ? "+" : "−") \(co(abs(b * t), "y")) = \(m(d)) have NO solution?", a * t, "What do the graphs look like when there's no solution?", ["The y-coefficients are related by ×\(m(t))", "k = \(m(a))·(\(m(t))) = \(m(a * t))", "The right sides don't match, so the lines are parallel"]) }

private let t_a2_absv: ProblemTemplate = T("a2.absv", "Absolute Value", "|x − c| is a distance",
  "|x − 3| = 5 asks which points are 5 away from 3. Two answers, balanced around the center.") { g in
    let c = g.nz(20), d = g.i(1, 20), k = g.i(1, 6), e = g.nz(12), w = g.i(0, 1); let eq = "\(k == 1 ? "" : "\(k)")|x\(tail(-c))|\(tail(e)) = \(m(k * d + e))"
    return w == 0 ? Q("Find the smaller solution of \(eq).", c - d, "What does |x\(tail(-c))| measure on a number line?", ["|x\(tail(-c))| = \(d)", "x is \(d) away from \(m(c))", "Smaller: \(m(c - d))"])
                  : Q("Find the product of the solutions of \(eq).", c * c - d * d, "Can you get the product without finding each one?", ["x = \(m(c)) ± \(d)", "Product = \(c * c) − \(d * d) = \(m(c * c - d * d))"]) }

private let t_a2_remainder: ProblemTemplate = T("a2.remainder", "Polynomials", "The remainder is just the value at the root",
  "P(x) = (x − a)Q(x) + R. Put in x = a and the first part vanishes, leaving R. No long division needed.") { g in
    let cs = [g.nz(4), g.nz(6), g.nz(9), g.nz(12)], a = g.nz(3); return Q("Find the remainder when \(poly(cs)) is divided by x\(tail(-a)).", polyVal(cs, a), "What value of x makes the divisor zero?", ["R = P(\(m(a)))", "= \(sum([cs[0] * a * a * a, cs[1] * a * a, cs[2] * a, cs[3]])) = \(m(polyVal(cs, a)))"]) }

let algebraIntermediate: [ProblemTemplate] = [
    t_a2_factor, t_a2_factor2, t_a2_disc, t_a2_quadform, t_a2_vieta, t_a2_sys, t_a2_sysexpr, t_a2_nosol,
    t_a2_absv, t_a2_remainder,
]

private let t_a3_logdef: ProblemTemplate = T("a3.logdef", "Logarithms", "A log is an exponent",
  "log₂ 8 asks ‘2 to the what is 8?’ Every log rule is an exponent rule read backward.") { g in
    let b = g.i(2, 9), p = g.i(1, 12), q = g.i(1, 6); let bases: [(Int, Int, Int)] = [(4, 2, 2), (8, 2, 3), (9, 3, 2), (27, 3, 3), (16, 2, 4), (25, 5, 2), (32, 2, 5), (81, 3, 4)]; let (B, r, e) = g.pick(bases); _ = b; _ = q
    guard ipow(r, p) <= 20000 else { return nil }; let inv = g.i(0, 1) == 1; let v = Rat(inv ? -p : p, e)
    return Q("Evaluate log base \(B) of \(inv ? "1/" : "")\(ipow(r, p)).", v, "Can you write both numbers as powers of the same thing?", ["\(B) = \(r)\(sup(e)), \(ipow(r, p)) = \(r)\(sup(p))", "\(r)^(\(e)x) = \(r)^(\(m(inv ? -p : p)))", "x = \(v.s)"]) }

private let t_a3_logsolve: ProblemTemplate = T("a3.logsolve", "Logarithms", "Combine logs, then check the solutions",
  "Logs only accept positive inputs. Combining them can let in a fake solution that breaks the original equation.") { g in
    let p = g.i(1, 9), b = g.i(2, 6), k = g.i(1, 3); let P = ipow(b, k) // x(x − d) = P → x = p' where P = p·(p−d)
    guard P % p == 0, P / p != p else { return nil }; let q = P / p, x = max(p, q), d = x - min(p, q)
    return Q("Solve: log base \(b) of x + log base \(b) of (x − \(d)) = \(k).", x, "What does a sum of logs turn into? Which answers are allowed inside a log?", ["x(x − \(d)) = \(b)\(sup(k)) = \(P)", "x = \(x) or x = −\(min(p, q))", "Only x = \(x) keeps both logs defined"]) }

private let t_a3_logexpand: ProblemTemplate = T("a3.logexpand", "Logarithms", "Logs turn multiplying into adding",
  "Because aᵐ·aⁿ = aᵐ⁺ⁿ, the log of a product is the sum of the logs. Powers come out front.") { g in
    let u = g.nz(9), v = g.nz(9), p = g.i(2, 5), q = g.i(1, 5), r = g.i(1, 5)
    return Q("log(x) = \(m(u)) and log(y) = \(m(v)) (same base b). Find log(x\(sup(p))·y\(q == 1 ? "" : sup(q))/b\(r == 1 ? "" : sup(r))).", p * u + q * v - r, "What is the log base b of b itself?", ["= \(p) log x + \(co(q, "log y")) − \(r)", "= \(m(p * u)) + (\(m(q * v))) − \(r)", "= \(m(p * u + q * v - r))"]) }

private let t_a3_expeq: ProblemTemplate = T("a3.expeq", "Exponential Equation", "Match the bases, then match the exponents",
  "Exponential functions never repeat a value, so if two powers of the same base are equal, their exponents must be equal.") { g in
    let r = g.pick([2, 3, 5]), a = g.i(1, 4), b = g.i(1, 4), p = g.nz(5), c = g.i(1, 3), s = g.nz(6); let den = a * p - b * c; guard den != 0 else { return nil }
    let v = Rat(b * s, den); guard ipow(r, a) <= 625, ipow(r, b) <= 625, a != b, v.d <= 9 else { return nil }
    return Q("Solve for x: \(ipow(r, a))^(\(co(p, "x"))) = \(ipow(r, b))^(\(poly([c, s])))", v, "What number are both bases a power of?", ["\(r)^(\(co(a * p, "x"))) = \(r)^(\(poly([b * c, b * s])))", "\(co(a * p, "x")) = \(poly([b * c, b * s]))", "x = \(v.s)"]) }

private let t_a3_expquad: ProblemTemplate = T("a3.expquad", "Exponential Equation", "Look for a quadratic in disguise",
  "4ˣ is (2ˣ)². Call 2ˣ = u and it's an ordinary quadratic. But u can't be negative.") { g in
    let b = g.i(2, 5), n = g.i(1, 5), q = g.nz(20); let u = ipow(b, n); guard u <= 128, q != -u, q > 0 || isqrt(-q) == nil || true else { return nil }
    guard q > 0, q != u else { return nil }
    return Q("Solve for x: \(b * b)ˣ \(q - u >= 0 ? "+" : "−") \(abs(q - u))·\(b)ˣ − \(u * q) = 0", n, "How is \(b * b)ˣ related to \(b)ˣ?", ["u = \(b)ˣ: \(poly([1, q - u, -u * q], "u")) = 0", "u = \(u) or u = −\(q) (impossible)", "\(b)ˣ = \(u) → x = \(n)"]) }

private let t_a3_growth: ProblemTemplate = T("a3.growth", "Exponential Equation", "Count doublings, not years",
  "Exponential change multiplies by the same factor in equal times. So the only question is how many of those steps fit.") { g in
    let k = g.i(2, 4), n = g.i(1, 6), t = g.i(2, 40), s = 5 * g.i(1, 20), half = g.i(0, 1) == 0; guard ipow(k, n) * s <= 40000 else { return nil }
    let big = ipow(k, n) * s
    return Q("A quantity \(half ? "shrinks to 1/\(k) of its size" : "multiplies by \(k)") every \(t) days. How many days does it take to go from \(half ? big : s) to \(half ? s : big)?", n * t, "How many steps of ×\(half ? "1/\(k)" : "\(k)") is that?", ["Ratio: \(ipow(k, n)) = \(k)\(sup(n))", "\(n) step\(n == 1 ? "" : "s") of \(t) days = \(n * t) days"]) }

private let t_a3_square: ProblemTemplate = T("a3.square", "Completing the Square", "Rewrite to show where the vertex is",
  "a(x − h)² can't be less than zero for a > 0, so the leftover constant is the minimum. The algebra reveals the geometry.") { g in
    let a = g.nz(6), h = g.nz(9), k = g.nz(40), w = g.i(0, 2); let ps = poly([a, -2 * a * h, a * h * h + k]); let n = ["a", "h", "k"][w]
    guard w > 0 else { return nil }
    return Q("Write \(ps) in the form a(x − h)² + k. What is \(n)?", w == 1 ? h : k, "Half of the x-coefficient (after factoring out a) tells you what?", ["= \(m(a))(\(poly([1, -2 * h, 0])))\(tail(a * h * h + k))", "= \(m(a))(x\(tail(-h)))²\(tail(k))", "\(n) = \(m(w == 1 ? h : k))"]) }

private let t_a3_circle: ProblemTemplate = T("a3.circle", "Completing the Square", "A circle equation hides its center and radius",
  "Completing the square in x and y separately turns the mess into (distance from center)² = r².") { g in
    let h = g.nz(9), k = g.nz(9), r = g.i(1, 12); let c = h * h + k * k - r * r
    return Q("Find the radius of the circle x² + y²\(tail2(-2 * h, "x"))\(tail2(-2 * k, "y"))\(tail(c)) = 0.", r, "What do you need to add to make perfect squares?", ["(x\(tail(-h)))² + (y\(tail(-k)))² = \(h * h) + \(k * k) − (\(m(c)))", "= \(r * r)", "r = \(r)"]) }

private let t_a3_minsum: ProblemTemplate = T("a3.minsum", "Completing the Square", "Every square is at least zero",
  "Write the expression as squares plus a constant. The squares can all reach zero at once, so the constant is the minimum.") { g in
    let h = g.nz(9), k = g.nz(9), a = g.i(1, 4), c = g.nz(50); return Q("What is the smallest possible value of x² + \(co(a, "y²"))\(tail2(-2 * h, "x"))\(tail2(-2 * a * k, "y"))\(tail(c)), over all real x and y?", c - h * h - a * k * k, "Can x and y be chosen separately?", ["(x\(tail(-h)))² + \(a == 1 ? "" : "\(a)")(y\(tail(-k)))² + (\(m(c - h * h - a * k * k)))", "Both squares can be 0", "Minimum: \(m(c - h * h - a * k * k))"]) }

private let t_a3_inverse: ProblemTemplate = T("a3.inverse", "Functions", "The inverse answers: what input gives this output?",
  "You rarely need a formula for f⁻¹. Set f(x) equal to the number and solve.") { g in
    let a = g.nz(6), b = g.nz(12), c = g.nz(5), d = g.nz(9), x = g.nz(9); let den = c * x + d; guard den != 0, a * d != b * c, (a * x + b) % den == 0 else { return nil }
    return Q("f(x) = (\(poly([a, b])))/(\(poly([c, d]))). Find f⁻¹(\(m((a * x + b) / den))).", x, "What is this really asking about x?", { let v = (a * x + b) / den, k = a - v * c; return ["(\(poly([a, b])))/(\(poly([c, d]))) = \(m(v))", "\(poly([a, b])) = \(v * c == 0 ? "0" : poly([v * c, v * d]))", "\(co(k, "x")) = \(m(v * d - b))", "x = \(m(x))"] }()) }

private let t_a3_ratsimp: ProblemTemplate = T("a3.ratsimp", "Rational Equations", "Multiply out, then throw away forbidden values",
  "Clearing denominators can create a ‘solution’ that makes one of them zero. That one was never allowed.") { g in
    let p = g.nz(9), q = g.nz(9); guard p != q, p + q != 0 else { return nil }
    // x²/(x−p) = ((p+q)x − pq)/(x−p) → roots p (rejected), q
    return Q("Solve for x: x²/(x\(tail(-p))) = (\(poly([p + q, -p * q])))/(x\(tail(-p)))", q, "Which x is off limits from the start?", ["x² = \(poly([p + q, -p * q]))", "(x\(tail(-p)))(x\(tail(-q))) = 0", "x = \(m(p)) makes the bottom 0, so x = \(m(q))"]) }

let algebraAdvanced: [ProblemTemplate] = [
    t_a3_logdef, t_a3_logsolve, t_a3_logexpand, t_a3_expeq, t_a3_expquad, t_a3_growth, t_a3_square,
    t_a3_circle, t_a3_minsum, t_a3_inverse, t_a3_ratsimp,
]

private let t_a4_arith: ProblemTemplate = T("a4.arith", "Sequences", "Pair the first with the last",
  "Each pair from the outside in has the same sum. That's Gauss's trick: the sum is (number of terms) × (average of the ends).") { g in
    let a = g.i(-9, 20), d = g.nz(9), n = g.i(5, 24); let s = n * (2 * a + (n - 1) * d) / 2; guard s != 0 else { return nil }
    return Q("Find the sum of the first \(n) terms of the arithmetic sequence \(m(a)), \(m(a + d)), \(m(a + 2 * d)), …", s, "What does the first plus the last term equal? The second plus the second-last?", ["Last term: \(m(a)) + \(n - 1)(\(m(d))) = \(m(a + (n - 1) * d))", "\(n)·(\(m(a)) + (\(m(a + (n - 1) * d))))/2 = \(m(s))"]) }

private let t_a4_geo: ProblemTemplate = T("a4.geo", "Sequences", "An infinite sum can be finite if the terms shrink fast enough",
  "S = a + r·S, because the tail is a smaller copy of the whole. Solving gives a/(1 − r).") { g in
    let q = g.i(2, 9), p = g.nz(8), a = g.i(1, 40); guard abs(p) < q else { return nil }; let r = Rat(p, q); guard r.d == q else { return nil }; let s = Rat(a) / (Rat(1) - r); guard s.d <= 12 else { return nil }
    return Q("An infinite geometric series has first term \(a) and common ratio \(r.s). Find its sum.", s, "The series after the first term is a scaled copy of the whole. Scaled by what?", ["S = \(a) + (\(r.s))S", "S = \(a)/(1 − (\(r.s))) = \(s.s)"]) }

private let t_a4_geofind: ProblemTemplate = T("a4.geofind", "Sequences", "Divide two terms to cancel the starting value",
  "The unknown first term is in both. Dividing leaves only powers of the ratio.") { g in
    let r = g.nz(4), a = g.nz(9), i = g.i(2, 3), gap = g.pick([1, 3]); guard abs(r) > 1 else { return nil }; let t1 = a * ipow(r, i - 1), t2 = t1 * ipow(r, gap); guard abs(t2) <= 5000 else { return nil }
    return Q("In a geometric sequence, term \(i) is \(m(t1)) and term \(i + gap) is \(m(t2)). Find the first term.", a, "What happens if you divide those two terms?", [gap == 1 ? "r = \(m(t2))/(\(m(t1))) = \(m(r))" : "r\(sup(gap)) = \(m(t2 / t1)) → r = \(m(r))", "a = \(m(t1))/(\(m(r)))\(i == 2 ? "" : sup(i - 1)) = \(m(a))"]) }

private let t_a4_tele: ProblemTemplate = T("a4.tele", "Sequences", "Rewrite each term as a difference, and almost everything cancels",
  "1/(n(n + 1)) = 1/n − 1/(n + 1). In a long sum, each negative kills the next positive, and only the ends survive.") { g in
    let a = g.i(1, 6), n = g.i(3, 40), d = g.i(1, 3); guard n >= a + 4 else { return nil }; let v = Rat(1, a) - Rat(1, a + d * (n - a)); guard v.d <= 60 else { return nil }
    let l = a + d * (n - a)
    return Q("Evaluate \(d)/(\(a)·\(a + d)) + \(d)/(\(a + d)·\(a + 2 * d)) + … + \(d)/(\(l - d)·\(l)).", v, "Can you write \(d)/(\(a)·\(a + d)) as one fraction minus another?", ["\(d)/(\(a)·\(a + d)) = 1/\(a) − 1/\(a + d)", "Everything in the middle cancels: 1/\(a) − 1/\(l)", "= \(v.s)"]) }

private let t_a4_recur: ProblemTemplate = T("a4.recur", "Sequences", "Find the fixed point, and the rest is geometric",
  "Subtracting the value that maps to itself turns aₙ₊₁ = r·aₙ + c into pure multiplication.") { g in
    let r = g.pick([2, 3, -2, -1]), L = g.nz(9), k = g.nz(6), n = g.i(3, 7); let c = L - r * L; let v = L + k * ipow(r, n - 1); guard abs(v) <= 2000 else { return nil }
    return Q("A sequence has a₁ = \(m(L + k)) and aₙ₊₁ = \(r == -1 ? "−" : m(r))aₙ\(tail(c)). Find term number \(n).", v, "What value would stay the same forever under this rule?", ["Fixed point: L = \(m(L))", "aₙ − (\(m(L))) = \(m(k))·(\(m(r)))ⁿ⁻¹", "Term \(n) = \(m(v))"]) }

private let t_a4_count: ProblemTemplate = T("a4.count", "Counting", "Count choices, then divide out the repeats",
  "Order matters → multiply. If order doesn't matter, every group was counted once per arrangement, so divide by that many.") { g in
    let n = g.i(4, 12), k = g.i(2, 4), w = g.i(0, 2); func ch(_ a: Int, _ b: Int) -> Int { b > a ? 0 : (0..<b).reduce(1) { $0 * (a - $1) / ($1 + 1) } }
    switch w {
    case 0: let j = g.i(2, 9), i = g.i(1, 3); let v = ch(n, k) * ch(j, i); guard v <= 2500, i <= j else { return nil }; return Q("A club has \(n) juniors and \(j) seniors. How many ways can it choose a committee of \(k) juniors and \(i) senior\(i == 1 ? "" : "s")?", v, "Does the order you pick them in matter?", ["Juniors: C(\(n), \(k)) = \(ch(n, k))", "Seniors: C(\(j), \(i)) = \(ch(j, i))", "\(v)"])
    case 1: guard n >= 5 else { return nil }; let v = ch(n, k) - ch(n - 2, k - 2); return Q("From \(n) people, choose a team of \(k). Two of them refuse to be on the team together. How many teams are possible?", v, "Is it easier to count the good teams, or the bad ones?", ["All teams: \(ch(n, k))", "Teams with both: \(ch(n - 2, k - 2))", "\(v)"])
    default: let v = ch(n + k - 1, k - 1); let who = g.pick(["children", "boxes", "teams"]); return Q("How many ways can \(n) identical stickers be given to \(k) different \(who)? (Some may get none.)", v, "Picture the stickers in a row. How could dividers split them up?", ["\(n) stickers and \(k - 1) divider\(k == 2 ? "" : "s") in a row", "C(\(n + k - 1), \(k - 1)) = \(v)"]) } }

private let t_a4_binom: ProblemTemplate = T("a4.binom", "Counting", "Each term counts how many ways to pick that many x's",
  "Expanding (ax + b)ⁿ means choosing ax or b from each bracket. The coefficient counts the choices.") { g in
    let a = g.nz(3), b = g.nz(4), n = g.i(3, 6), k = g.i(1, 5); guard k < n else { return nil }; let c = (0..<k).reduce(1) { $0 * (n - $1) / ($1 + 1) }; let v = c * ipow(a, k) * ipow(b, n - k); guard abs(v) <= 2500 else { return nil }
    return Q("Find the coefficient of \(pw("x", k)) in (\(poly([a, b])))\(sup(n)).", v, "How many ways can you take the x-part from exactly \(k) of the \(n) brackets?", ["C(\(n), \(k)) = \(c)", "\(c)·(\(m(a)))\(sup(k))·(\(m(b)))\(sup(n - k))", "= \(m(v))"]) }

private let t_a4_complex: ProblemTemplate = T("a4.complex", "Complex Numbers", "i² = −1 turns algebra into rotation",
  "Multiplying by i rotates 90°. Multiplying by a number and its conjugate gives its length squared, which is always real.") { g in
    let a = g.nz(9), b = g.nz(9), c = g.nz(9), d = g.nz(9), w = g.i(0, 2); let n1: Int = a * a + b * b, n2: Int = c * c + d * d, len: Int = n1 * n2, re: Int = a * c - b * d, im: Int = b * c - a * d; let z1 = "(\(terms([(a, ""), (b, "i")])))", z2 = "(\(terms([(c, ""), (d, "i")])))"
    switch w {
    case 0: return Q("Find the real part of \(z1)\(z2).", re, "What does i·i contribute?", ["Real: \(m(a))·(\(m(c))) + (\(m(b)))(\(m(d)))i²", "= \(m(a * c)) − (\(m(b * d))) = \(m(re))"])
    case 1: let v = Rat(im, n2); guard v.d <= 41 else { return nil }; return Q("Write \(z1)/\(z2) as p + qi. Find q.", v, "What could you multiply top and bottom by to make the bottom real?", ["Multiply by the conjugate of \(z2)", "Bottom: \(n2); imaginary top: \(m(im))", "q = \(v.s)"])
    default: return Q("Find |\(z1)·\(z2)|², the squared absolute value of the product.", len, "Do lengths multiply when complex numbers multiply?", ["|zw|² = |z|²·|w|²", "= \(n1)·\(n2)", "= \(len)"]) } }

private let t_a4_mod: ProblemTemplate = T("a4.mod", "Number Theory", "Only remainders matter, and they repeat",
  "The last digit of a product depends only on last digits. With finitely many remainders, powers must fall into a cycle.") { g in
    let a = g.i(2, 60), n = g.i(20, 400), md = g.pick([10, 7, 5, 9, 11, 13]); guard a % md != 0, a % md != 1 else { return nil }; var r = 1; for _ in 0..<n { r = r * (a % md) % md }
    var cyc: [Int] = []; var x = 1; for _ in 0..<md { x = x * (a % md) % md; if cyc.contains(x) { break }; cyc.append(x) }
    guard cyc.count > 1 else { return nil }
    return Q(md == 10 ? "What is the last digit of \(a)^\(n)?" : "Find the remainder when \(a)^\(n) is divided by \(md).", r, "Compute the first few powers. When do the remainders start repeating?", ["Remainders of \(a), \(a)², \(a)³, … cycle: \(cyc.map(String.init).joined(separator: ", "))", "Cycle length \(cyc.count); position \(n) lands on \(r)"]) }

private let t_a4_divs: ProblemTemplate = T("a4.divs", "Number Theory", "Build a divisor by choosing a power of each prime",
  "Each prime's exponent can be anything from 0 up to its power in n. The choices are independent, so multiply.") { g in
    let a = g.i(1, 6), b = g.i(1, 4), c = g.i(0, 2), e = g.i(0, 1); let n = ipow(2, a) * ipow(3, b) * ipow(5, c) * ipow(7, e); guard n <= 40000 else { return nil }; let odd = g.i(0, 2)
    let v = odd == 0 ? (a + 1) * (b + 1) * (c + 1) * (e + 1) : (odd == 1 ? (b + 1) * (c + 1) * (e + 1) : a * (b + 1) * (c + 1) * (e + 1))
    return Q("How many positive \(["", "odd ", "even "][odd])divisors does \(n) have?", v, "Write \(n) as a product of primes. How is each divisor built?", ["\(n) = \([(2, a), (3, b), (5, c), (7, e)].filter { $0.1 > 0 }.map { "\($0.0)\($0.1 == 1 ? "" : sup($0.1))" }.joined(separator: "·"))", odd == 0 ? "Each exponent can be 0 up to its power" : (odd == 1 ? "Odd: no 2s allowed" : "Even: at least one 2"), "\(v)"]) }

private let t_a4_funceq: ProblemTemplate = T("a4.funceq", "Functions", "Plug in the partner value and solve the pair",
  "If the rule links f(x) and f(c − x), using it twice gives two equations in the same two unknowns.") { g in
    let a = g.i(2, 5), c = g.i(2, 12), p = g.nz(6), x = g.i(-6, 12), q = g.nz(9); guard 2 * x != c else { return nil }
    // f(x) + a f(c−x) = p x + q
    let r1 = p * x + q, r2 = p * (c - x) + q; let v = Rat(r1 - a * r2, 1 - a * a); guard v.d <= 6 else { return nil }
    return Q("For every x, f(x) + \(a)·f(\(c) − x) = \(poly([p, q])). Find f(\(m(x))).", v, "What equation do you get if you use \(m(c - x)) instead of \(m(x))?", ["f(\(m(x))) + \(a)f(\(m(c - x))) = \(m(r1))", "f(\(m(c - x))) + \(a)f(\(m(x))) = \(m(r2))", "Eliminate: f(\(m(x))) = \(v.s)"]) }

private let t_a4_amgm: ProblemTemplate = T("a4.amgm", "Inequalities", "For a fixed product, the sum is smallest when the parts are equal",
  "(√a − √b)² ≥ 0 rearranges to a + b ≥ 2√(ab). Equality happens only when a = b.") { g in
    let s = g.i(1, 30), k = g.i(1, 9), c = g.i(0, 20); let P = s * s; guard P % k == 0 else { return nil }
    return Q("For x > 0, find the smallest value of \(co(k, "x")) + \(P / k)/x\(tail(c)).", 2 * s + c, "What is the product of the two terms? Does it depend on x?", ["\(co(k, "x"))·(\(P / k)/x) = \(P), a constant", "Sum ≥ 2√\(P) = \(2 * s)", "Minimum \(2 * s + c)"]) }

private let t_a4_polyroots: ProblemTemplate = T("a4.polyroots", "Polynomials", "Coefficients are built from sums of root products",
  "Expanding (x − r)(x − s)(x − t) makes the x² coefficient −(r + s + t) and the constant −rst.") { g in
    let r = g.nz(6), s = g.nz(6), t = g.nz(6), w = g.i(0, 1); guard r < s, s < t else { return nil }; let e1 = r + s + t, e2 = r * s + s * t + r * t, e3 = r * s * t
    if w == 0 { return Q("The cubic \(poly([1, -e1, e2, -e3])) has three real roots. Find the sum of their squares.", e1 * e1 - 2 * e2, "Can you get this without finding the roots?", ["Sum = \(m(e1)); pairwise products sum = \(m(e2))", "Σr² = (Σr)² − 2Σrs", "= \(e1 * e1) − (\(m(2 * e2))) = \(e1 * e1 - 2 * e2)"]) }
    return Q("Two roots of \(poly([1, -e1, e2, -e3])) are \(m(r)) and \(m(s)). Find the third.", t, "What do all three roots add up to?", ["Sum of roots = \(m(e1))", "\(m(e1)) − (\(m(r))) − (\(m(s))) = \(m(t))"]) }

let algebraExpert: [ProblemTemplate] = [
    t_a4_arith, t_a4_geo, t_a4_geofind, t_a4_tele, t_a4_recur, t_a4_count, t_a4_binom, t_a4_complex,
    t_a4_mod, t_a4_divs, t_a4_funceq, t_a4_amgm, t_a4_polyroots,
]

/// " + 3x" / " − x"
private func tail2(_ c: Int, _ v: String) -> String { c == 0 ? "" : (c > 0 ? " + " : " − ") + co(abs(c), v) }
