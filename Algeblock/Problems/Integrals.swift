//
//  Integrals.swift — Calc I through multivariable and ODEs. Every value is exact; no e or π to approximate.
//

import Foundation

private let t_i1_const: ProblemTemplate = T("i1.const", "Constant Rule", "The area under a flat line is a rectangle",
  "∫c dx over [a, b] is just height × width. It works for negative c too: the area then counts as negative.") { g in
    let c = g.nz(20), a = g.i(-9, 9), b = g.i(-8, 15); guard b > a else { return nil }
    return I("\(m(c)) dx", m(a), m(b), Rat(c * (b - a)), "What shape is this region?", ["Height \(m(c)), width \(m(b)) − (\(m(a))) = \(b - a)", "\(m(c))·\(b - a) = \(m(c * (b - a)))"]) }

private let t_i1_power: ProblemTemplate = T("i1.power", "Power Rule", "Raise the power by one, divide by the new power",
  "Differentiating xⁿ⁺¹ brings down an extra n + 1. Dividing by it cancels that, so the derivative gives back xⁿ.") { g in
    let n = g.i(1, 5), k = g.i(1, 6), a = g.i(-2, 2), b = g.i(1, 5); guard b > a else { return nil }
    let c = k * (n + 1), v = k * (ipow(b, n + 1) - ipow(a, n + 1)); guard abs(v) <= 1500 else { return nil }
    return I("\(co(c, pw("x", n))) dx", m(a), m(b), Rat(v), "What function has \(co(c, pw("x", n))) as its derivative?", ["Antiderivative: \(co(k, pw("x", n + 1)))", "At \(m(b)): \(m(k * ipow(b, n + 1))); at \(m(a)): \(m(k * ipow(a, n + 1)))", "Difference: \(m(v))"]) }

private let t_i1_sum: ProblemTemplate = T("i1.sum", "Sum Rule", "Integrate each term on its own",
  "Area adds: stacking two functions stacks their areas. That's why the integral of a sum splits.") { g in
    let a = 3 * g.nz(3), b = 2 * g.nz(6), c = g.nz(9), lo = g.i(-3, 2), hi = g.i(1, 5); guard hi > lo else { return nil }
    let v = polyInt([a, b, c], lo, hi)
    return I("(\(poly([a, b, c]))) dx", m(lo), m(hi), v, "Can you break this into easier pieces?", ["Antiderivative: \(poly([a / 3, b / 2, c, 0]))", "At \(m(hi)): \(m(polyVal([a / 3, b / 2, c, 0], hi))); at \(m(lo)): \(m(polyVal([a / 3, b / 2, c, 0], lo)))", "= \(v.s)"]) }

private let t_i1_trig: ProblemTemplate = T("i1.trig", "Trig Integration", "Sine and cosine areas come from the unit circle",
  "∫cos is sin and ∫sin is −cos, so the area is a difference of unit-circle coordinates.") { g in
    let k = g.nz(20), c = g.i(0, 9)
    let (f, lo, hi, v, F) = g.pick([("cos(x)", "0", "π/2", 1, "sin(x)"), ("sin(x)", "0", "π", 2, "−cos(x)"), ("sin(x)", "0", "π/2", 1, "−cos(x)"), ("cos(x)", "−π/2", "π/2", 2, "sin(x)"),
                                    ("sec²(x)", "0", "π/4", 1, "tan(x)"), ("sec²(x)", "−π/4", "π/4", 2, "tan(x)"), ("cos(x)", "0", "3π/2", -1, "sin(x)"), ("sin(x)", "π/2", "π", 1, "−cos(x)")])
    // A symmetric odd piece adds variety without changing the area on symmetric limits.
    let sym = lo.hasPrefix("−"), body = sym && c > 0 ? "(\(co(k, f)) + \(co(c, "x"))) dx" : "\(co(k, f)) dx"
    return I(body, lo, hi, Rat(k * v), "Which function's derivative is \(f)?", ["Antiderivative of \(f): \(F)", sym && c > 0 ? "\(co(c, "x")) is odd, so it cancels on symmetric limits" : "Evaluate at both ends", "\(m(k))·(\(m(v))) = \(m(k * v))"]) }

private let t_i1_net: ProblemTemplate = T("i1.net", "Sum Rule", "Areas below the axis count as negative",
  "The integral adds height × width with sign. Equal regions above and below cancel to zero even though the shapes are real.") { g in
    let s = 2 * g.i(1, 6), z = g.i(1, 8), b = g.i(2, 16); guard b > z, b != 2 * z else { return nil }
    let v = s / 2 * b * b - s * z * b
    return Q("The line y = \(poly([s, -s * z])) makes a triangle below the x-axis and another above it between x = 0 and x = \(b). Using only triangle areas, find ∫₀^\(b) (\(poly([s, -s * z]))) dx.", v,
             "Where does the line cross the axis? Which triangle is negative?", ["Crosses at x = \(z)", "Below: −½·\(z)·\(s * z) = −\(s * z * z / 2); above: ½·\(b - z)·\(s * (b - z)) = \(s * (b - z) * (b - z) / 2)", "Sum: \(m(v))"]) }

private let t_i1_combine: ProblemTemplate = T("i1.combine", "Integral Properties", "Integrals chain together like trips",
  "Going a → c equals a → b plus b → c. Reversing the direction flips the sign.") { g in
    let p = g.nz(20), q = g.nz(20), k = g.nz(6), a = g.i(0, 3), b = g.i(4, 6), c = g.i(7, 9)
    return Q("You know ∫ from \(a) to \(b) of f(x) dx = \(m(p)), and ∫ from \(c) to \(b) of f(x) dx = \(m(q)). Find ∫ from \(a) to \(c) of \(co(k, "f(x)")) dx.", k * (p - q),
             "One of those integrals runs backward. What does that do?", ["∫ from \(b) to \(c) = \(m(-q)) (flip the limits)", "∫ from \(a) to \(c) of f = \(m(p)) + (\(m(-q))) = \(m(p - q))", "Times \(m(k)): \(m(k * (p - q)))"]) }

private let t_i1_root: ProblemTemplate = T("i1.root", "Power Rule", "Roots are just fractional powers",
  "√x = x^(1/2), so the power rule works unchanged. Dividing by 3/2 means multiplying by 2/3.") { g in
    let k = g.i(1, 12), a = g.i(0, 6), b = g.i(1, 9); guard b > a else { return nil }
    let b3: Int = b * b * b, a3: Int = a * a * a, v: Int = 2 * k * (b3 - a3)
    return I("\(co(3 * k, "√x")) dx", "\(a * a)", "\(b * b)", Rat(v), "Can you write √x as a power?", ["\(co(3 * k, "x^(1/2)")) → \(co(2 * k, "x^(3/2)"))", "x^(3/2) at \(b * b) is \(b3); at \(a * a) is \(a3)", "= \(v)"]) }

private let t_i1_recip: ProblemTemplate = T("i1.recip", "Power Rule", "Negative powers follow the same rule",
  "1/x² = x⁻². Raise to −1 and divide by −1. Only x⁻¹ breaks the pattern, because you'd divide by zero.") { g in
    let a = g.i(1, 6), b = g.i(2, 12), k = g.i(1, 30); guard b > a else { return nil }; let v = Rat(k, a) - Rat(k, b); guard v.d <= 12 else { return nil }
    return I("\(k)/x² dx", "\(a)", "\(b)", v, "What power of x is 1/x²?", ["\(k)x⁻² → −\(k)/x", "−\(k)/\(b) + \(k)/\(a) = \(v.s)"]) }

private let t_i1_findk: ProblemTemplate = T("i1.findk", "Reasoning", "The unknown can hide in the limits",
  "The integral is still a number you can write down. Setting it equal to a target makes an ordinary equation.") { g in
    let k = g.i(2, 20), c = g.i(1, 12)
    return Q("Find the positive number b that makes ∫₀^b \(co(2 * c, "x")) dx = \(c * k * k).", k, "What is the integral, written in terms of b?", ["∫₀^b \(co(2 * c, "x")) dx = \(co(c, "b²"))", "b² = \(k * k)", "b = \(k)"]) }

private let t_i1_absv: ProblemTemplate = T("i1.absv", "Integral Properties", "Split where the inside changes sign",
  "|x − c| is two straight lines meeting at c. Geometry gives two triangles, both positive.") { g in
    let k = 2 * g.i(1, 5), c = g.i(1, 9), b = g.i(2, 18); guard b > c else { return nil }
    return I("\(k)|x − \(c)| dx", "0", "\(b)", Rat(k / 2 * (c * c + (b - c) * (b - c))), "Sketch it. What two shapes do you see?", ["Triangles with bases \(c) and \(b - c)", "½·\(k)·(\(c)² + \(b - c)²)", "= \(k / 2 * (c * c + (b - c) * (b - c)))"]) }

let integralsBasic: [ProblemTemplate] = [
    t_i1_const, t_i1_power, t_i1_sum, t_i1_trig, t_i1_net, t_i1_combine, t_i1_root, t_i1_recip, t_i1_findk,
    t_i1_absv,
]

private let t_i2_exp: ProblemTemplate = T("i2.exp", "Exponential Integration", "eˣ is its own antiderivative",
  "e^(kx) grows at k times its own height. Undoing that divides by k.") { g in
    let k = g.i(1, 3), n = g.i(2, 9), c = g.i(1, 12), lo = g.i(1, 4); guard n > lo else { return nil }
    let v = Rat(c * (ipow(n, k) - ipow(lo, k)), 1); guard v.n <= 2000 else { return nil }
    return I("\(co(c * k, "e^(\(co(k, "x")))")) dx", lo == 1 ? "0" : "ln \(lo)", "ln \(n)", v, "What does e^(ln \(n)) equal?", ["Antiderivative: \(co(c, "e^(\(co(k, "x")))"))", "e^(\(co(k, "ln \(n)"))) = \(ipow(n, k)); at the bottom, \(ipow(lo, k))", "\(c)(\(ipow(n, k)) − \(ipow(lo, k))) = \(v.s)"]) }

private let t_i2_expsum: ProblemTemplate = T("i2.expsum", "Exponential Integration", "Handle each exponential separately",
  "Products like (eˣ + a)² expand into plain exponentials. Then each piece is one line.") { g in
    let a = g.nz(6), n = g.i(2, 9); let v = Rat(n * n - 1, 2) + Rat(a * (n - 1))
    return I("eˣ(eˣ\(tail(a))) dx", "0", "ln \(n)", v, "Would multiplying it out help?", ["= e^(2x)\(a > 0 ? " + " : " − ")\(co(abs(a), "eˣ"))", "½(\(n)² − 1) + (\(m(a)))(\(n) − 1)", "= \(v.s)"]) }

private let t_i2_linsub: ProblemTemplate = T("i2.linsub", "U-Substitution", "A linear inside just rescales the width",
  "If u = ax + b then du = a dx: the picture is squeezed by a factor of a, so the area is divided by a.") { g in
    let a = g.i(2, 6), b = g.i(-6, 6), n = g.i(2, 4), hi = g.i(1, 3), k = g.i(1, 4)
    let u0 = b, u1 = a * hi + b, v = Rat(k * (ipow(u1, n + 1) - ipow(u0, n + 1))); guard b != 0, abs(v.n) <= 2000 else { return nil }
    return I("\(k * a * (n + 1))(\(poly([a, b])))\(sup(n)) dx", "0", "\(hi)", v, "What would you call u? What does dx become?", ["u = \(poly([a, b])), du = \(a) dx", "\(co(k, "u" + sup(n + 1))) from u = \(m(u0)) to \(m(u1))", "= \(v.s)"]) }

private let t_i2_xsub: ProblemTemplate = T("i2.xsub", "U-Substitution", "Look for a function sitting next to its own derivative",
  "The chain rule leaves the inside's derivative as a leftover factor. Spotting that factor lets you run the chain rule in reverse.") { g in
    let c = g.i(-4, 6), n = g.i(1, 4), hi = g.i(1, 3), k = g.i(1, 5); let u1 = hi * hi + c; let v = Rat(k * (ipow(u1, n + 1) - ipow(c, n + 1))); guard c != 0, abs(v.n) <= 2000 else { return nil }
    return I("\(co(2 * k * (n + 1), "x"))(x²\(tail(c)))\(n == 1 ? "" : sup(n)) dx", "0", "\(hi)", v, "Is part of this the derivative of another part?", ["u = x²\(tail(c)), du = 2x dx", "\(co(k, "u" + sup(n + 1))) from \(m(c)) to \(m(u1))", "= \(v.s)"]) }

private let t_i2_trigsub: ProblemTemplate = T("i2.trigsub", "Trig Integration", "sin and cos are each other's derivatives",
  "In sinⁿx·cos x the cos x is exactly du for u = sin x. The trig vanishes and leaves a power.") { g in
    let n = g.i(1, 9), k = g.i(1, 30), s = g.i(0, 1) == 0; let v = Rat(k, n + 1)
    return I("\(co(k, s ? "sin" : "cos"))\(n == 1 ? "" : sup(n))(x)·\(s ? "cos" : "sin")(x) dx", "0", "π/2", v, "Which factor could be du?", ["u = \(s ? "sin" : "cos")(x); the limits become \(s ? "0 to 1" : "1 to 0, and the minus sign flips them")", "∫₀¹ \(co(k, n == 1 ? "u" : "u" + sup(n))) du = \(v.s)"]) }

private let t_i2_log: ProblemTemplate = T("i2.log", "U-Substitution", "f′/f integrates to a logarithm",
  "The derivative of ln f is f′/f. When the top is the bottom's derivative, up to a constant, the answer is a log.") { g in
    let c = g.i(1, 9), b = g.i(1, 6), k = g.i(1, 3); let r = Rat(b * b + c, c); guard r.d <= 9 else { return nil }
    let v = Rat(ipow(r.n, k), ipow(r.d, k)); guard v.d <= 60 else { return nil }
    return Q("∫₀^\(b) \(co(2 * k, "x"))/(x² + \(c)) dx equals ln(k). Find k.", v, "How does the top compare with the derivative of the bottom?", ["u = x² + \(c): \(k == 1 ? "" : "\(k)·")ln(u) from \(c) to \(b * b + c)", "= \(k == 1 ? "" : "\(k)·")ln(\(r.s))", "k = \(v.s)"]) }

private let t_i2_between: ProblemTemplate = T("i2.between", "Area Between Curves", "Integrate top minus bottom",
  "Each vertical strip has height (top − bottom). The curves can sit anywhere, even below the axis, because only the gap matters.") { g in
    let p = g.i(-5, 4), w = g.i(1, 8), k = g.i(1, 5), q = p + w; let v = Rat(k * w * w * w, 6)
    let s = g.nz(3), c = g.nz(6)   // line y = s x + c, parabola y = kx² + …
    let P = [k, -k * (p + q) + s, k * p * q + c]
    return Q("Find the area enclosed between y = \(poly(P)) and y = \(poly([s, c])).", v, "Where do they cross? Which one is on top in between?", ["Difference: \(k == 1 ? "" : "\(k)")(x\(tail(-p)))(x\(tail(-q))), so they cross at x = \(m(p)) and \(m(q))".replacingOccurrences(of: "(x)", with: "x·"), "Area = ∫ top − bottom from \(m(p)) to \(m(q))", "= \(v.s)"]) }

private let t_i2_avg: ProblemTemplate = T("i2.avg", "Applications", "Average value is area divided by width",
  "It's the height of the rectangle with the same area. Averaging the endpoints only works for straight lines.") { g in
    let a = 3 * g.i(1, 4), b = 2 * g.nz(5), c = g.nz(9), hi = g.i(1, 6); let v = polyInt([a, b, c], 0, hi) / Rat(hi)
    return Q("Find the average value of f(x) = \(poly([a, b, c])) on the interval from 0 to \(hi).", v, "How would you turn an area into an average height?", ["∫₀^\(hi) f dx = \(polyInt([a, b, c], 0, hi).s)", "Divide by \(hi): \(v.s)"]) }

private let t_i2_acc: ProblemTemplate = T("i2.acc", "Applications", "The integral of a rate is the total change",
  "Water flowing at r(t) adds r(t) dt each instant. Start plus accumulated change gives the amount.") { g in
    let a = 2 * g.i(1, 5), b = g.i(0, 9), out = g.i(1, 8), s = g.i(5, 90), t = g.i(2, 9); let v = s + a / 2 * t * t + (b - out) * t
    // The tank must never run dry, or the model (and the question) stops making sense.
    guard out <= b || 2 * a * s > (out - b) * (out - b) else { return nil }
    return Q("A tank holds \(s) L. Water enters at \(poly([a, b], "t")) L/min and leaves at \(out) L/min. How many liters are in it after \(t) minutes?", v, "What's the net rate? What do you do with a rate to get a total?", ["Net rate: \(poly([a, b - out], "t"))", "∫₀^\(t) = \(m(v - s))", "\(s) + (\(m(v - s))) = \(v) L"]) }

private let t_i2_sym: ProblemTemplate = T("i2.sym", "Integral Properties", "Odd functions cancel on symmetric limits",
  "An odd function's left side is the exact negative of its right side. You can delete those terms without computing anything.") { g in
    let a = g.i(1, 4), k = 3 * g.nz(6), p = g.nz(12), c = g.nz(9), n = 2 * g.i(1, 4) + 1; let v = 2 * (k / 3 * a * a * a + c * a)
    guard abs(v) <= 2000 else { return nil }
    let odd = g.pick(["sin(x³)", "x cos(x)", "x\(sup(n))", "tan(x/9)", "x/(x² + 1)"])
    return I("(\(co(p, odd)) \(k > 0 ? "+" : "−") \(abs(k))x²\(tail(c))) dx", "−\(a)", "\(a)", Rat(v), "Which terms are odd? What happens to them here?", ["\(odd) is odd: contributes 0", "Even part: 2∫₀^\(a) (\(terms([(k, "x²"), (c, "")]))) dx", "= \(m(v))"]) }

let integralsIntermediate: [ProblemTemplate] = [
    t_i2_exp, t_i2_expsum, t_i2_linsub, t_i2_xsub, t_i2_trigsub, t_i2_log, t_i2_between, t_i2_avg,
    t_i2_acc, t_i2_sym,
]

private let t_i3_usub: ProblemTemplate = T("i3.usub", "U-Substitution", "Rewrite everything in u, leftovers included",
  "When an extra x survives, solve u = … for x. The substitution still works. It just gives a polynomial instead of one power.") { g in
    let c = g.i(1, 3), k = g.i(1, 6)
    // ∫ 15k x √(x+c²…)
    let a = c * c, b = g.i(c + 1, 6); let hi = b * b - a
    let v = Rat(k) * (Rat(6) * Rat(ipow(b, 5) - ipow(c, 5)) - Rat(10 * a) * Rat(ipow(b, 3) - ipow(c, 3))); guard v.n <= 2500 else { return nil }
    return I("\(15 * k)x√(x + \(a)) dx", "0", "\(hi)", v, "If u = x + \(a), what is x?", ["x = u − \(a): \(15 * k)∫(u − \(a))√u du", "= \(k)[6u^(5/2) − \(10 * a)u^(3/2)] from \(a) to \(b * b)", "= \(v.s)"]) }

private let t_i3_rootsub: ProblemTemplate = T("i3.rootsub", "U-Substitution", "Let u be what's under the root",
  "x dx is half the derivative of x². That one x is exactly what the square root needs.") { g in
    let (p, q, r) = g.pick([(3, 4, 5), (4, 3, 5), (5, 12, 13), (12, 5, 13), (8, 6, 10), (6, 8, 10), (15, 8, 17), (8, 15, 17)]), k = g.i(1, 30), w = g.i(0, 2)
    if w == 0 { return I("\(co(k, "x"))/√(x² + \(p * p)) dx", "0", "\(q)", Rat(k * (r - p)), "What is the derivative of √(x² + \(p * p))?", ["Antiderivative: \(co(k, "√(x² + \(p * p))"))", "√\(r * r) − √\(p * p) = \(r) − \(p)", "= \(k * (r - p))"]) }
    if w == 1 { return I("\(co(k, "x"))/√(\(r * r) − x²) dx", "0", "\(q)", Rat(k * (r - p)), "What's the derivative of √(\(r * r) − x²)?", ["Antiderivative: −\(co(k, "√(\(r * r) − x²)"))", "\(co(k, "(√\(r * r) − √\(p * p))"))", "= \(k * (r - p))"]) }
    return I("\(3 * k)x√(\(r * r) − x²) dx", "\(q)", "\(r)", Rat(k * p * p * p), "Which part's derivative is sitting outside the root?", ["u = \(r * r) − x²: antiderivative −\(co(k, "(\(r * r) − x²)^(3/2)"))", "= \(co(k, "(\(p * p))^(3/2)"))", "= \(k * p * p * p)"]) }

private let t_i3_trigsub: ProblemTemplate = T("i3.trigsub", "Trig Substitution", "Turn a root into a side of a right triangle",
  "√(a² − x²) is the leg of a triangle with hypotenuse a. Setting x = a sinθ turns it into a cosθ and the root disappears.") { g in
    let a = g.i(1, 12), k = g.i(1, 12), w = g.i(0, 4)
    switch w {
    case 0: return Q("∫₀^\(a) \(co(4 * k, "√(\(a * a) − x²)")) dx = nπ. Find n.", k * a * a, "What curve is y = √(\(a * a) − x²)?", ["x = \(a) sinθ, or notice a quarter circle of radius \(a)", "\(4 * k)·¼π(\(a)²) = \(k * a * a)π"])
    case 1: return Q("∫₀^\(a) \(4 * k)/(x² + \(a * a)) dx = nπ. Find n.", Rat(k, a), "Which substitution makes x² + \(a * a) a single square?", ["x = \(a) tanθ, dx = \(a) sec²θ dθ", "\(4 * k)·(1/\(a))·(π/4)", "n = \(Rat(k, a).s)"])
    case 2: return Q("∫ from 0 to \(a) of \(2 * k)/√(\(a * a) − x²) dx = nπ. Find n.", k, "What angle has sine x/\(a)?", ["x = \(a) sinθ turns the integrand into \(2 * k) dθ", "θ runs from 0 to π/2", "n = \(k)"])
    case 3: return Q("∫ from −\(a) to \(a) of (x\(tail(k)))√(\(a * a) − x²) dx = nπ. Find n.", Rat(k * a * a, 2), "Split it. Which half vanishes by symmetry?", ["x√(\(a * a) − x²) is odd → 0", "\(k)·(half-disk area) = \(k)·½π·\(a * a)", "n = \(Rat(k * a * a, 2).s)"])
    default: return I("\(k * a * a)/(x² + \(a * a))^(3/2) dx", "0", "\(Rat(3 * a, 4).s)", Rat(3 * k, 5), "Draw a right triangle with legs x and \(a). What is x/hypotenuse?", ["x = \(a) tanθ gives \(k == 1 ? "" : "\(k)")∫cosθ dθ = \(co(k, "sinθ"))", "At the top x/√(x² + \(a * a)) = 3/5", "= \(Rat(3 * k, 5).s)"]) } }

private let t_i3_disk: ProblemTemplate = T("i3.disk", "Volumes", "Spin a curve and slice it into disks",
  "Each slice is a thin cylinder of area πr². The radius is squared before integrating, not after.") { g in
    let k = g.i(1, 8), h = g.i(1, 6), w = g.i(0, 2)
    if w == 0 { return Q("The region under y = √(\(co(2 * k, "x"))) from x = 0 to x = \(h) is spun around the x-axis. Its volume is nπ. Find n.", k * h * h, "What is the area of one circular slice?", ["Slice area: π·\(co(2 * k, "x"))", "∫₀^\(h) \(co(2 * k, "x")) dx = \(k * h * h)"]) }
    if w == 1 { return Q("The region under y = \(co(k, "x")) from x = 0 to x = \(h) is spun around the x-axis. Its volume is nπ. Find n.", Rat(k * k * h * h * h, 3), "What solid is this? What's a slice's radius?", ["∫₀^\(h) (\(co(k, "x")))² dx = \(co(k * k, "x³/3")) at \(h)", "n = \(Rat(k * k * h * h * h, 3).s)"]) }
    return Q("The region between y = \(k + h) and y = \(k), from x = 0 to x = \(3 * h), is spun around the x-axis. Its volume is nπ. Find n.", ((k + h) * (k + h) - k * k) * 3 * h, "What does a slice look like: a disk, or a ring?", ["Ring area: π(\(k + h)² − \(k)²)", "Not π(\(k + h) − \(k))²", "n = \(((k + h) * (k + h) - k * k) * 3 * h)"]) }

private let t_i3_shell: ProblemTemplate = T("i3.shell", "Volumes", "Shells: circumference × height × thickness",
  "Unroll a thin cylinder and it's a flat sheet, 2πr wide. Shells win when spinning around the y-axis, because you never need to solve for x.") { g in
    let k = g.i(1, 6), h = g.i(1, 6), n = g.i(1, 3); let v = Rat(2 * k * ipow(h, n + 2), n + 2); guard v.n <= 2500 else { return nil }
    return Q("The region under y = \(co(k, pw("x", n))) from x = 0 to x = \(h) is spun around the y-axis. Its volume is nπ. Find n.", v, "What does a thin vertical strip sweep out when it goes around the y-axis?", ["2π∫₀^\(h) x·\(co(k, pw("x", n))) dx", "= 2π·\(k)·\(h)\(sup(n + 2))/\(n + 2)", "n = \(v.s)"]) }

private let t_i3_king: ProblemTemplate = T("i3.king", "Symmetry", "Flip the interval and add the two copies",
  "Replacing x by a + b − x doesn't change the integral. Adding the two versions here gives 1 at every point, so twice the integral is just the width.") { g in
    let a = g.i(0, 8), w = g.i(1, 20), s = 2 * a + w, k = g.i(1, 6)
    let (f, h) = g.pick([("√x", "√(\(s) − x)"), ("x³", "(\(s) − x)³"), ("ln(x + 1)", "ln(\(s + 1) − x)"), ("e^(√x)", "e^(√(\(s) − x))"), ("x⁷", "(\(s) − x)⁷")])
    return I("\(co(k, f))/(\(f) + \(h)) dx", "\(a)", "\(a + w)", Rat(k * w, 2), "What happens to the integrand if you replace x with \(s) − x?", ["Call it I. Swapping x → \(s) − x gives the partner fraction with the same value", "The two add to \(k), so 2I = \(k)·\(w)", "I = \(Rat(k * w, 2).s)"]) }

private let t_i3_inverse: ProblemTemplate = T("i3.inverse", "Symmetry", "A function and its inverse fill a rectangle",
  "Reflecting across y = x swaps f and f⁻¹. Together the areas make a big rectangle minus a small one, so you never have to find the inverse.") { g in
    let a = g.i(1, 6), b = g.i(0, 6), t = g.i(1, 4); let ft = a * t * t * t + b * t
    let whole = Rat(t * ft), under = polyInt([a, 0, b, 0], 0, t); let v = whole - under; guard b > 0 || a > 0 else { return nil }
    return Q("Let f(x) = \(poly([a, 0, b, 0])), which is increasing. Find ∫₀^\(ft) f⁻¹(y) dy.", v, "Finding f⁻¹ is awful. Can you see its area in the graph of f?", ["f(\(t)) = \(ft), so the rectangle is \(t)·\(ft) = \(t * ft)", "∫₀^\(t) f dx = \(under.s)", "\(t * ft) − \(under.s) = \(v.s)"]) }

private let t_i3_arclen: ProblemTemplate = T("i3.arclen", "Arc Length", "Add up tiny hypotenuses",
  "Each tiny step has length √(dx² + dy²) = √(1 + y′²) dx. That's the Pythagorean theorem, zoomed in.") { g in
    let a = g.i(1, 6), b = g.i(2, 9), k = g.i(1, 15); guard b > a else { return nil }
    let v = Rat(2 * k * (b * b * b - a * a * a), 3)
    let inside = k == 1 ? "x" : "x/\(k)"
    return Q("Find the length of the curve y = ⅔x√(\(inside)) from x = \(k * (a * a - 1)) to x = \(k * (b * b - 1)).", v, "What is 1 + (y′)² for this curve?", ["y′ = √(\(inside)), so √(1 + y′²) = √(1 + \(inside))", "Antiderivative: \(Rat(2 * k, 3).s)(1 + \(inside))^(3/2), from \(a)² to \(b)² inside", "\(Rat(2 * k, 3).s)(\(b * b * b) − \(a * a * a)) = \(v.s)"]) }

private let t_i3_improper: ProblemTemplate = T("i3.improper", "Improper Integrals", "An infinite region can have finite area",
  "If the tail shrinks faster than 1/x, the leftover area goes to zero. 1/x itself shrinks just too slowly.") { g in
    let n = g.i(2, 5), a = g.i(1, 5), k = g.i(1, 12); let v = Rat(k * (n - 1), (n - 1) * ipow(a, n - 1)); guard v.d <= 60 else { return nil }
    return I("\(k * (n - 1))/x\(sup(n)) dx", "\(a)", "∞", v, "Stop at some big number B first. What happens as B grows?", ["Antiderivative: −\(k)/x\(n == 2 ? "" : sup(n - 1))", "At ∞ it's 0", "\(k)/\(a)\(n == 2 ? "" : sup(n - 1)) = \(v.s)"]) }

private let t_i3_floor: ProblemTemplate = T("i3.floor", "Integral Properties", "Step functions are just rectangles",
  "⌊x⌋ is constant between whole numbers. No antiderivative needed: add the rectangles.") { g in
    let n = g.i(2, 9), c = g.i(1, 6), d = g.nz(9), k = g.i(1, 3); let v = c * k * n * (n * k - 1) / 2 + d * n; guard (c * n * (n * k - 1)) % 2 == 0 else { return nil }
    // ∫0^n (c⌊kx⌋ + d) dx = c * (1/k) * sum_{j<kn} j + dn
    let s = Rat(c * (n * k) * (n * k - 1), 2 * k) + Rat(d * n); _ = v
    return I("(\(co(c, "⌊\(co(k, "x"))⌋"))\(tail(d))) dx", "0", "\(n)", s, "Sketch it. How wide is each step, and how tall?", ["Steps of width \(Rat(1, k).s), heights 0, 1, …, \(n * k - 1)", "Sum of heights = \((n * k) * (n * k - 1) / 2)", "\(c)·\(Rat((n * k) * (n * k - 1) / 2, k).s) + (\(m(d)))·\(n) = \(s.s)"]) }

private let t_i3_sinsq: ProblemTemplate = T("i3.sinsq", "Trig Integration", "Swap a square for a double angle",
  "sin²x and cos²x average to exactly ½ because they add to 1 and are shifted copies of each other. Over full periods the wavy part cancels.") { g in
    let k = g.i(1, 20), n = g.i(1, 9), s = g.i(0, 1) == 0, p = g.i(1, 5)
    return Q("∫ from 0 to \(p == 1 ? "π" : "\(p)π") of \(co(2 * k, s ? "sin" : "cos"))²(\(co(n, "x"))) dx = cπ. Find c.", k * p, "What is the average height of sin² or cos² over whole periods?", ["\(s ? "sin" : "cos")²u = (1 \(s ? "−" : "+") cos 2u)/2", "The cos 2u part integrates to 0 over full periods", "\(2 * k)·½·\(p)π = \(k * p)π"]) }

private let t_i3_spot: ProblemTemplate = T("i3.spot", "Reasoning", "Check for trouble inside the interval",
  "The Fundamental Theorem needs a continuous function on the whole interval. If it blows up in the middle, plugging in endpoints gives nonsense.") { g in
    let a = g.i(1, 9), b = g.i(1, 9), k = g.i(1, 12), v = g.i(0, 1) == 0, p = v ? "²" : "⁴", w = g.i(0, 2)
    let up = "The function blows up at x = 0, inside the interval", lg = "The antiderivative should be a logarithm", sw = "The limits should have been swapped", ok = "Nothing. The answer is right"
    if w == 0 { return C("A student computes ∫ from −\(a) to \(b) of \(k)/x\(p) dx by plugging the endpoints into an antiderivative. What went wrong?", [up, lg, sw, ok], "Is \(k)/x\(p) ever negative? Where is it undefined?", ["The integrand is always positive, but this gives a negative number", "It's undefined at 0, between −\(a) and \(b)", "The integral actually diverges"]) }
    guard a < b else { return nil }
    if w == 1 { return C("A student computes ∫ from \(a) to \(b) of \(k)/x\(p) dx by plugging the endpoints into −\(k)/\(v ? "x" : "(3x³)"). What went wrong?", [ok, up, lg, sw], "Where is \(k)/x\(p) undefined? Is that between the limits?", ["The only trouble spot is 0, and it's outside \(a) to \(b)", "The derivative of −\(k)/\(v ? "x" : "(3x³)") is \(k)/x\(p)", "So plugging in is fine"]) }
    return C("A student computes ∫ from \(a) to \(b) of \(k)/x dx by raising the power by one and dividing by the new power. What went wrong?", [lg, up, sw, ok], "What is the new power? Can you divide by it?", ["1/x is x⁻¹, so the new power would be 0", "You can't divide by 0", "The antiderivative is \(co(k, "ln|x|"))"]) }

let integralsAdvanced: [ProblemTemplate] = [
    t_i3_usub, t_i3_rootsub, t_i3_trigsub, t_i3_disk, t_i3_shell, t_i3_king, t_i3_inverse, t_i3_arclen,
    t_i3_improper, t_i3_floor, t_i3_sinsq, t_i3_spot,
]
