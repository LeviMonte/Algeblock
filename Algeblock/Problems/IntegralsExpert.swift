//
//  IntegralsExpert.swift — BC-and-beyond: parts, partial fractions, multivariable, vector calculus, ODEs.
//

import Foundation

private let t_i4_ibpexp: ProblemTemplate = T("i4.ibpexp", "Integration by Parts", "Guess the shape of the answer: polynomial × eˣ",
  "Differentiating q(x)eˣ gives (q + q′)eˣ. So ∫p·eˣ is q·eˣ, where q + q′ = p. That's integration by parts done all at once.") { g in
    let a = g.nz(4), b = g.nz(6), h = g.i(1, 3); let c = -(a * h * h + b * h); guard c != 0 else { return nil }
    let P = [a, b + 2 * a, c + b]
    return I("(\(poly(P)))eˣ dx", "0", "\(h)", Rat(-c), "The answer has no e in it. What does that tell you about the antiderivative at x = \(h)?", ["Parts (twice) gives (\(poly([a, b, c])))eˣ", "At x = \(h) the polynomial is 0", "0 − (\(m(c))) = \(m(-c))"]) }

private let t_i4_ibptrig: ProblemTemplate = T("i4.ibptrig", "Integration by Parts", "Differentiate the part that dies out",
  "x becomes 1 after one derivative, while sine and cosine just cycle. Let u be the piece that gets simpler.") { g in
    let a = g.i(1, 20), n = g.i(1, 9), w = g.i(0, 1)
    if w == 0 { let v = Rat(a * (n % 2 == 1 ? 1 : -1), n); return Q("∫ from 0 to π of \(co(a, "x")) sin(\(co(n, "x"))) dx = cπ. Find c.", v, "Which factor gets simpler when you differentiate it?", ["u = \(co(a, "x")), dv = sin(\(co(n, "x"))) dx", "−\(a == 1 ? "" : "\(a)")x cos(\(co(n, "x")))/\(n) from 0 to π; the leftover ∫cos is 0", "cos(\(co(n, "π"))) = \(n % 2 == 1 ? "−1" : "1"), so c = \(v.s)"]) }
    let v = n % 2 == 1 ? Rat(-2 * a, n * n) : Rat(0); guard v.n != 0 else { return nil }
    return I("\(co(a, "x")) cos(\(co(n, "x"))) dx", "0", "π", v, "Which factor gets simpler when you differentiate it?", ["\(co(a, "x")) sin(\(co(n, "x")))/\(n) vanishes at both ends", "Left with \(co(a, "cos(\(co(n, "x")))"))/\(n * n) from 0 to π", "\(a)(−1 − 1)/\(n * n) = \(v.s)"]) }

private let t_i4_ibplog: ProblemTemplate = T("i4.ibplog", "Integration by Parts", "Let u be the logarithm",
  "You can't integrate ln x at sight, but its derivative is a plain 1/x. Parts trades the log for a power.") { g in
    let n = g.i(0, 6), k = g.i(1, 40); let v = Rat(-k, (n + 1) * (n + 1))
    return I("\(co(k, pw("x", n)))\(n == 0 ? (k == 1 ? "" : " ") : " ")ln(x) dx", "0", "1", v, "Which part has an easy derivative but a hard integral?", ["u = ln x, dv = \(co(k, n == 0 ? "" : pw("x", n))) dx", "x\(n == 0 ? "" : sup(n + 1)) ln x → 0 at both ends", "−∫₀¹ \(k)\(pw("x", n))/\(n + 1) dx = \(v.s)"]) }

private let t_i4_ibptable: ProblemTemplate = T("i4.ibptable", "Integration by Parts", "Use f and f′ values, not formulas",
  "∫x f′ dx = x f − ∫f dx works for any function. You don't need to know f, only a few of its values.") { g in
    let a = g.i(0, 4), b = g.i(1, 9), fa = g.nz(9), fb = g.nz(9), s = g.nz(20); guard b > a else { return nil }
    let v = b * fb - a * fa - s
    return Q("f is smooth, f(\(a)) = \(m(fa)), f(\(b)) = \(m(fb)), and ∫ from \(a) to \(b) of f(x) dx = \(m(s)). Find ∫ from \(a) to \(b) of x·f′(x) dx.", v, "Which rule trades f′ for f?", ["u = x, dv = f′ dx", "[x f(x)] = \(b)(\(m(fb))) − \(a)(\(m(fa))) = \(m(b * fb - a * fa))", "Minus \(m(s)): \(m(v))"]) }

private let t_i4_gamma: ProblemTemplate = T("i4.gamma", "Integration by Parts", "Every round of parts knocks the power down by one",
  "∫₀^∞ xⁿe^(−x) dx = n·∫₀^∞ xⁿ⁻¹e^(−x) dx, so it unwinds to n!. This is how factorials extend to non-integers.") { g in
    let n = g.i(1, 6), a = g.i(1, 5), k = g.i(1, 12); let v = Rat(k * fact(n), ipow(a, n + 1)); guard v.d <= 27 else { return nil }
    return I("\(co(k, pw("x", n)))e^(−\(co(a, "x"))) dx", "0", "∞", v, "What does one round of parts do to the power of x?", ["Substitute u = \(co(a, "x")): 1/\(a)\(sup(n + 1)) comes out", "∫₀^∞ u\(n == 1 ? "" : sup(n)) e^(−u) du = \(n)! = \(fact(n))", "= \(v.s)"]) }

private let t_i4_pfcoef: ProblemTemplate = T("i4.pfcoef", "Partial Fractions", "Cover up a factor and plug in its root",
  "At x = a every other term is wiped out once you multiply by (x − a). One substitution isolates one coefficient.") { g in
    let a = g.nz(8), b = g.nz(8), A = g.nz(9), B = g.nz(9), first = g.i(0, 1) == 0; guard a != b else { return nil }
    return Q("(\(poly([A + B, -(A * b + B * a)])))/((x\(tail(-a)))(x\(tail(-b)))) splits into A/(x\(tail(-a))) + B/(x\(tail(-b))). Find \(first ? "A" : "B").", first ? A : B, "Which value of x makes the other term disappear?", ["Cover (x\(tail(-(first ? a : b)))) and plug in x = \(m(first ? a : b))", "Top: \(m((A + B) * (first ? a : b) - (A * b + B * a))); remaining bottom: \(m(first ? a - b : b - a))", "= \(m(first ? A : B))"]) }

private let t_i4_pflog: ProblemTemplate = T("i4.pflog", "Partial Fractions", "Split it, then the logs combine into one",
  "Difference of two simple fractions means difference of two logs, which is the log of a ratio.") { g in
    let p = g.i(0, 6), d = g.i(1, 6), a = g.i(1, 6), b = g.i(2, 14), q = p + d; guard b > a else { return nil }
    let v = Rat((b + p) * (a + q), (b + q) * (a + p)); guard v.d <= 40 else { return nil }
    return Q("∫ from \(a) to \(b) of \(d)/(\(p == 0 ? "x" : "(x + \(p))")(x + \(q))) dx = ln(k). Find k.", v, "Can you write this as a difference of two simpler fractions?", ["= 1/(x\(tail(p))) − 1/(x + \(q))", "ln[(x\(tail(p)))/(x + \(q))] from \(a) to \(b)", "k = (\(b + p)/\(b + q))·(\(a + q)/\(a + p)) = \(v.s)"]) }

private let t_i4_dblrect: ProblemTemplate = T("i4.dblrect", "Double Integral", "Do the inside first, treating the other variable as a constant",
  "The inner integral gives the area of one slice. The outer one adds the slices into a volume.") { g in
    let a = g.i(1, 4), b = g.i(1, 4), p = 2 * g.nz(4), q = 2 * g.nz(4), r = g.nz(6)
    // ∫0^a∫0^b (p x + q y + r) dy dx
    let v = p / 2 * a * a * b + q / 2 * a * b * b + r * a * b; guard v != 0 else { return nil }
    return Q("Evaluate ∫₀^\(a) ∫₀^\(b) (\(terms([(p, "x"), (q, "y"), (r, "")]))) dy dx.", v, "While you integrate in y, what is x?", ["Inner: \(terms([(p * b, "x"), (q / 2 * b * b + r * b, "")]))", "Outer: ∫₀^\(a) of that dx", "= \(m(v))"]) }

private let t_i4_dbltri: ProblemTemplate = T("i4.dbltri", "Double Integral", "The inner limits describe the edge of the region",
  "For each x, y runs up to the slanted line. That's why the inner limit contains x. An outer limit never can.") { g in
    let s = g.i(1, 4), a = g.i(1, 4), i = g.i(0, 2), j = g.i(0, 2), k = g.i(1, 6); guard i + j > 0 else { return nil }
    let v = Rat(k * ipow(s, j + 1) * ipow(a, i + j + 2), (j + 1) * (i + j + 2)); guard v.d <= 12 else { return nil }
    return Q("R is the triangle with corners (0, 0), (\(a), 0) and (\(a), \(s * a)). Evaluate the double integral of \(co(k, pw("x", i) + pw("y", j))) over R.", v, "For a fixed x, how high does y go?", ["∫₀^\(a) ∫₀^(\(co(s, "x"))) \(co(k, pw("x", i) + pw("y", j))) dy dx", "Inner: \(Rat(k * ipow(s, j + 1), j + 1).s)x\(sup(i + j + 1))", "= \(v.s)"]) }

private let t_i4_swap: ProblemTemplate = T("i4.swap", "Double Integral", "If the inner integral is impossible, swap the order",
  "The region doesn't care which way you slice it. Slicing the other way often produces exactly the extra factor you need.") { g in
    let a = g.i(1, 9), w = g.i(0, 2), k = g.i(1, 12)
    switch w {
    case 0: return Q("∫₀^\(a) ∫ from y to \(a) of \(co(2 * k, "e^(x²)")) dx dy = \(co(k, "(e^N − 1)")). Find N.", a * a, "e^(x²) has no elementary antiderivative. What if you integrated in y first?", ["Region: 0 ≤ y ≤ x ≤ \(a)", "Swapped: ∫₀^\(a) \(co(2 * k, "x"))e^(x²) dx = \(co(k, "e^(x²)"))", "N = \(a * a)"])
    case 1: let v = Rat(k * a * a * a); guard v.n <= 2500 else { return nil }
        return Q("Evaluate ∫₀^\(a * a) ∫ from √y to \(a) of \(co(3 * k, "")) dx dy.", v, "Sketch the region. What is it if you slice it the other way?", ["Region: 0 ≤ y ≤ x², 0 ≤ x ≤ \(a)", "∫₀^\(a) \(co(3 * k, "x²")) dx = \(co(k, "x³"))", "= \(v.s)"])
    default: let n = g.i(1, 5); let v = Rat(k * ipow(2, n + 1) - k, 1); return Q("∫₀¹ ∫ from y to 1 of \(k * (n + 1) * 2)·(x² + 1)\(n == 1 ? "" : sup(n)) dx dy. Swap the order and evaluate.", v, "After swapping, what does the y-integral multiply by?", ["Region: 0 ≤ y ≤ x ≤ 1", "∫₀¹ \(k * (n + 1) * 2)x(x² + 1)\(n == 1 ? "" : sup(n)) dx = \(co(k, "(x² + 1)" + sup(n + 1)))", "\(k)(\(ipow(2, n + 1)) − 1) = \(v.s)"]) } }

private let t_i4_polar: ProblemTemplate = T("i4.polar", "Double Integral", "In polar coordinates, dA = r dr dθ",
  "A patch far from the center is wider for the same dθ. The extra r accounts for that, and leaving it out is the most common mistake.") { g in
    let R = g.i(1, 5), r0 = g.i(0, 3), n = g.pick([0, 2, 4]), k = g.i(1, 8), f = g.pick([1, 2, 4]); guard r0 < R else { return nil }
    let v = Rat(2 * k * (ipow(R, n + 2) - ipow(r0, n + 2)), (n + 2) * f); guard v.d <= 12 else { return nil }
    let part = f == 1 ? "" : (f == 2 ? "upper half of the " : "first-quadrant part of the ")
    let body = n == 0 ? "\(k)" : (n == 2 ? co(k, "(x² + y²)") : co(k, "(x² + y²)²"))
    return Q("Integrate \(body) over the \(part)\(r0 == 0 ? "disk x² + y² ≤ \(R * R)" : "ring \(r0 * r0) ≤ x² + y² ≤ \(R * R)"). The result is cπ. Find c.", v, "What is x² + y² in polar form? And what is dA?", ["dA = r dr dθ, so the integrand is \(co(k, pw("r", n + 1)))", "Angle covers \(f == 1 ? "2π" : (f == 2 ? "π" : "π/2"))", "c = \(v.s)"]) }

private let t_i4_triple: ProblemTemplate = T("i4.triple", "Triple Integral", "Slice the solid and add up the slices",
  "Any solid is a stack of cross-sections. For a tetrahedron the slices are shrinking similar triangles, which is where the 1/6 comes from.") { g in
    let a = g.i(1, 9), b = g.i(1, 9), c = g.i(1, 9), k = g.i(1, 6); let v = Rat(k * a * b * c, 6)
    return Q("A solid sits in the first octant under the plane x/\(a) + y/\(b) + z/\(c) = 1. Its density is \(k). Find its mass.", v, "What are the cross-sections perpendicular to an axis?", ["Volume = ⅓·base·height = ⅓·(½·\(a)·\(b))·\(c)", "Mass = \(k)·\(Rat(a * b * c, 6).s) = \(v.s)"]) }

private let t_i4_jacobian: ProblemTemplate = T("i4.jacobian", "Double Integral", "A linear map scales every area by |det|",
  "The Jacobian is how much a tiny square stretches. For a linear map it's the same everywhere, so areas just multiply.") { g in
    let a = g.nz(5), b = g.nz(5), c = g.nz(5), d = g.nz(5), p = g.i(1, 6), q = g.i(1, 6); let det = a * d - b * c; guard det != 0 else { return nil }
    return Q("The map x = \(terms([(a, "u"), (b, "v")])), y = \(terms([(c, "u"), (d, "v")])) sends the rectangle 0 ≤ u ≤ \(p), 0 ≤ v ≤ \(q) to a parallelogram in the xy-plane. Find the parallelogram's area.", abs(det) * p * q, "How much does this map stretch a 1 × 1 square?", ["|∂(x, y)/∂(u, v)| = |(\(m(a)))(\(m(d))) − (\(m(b)))(\(m(c)))| = \(abs(det))", "\(abs(det))·\(p * q) = \(abs(det) * p * q)"]) }

private let t_i4_greens: ProblemTemplate = T("i4.greens", "Vector Calculus", "Circulation around the edge = total curl inside",
  "Neighboring swirls cancel along shared edges, leaving only the boundary. A constant curl means you just multiply by area.") { g in
    let p = g.nz(9), q = g.nz(9), a = g.i(1, 8), b = g.i(1, 8), w = g.i(0, 2); let curl = q - p; guard curl != 0 else { return nil }
    let F = "F = ⟨\(co(p, "y")) + e^(x²), \(co(q, "x")) + sin(y³)⟩"
    switch w {
    case 0: return Q("\(F). Find the circulation ∮F·dr counterclockwise around the rectangle 0 ≤ x ≤ \(a), 0 ≤ y ≤ \(b).", curl * a * b, "Those e^(x²) and sin(y³) pieces look impossible. Do they contribute to the curl?", ["Green: ∮F·dr = ∬(Q_x − P_y) dA", "Q_x − P_y = \(m(q)) − (\(m(p))) = \(m(curl))", "\(m(curl))·\(a * b) = \(m(curl * a * b))"])
    case 1: return Q("\(F). The circulation ∮F·dr counterclockwise around the ellipse x²/\(a * a) + y²/\(b * b) = 1 is cπ. Find c.", curl * a * b, "What's the curl? What's the area of an ellipse?", ["Curl = \(m(curl)), a constant", "Ellipse area = π·\(a)·\(b)", "c = \(m(curl * a * b))"])
    default: return Q("\(F). Find ∮F·dr clockwise around the triangle (0, 0), (\(2 * a), 0), (0, \(b)).", -curl * a * b, "Green's theorem assumes a direction. Which one?", ["Curl = \(m(curl)), area = \(a * b)", "Counterclockwise gives \(m(curl * a * b)); clockwise flips the sign", "\(m(-curl * a * b))"]) } }

private let t_i4_conserv: ProblemTemplate = T("i4.conserv", "Vector Calculus", "For a gradient field, only the endpoints matter",
  "∇f·dr is the tiny change in f. Adding tiny changes along any path gives the total change, however the path twists.") { g in
    let a = g.nz(4), b = g.nz(5), x1 = g.i(-2, 2), y1 = g.i(-2, 2), x2 = g.i(-3, 3), y2 = g.i(-3, 3)
    func f(_ x: Int, _ y: Int) -> Int { a * x * x * y + b * y * y }
    let v = f(x2, y2) - f(x1, y1); guard v != 0, (x1, y1) != (x2, y2) else { return nil }
    return Q("Find ∫F·dr for F = ⟨\(co(2 * a, "xy")), \(terms([(a, "x²"), (2 * b, "y")]))⟩ along a wiggly path from (\(m(x1)), \(m(y1))) to (\(m(x2)), \(m(y2))).", v, "You aren't told the path. Why might that be fine?", ["F = ∇f with f = \(terms([(a, "x²y"), (b, "y²")]))", "f(end) = \(m(f(x2, y2))), f(start) = \(m(f(x1, y1)))", "= \(m(v))"]) }

private let t_i4_divergence: ProblemTemplate = T("i4.divergence", "Vector Calculus", "Flux out of a surface = total divergence inside",
  "Whatever flows out of one tiny box flows into its neighbor. Only the outer surface is left, so you can trade six surface integrals for one volume.") { g in
    let p = g.nz(6), q = g.nz(6), r = g.nz(6), a = g.i(1, 5), b = g.i(1, 5), c = g.i(1, 5), w = g.i(0, 1); let div = p + q + r; guard div != 0 else { return nil }
    let F = "F = ⟨\(co(p, "x")) + y², \(co(q, "y")) + z², \(co(r, "z")) + x²⟩"
    if w == 0 { return Q("Find the outward flux of \(F) through the surface of the box 0 ≤ x ≤ \(a), 0 ≤ y ≤ \(b), 0 ≤ z ≤ \(c).", div * a * b * c, "Would you rather do six surface integrals, or one volume?", ["div F = \(m(p)) + (\(m(q))) + (\(m(r))) = \(m(div))", "Volume = \(a * b * c)", "Flux = \(m(div * a * b * c))"]) }
    let R = a; let v = Rat(4 * div * R * R * R, 3)
    return Q("The outward flux of \(F) through the sphere x² + y² + z² = \(R * R) is cπ. Find c.", v, "Do the y², z² and x² terms add to the divergence?", ["div F = \(m(div))", "Volume = (4/3)π·\(R)³", "c = \(v.s)"]) }

private let t_i4_sepode: ProblemTemplate = T("i4.sepode", "Differential Equations", "Get all the y's on one side and all the x's on the other",
  "dy/dx = f(x)g(y) says the change in y per unit g(y) depends only on x. So each side can be integrated on its own.") { g in
    let k = g.i(2, 4), a = g.i(1, 3), y0 = g.i(1, 12), b = g.i(2, 6), w = g.i(0, 1)
    if w == 0 { let v = Rat(y0 * ipow(b, k), ipow(a, k)); guard v.d == 1, a != b else { return nil }
        return Q("dy/dx = \(k)y/x for x > 0, and y(\(a)) = \(y0). Find y(\(b)).", v, "Can you put every y on one side?", ["dy/y = \(k) dx/x", "ln y = \(k) ln x + C → y = Cx\(sup(k))", "y(\(b)) = \(y0)·(\(b)/\(a))\(sup(k)) = \(v.s)"]) }
    let s = y0 * y0 + k * (b * b - a * a); guard b > a, let v = isqrt(s) else { return nil }
    return Q("dy/dx = \(co(k, "x"))/y, y > 0, and y(\(a)) = \(y0). Find y(\(b)).", v, "Can you put every y on one side?", ["y dy = \(co(k, "x")) dx", "y² = \(co(k, "x²"))\(tail(y0 * y0 - k * a * a))", "y(\(b)) = √\(s) = \(v)"]) }

private let t_i4_linode: ProblemTemplate = T("i4.linode", "Differential Equations", "Make the left side a single product-rule derivative",
  "Multiplying by the integrating factor turns y′ + Py into (μy)′. Then one ordinary integral finishes it.") { g in
    let n = g.i(1, 3), q = g.i(0, 3), c = g.nz(12), k = g.i(1, 6), b = g.i(1, 4)
    // x y' + n y = k(n+q+1) x^{q+1} → (x^n y)' = k (n+q+1) x^{n+q} → y = k x^{q+1} + c x^{-n}
    let y1 = k + c; let v = Rat(k * ipow(b, q + 1)) + Rat(c, ipow(b, n)); guard b > 1, v.d <= 27 else { return nil }
    return Q("Solve y′ + \(n == 1 ? "" : "\(n)")y/x = \(co(k * (n + q + 1), pw("x", q))) for x > 0 with y(1) = \(m(y1)). Find y(\(b)).", v, "What could you multiply by to make the left side the derivative of a product?", ["Multiply by x\(n == 1 ? "" : sup(n)): (x\(n == 1 ? "" : sup(n))·y)′ = \(co(k * (n + q + 1), pw("x", n + q)))", "y = \(co(k, pw("x", q + 1))) \(c > 0 ? "+" : "−") \(abs(c))/x\(n == 1 ? "" : sup(n))", "y(\(b)) = \(v.s)"]) }

private let t_i4_charode: ProblemTemplate = T("i4.charode", "Differential Equations", "Try e^(rx) and solve for r",
  "Exponentials keep their shape when differentiated, so the equation becomes an ordinary polynomial in r. Starting values pick the mix.") { g in
    let r = g.nz(4), s = g.nz(4), A = g.nz(5), B = g.nz(5); guard r < s else { return nil }
    let y0 = A + B, yp = A * r + B * s; func two(_ k: Int) -> Rat { k >= 0 ? Rat(ipow(2, k)) : Rat(1, ipow(2, -k)) }
    let v = Rat(A) * two(r) + Rat(B) * two(s)
    let p = -(r + s), q = r * s
    return Q("Solve y″\(p == 0 ? "" : (p > 0 ? " + " : " − ") + co(abs(p), "y′")) \(q > 0 ? "+" : "−") \(co(abs(q), "y")) = 0 with y(0) = \(m(y0)) and y′(0) = \(m(yp)). What is y(ln 2)?", v, "Which exponentials solve it? Then what do the starting values tell you?", ["r²\(p == 0 ? "" : (p > 0 ? " + " : " − ") + co(abs(p), "r")) \(q > 0 ? "+" : "−") \(abs(q)) = 0 gives r = \(m(r)) and r = \(m(s))", "A + B = \(m(y0)) and \(m(r))A + (\(m(s)))B = \(m(yp)), so A = \(m(A)), B = \(m(B))", "At ln 2, e^(rx) = 2ʳ: y = \(v.s)"]) }

private let t_i4_logistic: ProblemTemplate = T("i4.logistic", "Differential Equations", "Track P/(K − P), and logistic growth is plain exponential growth",
  "Separating the variables gives ln(P/(K − P)). That ratio grows like eᵗ the whole way, even while P itself levels off.") { g in
    let a = g.i(2, 12), b = g.i(1, 9), j = g.i(1, 40), K = a * (b + 1) * j, n = b * (a - 1); guard n > 1, K <= 3000 else { return nil }
    let p0 = K / a, p1 = b * K / (b + 1); guard p1 > p0 else { return nil }
    return Q("A population follows dP/dt = P(1 − P/\(K)) and starts at \(p0). The time it takes to reach \(p1) equals ln(n). Find n.", n, "Separate the variables. What does the P side integrate to?",
             ["∫ dP/(P(1 − P/\(K))) = ln(P/(\(K) − P))", "Start: \(p0)/\(K - p0) = \(Rat(p0, K - p0).s)", "End: \(p1)/\(K - p1) = \(Rat(p1, K - p1).s)", "n = \(Rat(p1, K - p1).s) ÷ \(Rat(p0, K - p0).s) = \(n)"]) }

private let t_i4_euler: ProblemTemplate = T("i4.euler", "Differential Equations", "Follow the tangent line a short way, then re-aim",
  "Each step pretends the slope stays constant. It drifts away from the true curve, and smaller steps drift less.") { g in
    let a = g.nz(3), b = g.nz(3), y0 = g.nz(6), x0 = g.i(0, 3); let y1 = y0 + a * x0 + b * y0, y2 = y1 + a * (x0 + 1) + b * y1
    return Q("Use Euler's method with step size 1 to estimate y(\(x0 + 2)) if y′ = \(terms([(a, "x"), (b, "y")])) and y(\(x0)) = \(m(y0)).", y2, "What's the slope at the starting point? Where does that take you after one step?", ["Slope at (\(x0), \(m(y0))) = \(m(a * x0 + b * y0)) → y₁ = \(m(y1))", "Slope at (\(x0 + 1), \(m(y1))) = \(m(a * (x0 + 1) + b * y1)) → y₂ = \(m(y2))"]) }

private let t_i4_mixing: ProblemTemplate = T("i4.mixing", "Differential Equations", "Rate of change = rate in − rate out",
  "That one line is the whole model. Solve it and the distance from the final amount shrinks by the same fraction in every stretch of time.") { g in
    let c = g.i(1, 20), r = g.i(1, 12), V = 10 * g.i(1, 30), s0 = g.i(0, 60), w = g.i(0, 1); guard c * V <= 2500 else { return nil }
    if w == 0 { let k = g.i(2, 6), S = Rat(c * V) + Rat(s0 - c * V, k); guard V % r == 0, V / r > 1, S.d <= 3, s0 != c * V else { return nil }
        return Q("Brine with \(c) g/L of salt flows into a \(V) L tank at \(r) L/min, and the well-mixed solution drains at the same rate. The tank starts with \(s0) g of salt. How many grams of salt are in it after \(V / r)·ln(\(k)) minutes?", S, "Where does it end up in the long run? How far away does it start?",
                 ["Long run: \(c)·\(V) = \(c * V) g", "The gap fades like e^(−t/\(V / r)), so by then it's 1/\(k) as big", "\(c * V) − (\(c * V) − \(s0))/\(k) = \(S.s) g"]) }
    let v = Rat(c * r) - Rat(r * s0, V); guard v.d <= 12 else { return nil }
    return Q("Brine with \(c) g/L of salt flows into a \(V) L tank at \(r) L/min, and the well-mixed solution drains at the same rate. At the start there are \(s0) g of salt in the tank. How fast is the amount of salt changing at that moment, in g/min?", v, "How much salt comes in each minute? How much leaves?", ["In: \(c)·\(r) = \(c * r) g/min", "Out: \(r)·\(s0)/\(V) = \(Rat(r * s0, V).s) g/min", "\(v.s) g/min"]) }

private let t_i4_series: ProblemTemplate = T("i4.series", "Series", "Turn it into the geometric series you already know",
  "∑xⁿ from 0 is 1/(1 − x). Start later and you just take away the first terms. Differentiate it term by term and you get the ones with an n in front.") { g in
    let q = g.i(2, 9), p = g.i(1, 8), k = g.i(1, 12), w = g.i(0, 2); guard p < q else { return nil }; let x = Rat(p, q)
    let one = Rat(1) - x
    let v: Rat = w == 0 ? Rat(k) / one : (w == 1 ? Rat(k) * x / (one * one) : Rat(k) * x / one)
    guard v.d <= 30, x.n == p else { return nil }
    let t = w == 0 ? "∑ (n = 0 to ∞) \(k)·(\(x.s))ⁿ" : (w == 1 ? "∑ (n = 1 to ∞) \(k == 1 ? "" : "\(k)")n·(\(x.s))ⁿ" : "∑ (n = 1 to ∞) \(k)·(\(x.s))ⁿ")
    return Q("Find the exact sum of \(t).", v, "Which familiar series does this look like, or like the derivative of?", [w == 1 ? "∑nxⁿ = x/(1 − x)²" : (w == 0 ? "∑xⁿ from n = 0 is 1/(1 − x)" : "Starting at n = 1: x/(1 − x)"), "x = \(x.s)", "= \(v.s)"]) }

private let t_i4_radius: ProblemTemplate = T("i4.radius", "Series", "Convergence is about how fast terms shrink",
  "The ratio test compares each term to the last. A polynomial in n never matters in the limit. Only the geometric part does.") { g in
    let a = g.i(1, 9), b = g.i(1, 9), c = g.nz(9), k = g.i(1, 4); let R = Rat(b, a); guard R.n == b else { return nil }
    return Q("Find the radius of convergence of ∑ n\(k == 1 ? "" : sup(k))·\(a == 1 ? "" : "\(a)ⁿ")(x\(tail(-c)))ⁿ\(b == 1 ? "" : "/\(b)ⁿ").", R, "Take the ratio of consecutive terms. What does n\(k == 1 ? "" : sup(k)) contribute as n → ∞?", ["|ratio| → \(R.d == 1 && R.n == 1 ? "" : "(\(a)/\(b))")|x\(tail(-c))| < 1", "R = \(R.s)"]) }

private let t_i4_surface: ProblemTemplate = T("i4.surface", "Reasoning", "Choose the tool before you compute",
  "Hard-looking vector integrals usually hide one theorem that makes them easy. Look at what's closed, what's conservative and what has constant curl or divergence.") { g in
    let a = g.i(2, 40), (q, r, w1, w2, w3): (String, String, String, String, String) = g.pick([
        ("the flux of ⟨x + cos(yz), y, z⟩ out of a closed cube of side \(a)", "Divergence theorem", "Green's theorem", "Fundamental theorem for line integrals", "Parametrize all six faces"),
        ("∮(e^(x²) + 3y) dx + (5x + cos y) dy around a circle of radius \(a)", "Green's theorem", "Divergence theorem on a solid", "Parametrize the circle directly", "It is zero because the curve is closed"),
        ("∫∇f·dr along a spiral that starts and ends at known points, with \(a) turns", "Fundamental theorem for line integrals", "Green's theorem", "Parametrize the spiral", "Divergence theorem"),
        ("∬ of e^(−x² − y²) over a disk of radius \(a)", "Switch to polar coordinates", "Integrate in x first, then y", "Green's theorem", "Swap the order of dx and dy"),
        ("∮∇f·dr around a closed loop of length \(a), where f is smooth everywhere", "It is zero, with no computation", "Green's theorem with nonzero curl", "Parametrize the loop", "Not enough information")])
    return C("What's the best way to find \(q)?", [r, w1, w2, w3], "Is the curve or surface closed? Is the field a gradient?", ["Match the shape of the problem to a theorem", r]) }

let integralsExpert: [ProblemTemplate] = [
    t_i4_ibpexp, t_i4_ibptrig, t_i4_ibplog, t_i4_ibptable, t_i4_gamma, t_i4_pfcoef, t_i4_pflog,
    t_i4_dblrect, t_i4_dbltri, t_i4_swap, t_i4_polar, t_i4_triple, t_i4_jacobian, t_i4_greens,
    t_i4_conserv, t_i4_divergence, t_i4_sepode, t_i4_linode, t_i4_charode, t_i4_logistic, t_i4_euler,
    t_i4_mixing, t_i4_series, t_i4_radius, t_i4_surface,
]
