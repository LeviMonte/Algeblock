//
//  Derivatives.swift — limits and rules through partials, gradients and optimization.
//

import Foundation

private let t_d1_power: ProblemTemplate = T("d1.power", "Power Rule", "Bring the power down, lower it by one",
  "Growing a cube's side a little adds three thin faces of area x². That's why the derivative of x³ is 3x².") { g in
    let n = g.i(2, 5), k = g.nz(9), x = g.nz(4); let v = k * n * ipow(x, n - 1); guard abs(v) <= 1500 else { return nil }
    return D(co(k, pw("x", n)), m(x), Rat(v), "How steep is this at x = \(m(x))? Uphill or downhill?", ["f′(x) = \(co(k * n, pw("x", n - 1)))", "f′(\(m(x))) = \(m(v))"]) }

private let t_d1_poly: ProblemTemplate = T("d1.poly", "Power Rule", "Constants vanish, everything else drops a power",
  "Sliding a graph up or down doesn't change its steepness. So the +c never matters.") { g in
    let cs = [g.nz(4), g.nz(7), g.nz(9), g.nz(20)], x = g.i(-4, 5); let v = polyVal(polyDeriv(cs), x)
    return D(poly(cs), m(x), Rat(v), "Which term doesn't affect the slope at all?", ["f′(x) = \(poly(polyDeriv(cs)))", "f′(\(m(x))) = \(m(v))"]) }

private let t_d1_recip: ProblemTemplate = T("d1.recip", "Power Rule", "The power rule works for negative powers too",
  "1/x = x⁻¹, so its derivative is −x⁻². The minus sign makes sense: 1/x is always falling.") { g in
    let n = g.i(1, 3), k = g.nz(24), x = g.nz(4); let v = Rat(-k * n, ipow(x, n + 1)); guard v.d <= 32 else { return nil }
    return D("\(m(k))/\(pw("x", n))", m(x), v, "Can you rewrite this without a fraction?", ["= \(m(k))x\(sup(-n)), so f′ = \(m(-k * n))/x\(sup(n + 1))", "At x = \(m(x)): \(v.s)"]) }

private let t_d1_root: ProblemTemplate = T("d1.root", "Power Rule", "√x grows more slowly the farther you go",
  "Its derivative 1/(2√x) shrinks as x grows. The graph never stops rising, but it keeps flattening.") { g in
    let k = g.nz(24), s = g.i(1, 12), c = g.i(0, 9); let v = Rat(k, 2 * s) + Rat(c)
    return D(terms([(k, "√x"), (c, "x")]), "\(s * s)", v, "What power is a square root?", ["f′(x) = \(m(k))/(2√x)\(tail(c))", "√\(s * s) = \(s)", "= \(v.s)"]) }

private let t_d1_tangent: ProblemTemplate = T("d1.tangent", "Tangent Lines", "Up close, a curve looks like its tangent line",
  "The tangent line shares the point and the slope, so it's the best straight-line guess for nearby values.") { g in
    let a = g.nz(4), b = g.nz(8), c = g.nz(12), x = g.nz(4); let s = 2 * a * x + b, y = polyVal([a, b, c], x)
    return Q("The tangent line to y = \(poly([a, b, c])) at x = \(m(x)) crosses the y-axis at (0, k). Find k.", y - s * x, "What two facts pin down a line?", ["Point: (\(m(x)), \(m(y))); slope: \(m(s))", "k = \(m(y)) − (\(m(s)))(\(m(x))) = \(m(y - s * x))"]) }

private let t_d1_flat: ProblemTemplate = T("d1.flat", "Optimization", "At the top of a hill the slope is zero",
  "Just before a peak you're climbing, just after you're falling. In between, the slope has to pass through zero.") { g in
    let a = g.i(1, 6), h = g.nz(9), k = g.i(-20, 40), up = g.i(0, 1) == 0; let s = up ? a : -a
    return Q("Find the \(up ? "minimum" : "maximum") value of f(x) = \(poly([s, -2 * s * h, s * h * h + k])).", k, "What is the slope at the \(up ? "lowest" : "highest") point?", ["f′(x) = \(poly([2 * s, -2 * s * h])) = 0 at x = \(m(h))", "f(\(m(h))) = \(m(k))"]) }

private let t_d1_limdef: ProblemTemplate = T("d1.limdef", "Limits", "A derivative is a limit of slopes",
  "[f(x + h) − f(x)]/h is the slope of a line through two points. As h shrinks to 0, the line becomes the tangent.") { g in
    let n = g.i(2, 4), a = g.nz(4), k = g.nz(6); let v = k * n * ipow(a, n - 1)
    return Q("Find the limit as h → 0 of [\(co(k, "(\(m(a)) + h)" + sup(n))) − (\(m(k * ipow(a, n))))]/h.", v, "This limit is secretly the derivative of something. Of what, and where?", ["It's f′(\(m(a))) for f(x) = \(co(k, pw("x", n)))", "f′(x) = \(co(k * n, pw("x", n - 1)))", "= \(m(v))"]) }

private let t_d1_lim0: ProblemTemplate = T("d1.lim0", "Limits", "0/0 means there's a hidden common factor",
  "Both top and bottom vanish at the same x, so both contain (x − a). Cancel it, and the hole fills in.") { g in
    let a = g.nz(9), b = g.nz(9), k = g.nz(6); guard a != b, b != -a else { return nil }
    return Q("Find the limit as x → \(m(a)) of (\(poly([k, -k * (a + b), k * a * b])))/(x\(tail(-a))).", k * (a - b), "Plug in \(m(a)) first. What does 0/0 tell you about the top?", ["Top = \(co(k, "(x\(tail(-a)))"))(x\(tail(-b)))", "Cancel: \(co(k, "(x\(tail(-b)))")) at x = \(m(a))", "= \(m(k * (a - b)))"]) }

private let t_d1_unknown: ProblemTemplate = T("d1.unknown", "Reasoning", "Slope information can pin down a missing number",
  "Each fact about f′ gives one equation. One unknown needs one fact.") { g in
    let a = g.nz(9), x = g.nz(6), b = g.nz(20); let s = 2 * a * x + b
    return Q("f(x) = ax² \(b > 0 ? "+" : "−") \(abs(b))x + 7, and the slope of f at x = \(m(x)) is \(m(s)). Find a.", a, "Write the slope at x = \(m(x)) in terms of a.", ["f′(x) = 2ax\(tail(b))", "\(m(2 * x))a\(tail(b)) = \(m(s))", "a = \(m(a))"]) }

let derivativesBasic: [ProblemTemplate] = [
    t_d1_power, t_d1_poly, t_d1_recip, t_d1_root, t_d1_tangent, t_d1_flat, t_d1_limdef, t_d1_lim0,
    t_d1_unknown,
]

private let t_d2_chain: ProblemTemplate = T("d2.chain", "Chain Rule", "Rates multiply through each layer",
  "If u changes 3 times as fast as x, and y changes 5 times as fast as u, then y changes 15 times as fast as x.") { g in
    let a = g.i(2, 6), b = g.nz(9), n = g.i(2, 4), x = g.i(-3, 3), k = g.i(1, 3); let u = a * x + b, v = k * n * a * ipow(u, n - 1); guard abs(v) <= 1500, v != 0 else { return nil }
    return D(co(k, "(\(poly([a, b])))" + sup(n)), m(x), Rat(v), "What's the outer function? What's inside it?", ["f′ = \(k * n)(\(poly([a, b])))\(n == 2 ? "" : sup(n - 1))·\(a)", "Inside at x = \(m(x)): \(m(u))", "= \(m(v))"]) }

private let t_d2_chainq: ProblemTemplate = T("d2.chainq", "Chain Rule", "Don't forget the inside's own derivative",
  "The inside isn't changing at rate 1. It changes at rate 2ax + b, and that factor has to show up.") { g in
    let a = g.nz(2), b = g.nz(5), c = g.nz(6), n = g.i(2, 3), x = g.nz(3); let u = polyVal([a, b, c], x), v = n * ipow(u, n - 1) * (2 * a * x + b); guard v != 0, abs(v) <= 1500 else { return nil }
    return D("(\(poly([a, b, c])))" + sup(n), m(x), Rat(v), "Peel it from the outside in. What do you differentiate first?", ["f′ = \(n)(\(poly([a, b, c])))\(n == 2 ? "" : sup(n - 1))·(\(poly([2 * a, b])))", "At x = \(m(x)): \(n)·(\(m(u)))\(n == 2 ? "" : sup(n - 1))·(\(m(2 * a * x + b)))", "= \(m(v))"]) }

private let t_d2_chainroot: ProblemTemplate = T("d2.chainroot", "Chain Rule", "The derivative of a root puts the root underneath",
  "√u has derivative 1/(2√u) times u′. When the root is large, the function is changing slowly.") { g in
    let (p, q, r) = g.pick([(3, 4, 5), (4, 3, 5), (5, 12, 13), (12, 5, 13), (8, 6, 10), (6, 8, 10), (8, 15, 17), (15, 8, 17), (7, 24, 25), (24, 7, 25)]), k = g.nz(30), s = g.i(0, 1) == 0; let v = Rat(k * q * (s ? 1 : -1), r); guard v.d <= 25 else { return nil }
    return D(co(k, "√(\(p * p) + x²)"), m(s ? q : -q), v, "What does the chain rule put on the bottom?", ["f′ = \(co(k, "x"))/√(\(p * p) + x²)", "√(\(p * p) + \(q * q)) = \(r)", "= \(v.s)"]) }

private let t_d2_product: ProblemTemplate = T("d2.product", "Product Rule", "Each factor takes a turn changing",
  "Think of a rectangle with sides u and v. Its area grows by a strip along each side: u′v + uv′.") { g in
    let a = g.nz(4), b = g.nz(6), c = g.nz(3), d = g.nz(4), e = g.nz(6), x = g.i(-3, 3); let u = a * x + b, v0 = c * x * x + d * x + e; let r = a * v0 + u * (2 * c * x + d)
    return D("(\(poly([a, b])))(\(poly([c, d, e])))", m(x), Rat(r), "At x = \(m(x)), what are the two factors and their slopes?", ["u = \(m(u)), u′ = \(m(a)); v = \(m(v0)), v′ = \(m(2 * c * x + d))", "u′v + uv′ = \(m(a * v0)) + (\(m(u * (2 * c * x + d))))", "= \(m(r))"]) }

private let t_d2_prodtable: ProblemTemplate = T("d2.prodtable", "Product Rule", "You need values and slopes, not formulas",
  "The rule uses only f, g, f′ and g′ at one point. The functions themselves can stay unknown.") { g in
    let f = g.nz(9), fp = g.nz(9), h = g.nz(9), hp = g.nz(9), x = g.i(1, 9)
    return Q("At x = \(x): f = \(m(f)), f′ = \(m(fp)), g = \(m(h)), g′ = \(m(hp)). Find the derivative of f(x)·g(x) at x = \(x).", fp * h + f * hp, "Why isn't it just f′·g′?", ["(fg)′ = f′g + fg′", "\(m(fp * h)) + (\(m(f * hp))) = \(m(fp * h + f * hp))"]) }

private let t_d2_quot: ProblemTemplate = T("d2.quot", "Quotient Rule", "Growing the bottom shrinks the fraction",
  "The minus sign is there because increasing the denominator pulls the quotient down. Dividing by g² rescales it.") { g in
    let a = g.nz(6), b = g.nz(9), c = g.nz(4), d = g.nz(9), x = g.i(-3, 3); let q = c * x + d; guard q != 0, a * d - b * c != 0 else { return nil }; let v = Rat(a * d - b * c, q * q); guard v.d <= 49 else { return nil }
    return D("(\(poly([a, b])))/(\(poly([c, d])))", m(x), v, "Which part makes the fraction grow, and which makes it shrink?", ["f′ = [\(m(a))(\(poly([c, d]))) − (\(m(c)))(\(poly([a, b])))]/(\(poly([c, d])))²", "Top = \(m(a * d - b * c)); bottom = \(q * q)", "= \(v.s)"]) }

private let t_d2_quottable: ProblemTemplate = T("d2.quottable", "Quotient Rule", "Low d-high minus high d-low, over low squared",
  "It's just the product rule applied to f·(1/g). The minus sign comes from differentiating 1/g.") { g in
    let f = g.nz(9), fp = g.nz(9), h = g.nz(6), hp = g.nz(9), x = g.i(1, 9); let v = Rat(fp * h - f * hp, h * h)
    return Q("At x = \(x): f = \(m(f)), f′ = \(m(fp)), g = \(m(h)), g′ = \(m(hp)). Find the derivative of f(x)/g(x) at x = \(x).", v, "Does increasing g raise or lower f/g?", ["(f/g)′ = (f′g − fg′)/g²", "(\(m(fp * h)) − (\(m(f * hp))))/\(h * h) = \(v.s)"]) }

private let t_d2_quadq: ProblemTemplate = T("d2.quadq", "Quotient Rule", "Simplify the top before plugging in",
  "The numerator often collapses. Simplifying first saves arithmetic and shows where the slope is zero.") { g in
    let k = g.i(1, 12), c = g.i(1, 9), x = g.i(-4, 4); let q = x * x + c, v = Rat(k * (c - x * x), q * q); guard v.d <= 50, v.n != 0 else { return nil }
    return D("\(co(k, "x"))/(x² + \(c))", m(x), v, "Is this rising or falling at x = \(m(x))?", ["f′ = [\(k)(x² + \(c)) − \(co(2 * k, "x²"))]/(x² + \(c))²", "= \(k)(\(c) − x²)/(x² + \(c))²", "= \(v.s)"]) }

private let t_d2_compose: ProblemTemplate = T("d2.compose", "Chain Rule", "Evaluate the outer slope at the inside's value",
  "f′ has to be read at g(x), not at x. The outer function only ever sees what g hands it.") { g in
    let x = g.i(1, 4), gx = g.i(5, 9), gp = g.nz(9), fx = g.nz(12), fg = g.nz(12); guard fx != fg else { return nil }
    return Q("g(\(x)) = \(gx), g′(\(x)) = \(m(gp)), f′(\(x)) = \(m(fx)), f′(\(gx)) = \(m(fg)). Find the derivative of f(g(x)) at x = \(x).", fg * gp, "One of these four numbers is a decoy. Which?", ["(f∘g)′(\(x)) = f′(g(\(x)))·g′(\(x)) = f′(\(gx))·g′(\(x))", "\(m(fg))·(\(m(gp))) = \(m(fg * gp))", "f′(\(x)) is never used."]) }

private let t_d2_motion: ProblemTemplate = T("d2.motion", "Applications", "Velocity is the slope of position",
  "The object turns around when velocity passes through zero, not when position does.") { g in
    let p = g.i(1, 6), q = g.i(2, 12), k = g.i(1, 4), c = g.i(0, 20); guard q > p, (p + q) % 2 == 0 || k % 2 == 0 else { return nil }
    let cs = [2 * k, -3 * k * (p + q), 6 * k * p * q, c]
    return Q("A particle's position is s(t) = \(poly(cs, "t")) meters. It reverses direction twice. At what time does it reverse for the second time?", q, "What is the velocity at the instant it turns around?", ["v = \(poly(polyDeriv(cs), "t")) = \(6 * k)(t − \(p))(t − \(q))", "v changes sign at t = \(p) and t = \(q)", "Second: t = \(q)"]) }

let derivativesIntermediate: [ProblemTemplate] = [
    t_d2_chain, t_d2_chainq, t_d2_chainroot, t_d2_product, t_d2_prodtable, t_d2_quot, t_d2_quottable,
    t_d2_quadq, t_d2_compose, t_d2_motion,
]

private let t_d3_trig: ProblemTemplate = T("d3.trig", "Trig Derivative", "Sine's slope is cosine",
  "On the unit circle, velocity is perpendicular to position. Turning by 90° turns sine into cosine and cosine into −sine.") { g in
    let a = g.nz(12), b = g.nz(12), n = g.i(1, 6), (p, s, c): (String, Int, Int) = g.pick([("0", 0, 1), ("π/2", 1, 0), ("π", 0, -1)])
    guard n == 1 || p == "0" else { return nil }; let v = a * n * c - b * n * s; guard v != 0 else { return nil }
    return D(terms([(a, "sin(\(co(n, "x")))"), (b, "cos(\(co(n, "x")))")]), p, Rat(v), "Which of the two terms has a slope at this point?", ["f′ = \(terms([(a * n, "cos(\(co(n, "x")))"), (-b * n, "sin(\(co(n, "x")))")]))", "At x = \(p): \(m(v))"]) }

private let t_d3_trigprod: ProblemTemplate = T("d3.trigprod", "Trig Derivative", "Product rule first, then look for zeros",
  "At special angles, sine or cosine is 0, so half the product rule disappears.") { g in
    let a = g.nz(9), b = g.nz(9), c = g.nz(9), s = g.i(0, 1) == 0; // (ax²+bx+c) sin x  at 0 → c ; cos at 0 → b
    return D("(\(poly([a, b, c])))\(s ? "sin" : "cos")(x)", "0", Rat(s ? c : b), "Which half of the product rule survives at x = 0?", ["f′ = (\(poly([2 * a, b])))\(s ? "sin" : "cos") x \(s ? "+" : "−") (\(poly([a, b, c])))\(s ? "cos" : "sin") x", "sin 0 = 0 and cos 0 = 1", "= \(m(s ? c : b))"]) }

private let t_d3_tan: ProblemTemplate = T("d3.tan", "Trig Derivative", "tan's slope is sec², never less than 1",
  "sec²x = 1 + tan²x. So tangent is always climbing, and fastest where it's already large.") { g in
    let k = g.nz(20), c = g.i(0, 12), (p, v): (String, Rat) = g.pick([("0", Rat(1)), ("π/4", Rat(2)), ("π/3", Rat(4)), ("π/6", Rat(4, 3)), ("−π/4", Rat(2))])
    let r = Rat(k) * v + Rat(c)
    return D(terms([(k, "tan(x)"), (c, "x")]), p, r, "What is 1 + tan² at this angle?", ["f′ = \(co(k, "sec²(x)"))\(tail(c))", "sec²(\(p)) = \(v.s)", "= \(r.s)"]) }

private let t_d3_second: ProblemTemplate = T("d3.second", "Second Derivative", "The second derivative is how the slope is changing",
  "Slope is velocity and slope-of-slope is acceleration. Its sign tells you which way the curve bends.") { g in
    let cs = [g.nz(3), g.nz(4), g.nz(6), g.nz(9), g.nz(9)], x = g.i(-3, 3); let d2 = polyDeriv(polyDeriv(cs)), v = polyVal(d2, x); guard v != 0 else { return nil }
    return D(poly(cs) + " — find f''", m(x), Rat(v), "Which terms are gone after two derivatives?", ["f′ = \(poly(polyDeriv(cs)))", "f″ = \(poly(d2))", "f″(\(m(x))) = \(m(v))"]) }

private let t_d3_inflect: ProblemTemplate = T("d3.inflect", "Second Derivative", "Inflection: where the bending switches",
  "f″ = 0 is only a candidate. The curve must actually change from cup to cap, so f″ has to change sign.") { g in
    let a = g.nz(4), x0 = g.nz(6), c = g.nz(20), d = g.nz(20)
    return Q("Find the x-coordinate of the inflection point of y = \(poly([a, -3 * a * x0, c, d])).", x0, "Where does the curve stop bending one way and start bending the other?", ["y″ = \(poly([6 * a, -6 * a * x0]))", "Zero, with a sign change, at x = \(m(x0))"]) }

private let t_d3_expd: ProblemTemplate = T("d3.expd", "Exponential Derivative", "eˣ is its own slope",
  "e^(kx) grows in proportion to its size, k times over. Any polynomial factor brings in the product rule.") { g in
    let a = g.nz(9), b = g.nz(9), c = g.nz(9), k = g.nz(6); let v = b + k * c; guard v != 0 else { return nil }
    return D("(\(poly([a, b, c])))e^(\(co(k, "x")))", "0", Rat(v), "What is e⁰?", ["f′ = [\(poly([2 * a, b])) + (\(m(k)))(\(poly([a, b, c])))]e^(\(co(k, "x")))", "At 0: \(m(b)) + (\(m(k)))(\(m(c)))", "= \(m(v))"]) }

private let t_d3_logd: ProblemTemplate = T("d3.logd", "Logarithmic Derivative", "(ln f)′ = f′/f is a relative rate",
  "It measures growth compared with current size. Logs turn products into sums, so messy products differentiate term by term.") { g in
    let a = g.i(1, 4), b = g.i(1, 6), n = g.i(1, 6), p = g.i(1, 6), x = g.i(1, 5); let v = Rat(n, x) + Rat(p * a, a * x + b); guard v.d <= 40 else { return nil }
    return D("ln(x\(n == 1 ? "" : sup(n))·(\(poly([a, b])))\(p == 1 ? "" : sup(p)))", "\(x)", v, "What do logs do to products and powers?", ["= \(co(n, "ln x")) + \(co(p, "ln(\(poly([a, b])))"))", "f′ = \(n)/x + \(p * a)/(\(poly([a, b])))", "= \(v.s)"]) }

private let t_d3_related: ProblemTemplate = T("d3.related", "Related Rates", "Differentiate the relationship, then plug in the moment",
  "The equation holds at every instant, so both sides change together. Substituting numbers too early freezes things that are moving.") { g in
    let (x, y, h) = g.pick([(3, 4, 5), (4, 3, 5), (6, 8, 10), (8, 6, 10), (5, 12, 13), (12, 5, 13), (8, 15, 17), (15, 8, 17), (9, 12, 15), (12, 9, 15), (7, 24, 25), (24, 7, 25)]), r = g.i(1, 24); let v = Rat(x * r, y); guard v.d <= 6 else { return nil }
    return Q("A \(h) m ladder leans on a wall. Its foot is dragged away from the wall at \(r) cm/s. How fast is the top sliding down when the foot is \(x) m from the wall, in cm/s?", v, "What equation is true the whole time?", ["x² + y² = \(h * h), so x·x′ + y·y′ = 0", "y = \(y) at that moment", "|y′| = \(x)·\(r)/\(y) = \(v.s) cm/s"]) }

private let t_d3_relcone: ProblemTemplate = T("d3.relcone", "Related Rates", "Use shape to get down to one variable",
  "Similar triangles tie radius to height, so the volume depends on height alone. Then one rate gives the other.") { g in
    let k = g.i(1, 4), h = g.i(1, 6), r = g.i(1, 4); let v = r * k * k * h * h; guard v <= 1500 else { return nil }
    return Q("Water fills a cone-shaped tank (point down) whose radius is always \(k == 1 ? "equal to" : "\(k) times") the water's height. The depth is rising at \(r) m/min when it's \(h) m deep. Water is entering at cπ m³/min. Find c.", v, "V depends on r and h. How can you remove r?", ["V = ⅓π(\(co(k, "h")))²h = \(k == 1 ? "" : "\(k * k)")πh³/3", "V′ = \(k == 1 ? "" : "\(k * k)")πh²·h′", "c = \(k * k)·\(h * h)·\(r) = \(v)"]) }

private let t_d3_optbox: ProblemTemplate = T("d3.optbox", "Optimization", "Turn the constraint into one variable first",
  "A fixed length of fence lets you write area in terms of one side. The best shape spends half the fence in each direction.") { g in
    let k = g.i(0, 3), x = g.i(1, 30), parts = k + 2; let L = 4 * x * parts
    let len = Rat(L, 4), wid = Rat(L, 2 * parts); let A = len * wid; guard A.d == 1, A.n <= 2500 else { return nil }
    let shape = ["a plain rectangular pen", "a rectangular pen split in two by a fence parallel to one side", "a rectangular pen split in three by two fences parallel to one side", "a rectangular pen split in four by three fences parallel to one side"][k]
    return Q("You have \(L) m of fence to build \(shape). What's the largest total area you can enclose, in m²?", A, "Sketch it. How many pieces of fence run each way?", ["2x + \(parts)y = \(L), area = xy", "Best split: half the fence each way, so 2x = \(parts)y = \(L / 2)", "x = \(len.s), y = \(wid.s), area = \(A.s)"]) }

private let t_d3_mvt: ProblemTemplate = T("d3.mvt", "Theorems", "Somewhere the instant rate equals the average rate",
  "If you average 60 mph, your speedometer must read exactly 60 at some moment. The Mean Value Theorem says that's true for any smooth function.") { g in
    let a = g.nz(6), b = g.nz(12), c = g.nz(12), p = g.i(-6, 5), q = g.i(-4, 9); guard q > p else { return nil }
    return Q("f(x) = \(poly([a, b, c])) on the interval [\(m(p)), \(m(q))]. The Mean Value Theorem promises a point c where f′(c) equals the average rate of change. Find c.", Rat(p + q, 2), "What is the slope from one end to the other?", ["Average slope = \(m(a * (p + q) + b))", "f′(c) = \(m(2 * a))c\(tail(b))", "c = \(Rat(p + q, 2).s), the midpoint, as with every parabola"]) }

private let t_d3_lhop: ProblemTemplate = T("d3.lhop", "Limits", "Near 0/0, compare how fast each side vanishes",
  "Both parts look like straight lines near the point, so their ratio is the ratio of slopes.") { g in
    let a = g.i(1, 12), b = g.i(1, 12), (f, F, s): (String, String, Rat) = g.pick([("sin(\(co(a, "x")))", "x", Rat(a)), ("e^(\(co(a, "x"))) − 1", "x", Rat(a)), ("ln(1 + \(co(a, "x")))", "x", Rat(a)), ("1 − cos(\(co(a, "x")))", "x²", Rat(a * a, 2)), ("tan(\(co(a, "x")))", "x", Rat(a)), ("√(1 + \(co(2 * a, "x"))) − 1", "x", Rat(a))])
    let v = s / Rat(b)
    return Q("Find the limit as x → 0 of (\(f))/(\(co(b, F))).", v, "How does the top behave for very small x?", ["Top ≈ \(s == Rat(1) ? "" : s.s)\(F) near 0", "Divide by \(co(b, F))", "= \(v.s)"]) }

let derivativesAdvanced: [ProblemTemplate] = [
    t_d3_trig, t_d3_trigprod, t_d3_tan, t_d3_second, t_d3_inflect, t_d3_expd, t_d3_logd, t_d3_related,
    t_d3_relcone, t_d3_optbox, t_d3_mvt, t_d3_lhop,
]

private let t_d4_implicit: ProblemTemplate = T("d4.implicit", "Implicit Differentiation", "Differentiate both sides; every y brings a y′",
  "y secretly depends on x, so the chain rule leaves dy/dx behind each time. Then solve for it like any unknown.") { g in
    let a = g.i(1, 4), b = g.nz(4), c = g.i(1, 4), x = g.nz(4), y = g.nz(4); let k = a * x * x + b * x * y + c * y * y, den = b * x + 2 * c * y; guard den != 0 else { return nil }
    let v = Rat(-(2 * a * x + b * y), den); guard v.n != 0, v.d <= 20 else { return nil }
    return D2("\(terms([(a, "x²"), (b, "xy"), (c, "y²")])) = \(m(k)). Find dy/dx at the point (\(m(x)), \(m(y))).", v, "Which terms will produce a dy/dx?", ["\(terms([(2 * a, "x"), (b, "y")])) + (\(terms([(b, "x"), (2 * c, "y")])))y′ = 0", "y′ = −(\(m(2 * a * x + b * y)))/(\(m(den)))", "= \(v.s)"]) }

private let t_d4_implcub: ProblemTemplate = T("d4.implcub", "Implicit Differentiation", "You can find the slope without solving for y",
  "The curve can loop and cross itself, and y may have no formula. The slope at a point still only needs the point.") { g in
    let k = g.nz(6), x = g.nz(3), y = g.nz(3), n = g.i(2, 3); let c = ipow(x, 3) + ipow(y, 3) + k * x * y, den = 3 * y * y + k * x; guard den != 0, n > 0 else { return nil }
    let v = Rat(-(3 * x * x + k * y), den); guard v.d <= 40 else { return nil }
    return D2("x³ + y³ \(k > 0 ? "+" : "−") \(co(abs(k), "xy")) = \(m(c)). Find dy/dx at (\(m(x)), \(m(y))).", v, "xy is a product. What does that do when you differentiate?", ["3x² + 3y²y′ + (\(m(k)))(y + xy′) = 0", "y′ = −(3x² + (\(m(k)))y)/(3y² + (\(m(k)))x)", "= \(v.s)"]) }

private let t_d4_invtrig: ProblemTemplate = T("d4.invtrig", "Inverse Trig", "Inverse trig functions have algebraic slopes",
  "Draw the triangle. For arctan u the legs are u and 1, and the slope is 1/(1 + u²). For arcsin u the hypotenuse is 1 and the other leg is √(1 − u²), so the slope is 1/√(1 − u²). Arccos is the same with a minus sign.") { g in
    let k = g.nz(20), a = g.i(1, 6), w = g.i(0, 1)
    if w == 0 { let p = g.i(-4, 4), v = Rat(k * a, 1 + a * a * p * p); guard v.d <= 50 else { return nil }
        return D(co(k, "arctan(\(co(a, "x")))"), m(p), v, "What triangle has tangent \(co(a, "x"))?", ["f′ = \(m(k * a))/(1 + \(co(a * a, "x²")))", "At x = \(m(p)): \(m(k * a))/\(1 + a * a * p * p)", "= \(v.s)"]) }
    let (s, c, h) = g.pick([(3, 4, 5), (4, 3, 5), (5, 12, 13), (12, 5, 13), (8, 15, 17), (7, 24, 25), (0, 1, 1)]); let arc = g.i(0, 1) == 0, v = Rat((arc ? 1 : -1) * k * h, c); guard v.d <= 24 else { return nil }
    return D(co(k, arc ? "arcsin(x)" : "arccos(x)"), Rat(s, h).s, v, "If sinθ = \(Rat(s, h).s), what is cosθ?", ["f′ = \(arc ? "" : "−")(\(m(k)))/√(1 − x²)", "√(1 − (\(Rat(s, h).s))²) = \(Rat(c, h).s)", "= \(v.s)"]) }

private let t_d4_invfn: ProblemTemplate = T("d4.invfn", "Inverse Functions", "Flip the graph, flip the slope",
  "Reflecting across y = x swaps rise and run. So the inverse's slope is 1 over the original slope, at the matching point.") { g in
    let a = g.i(1, 4), b = g.i(1, 9), c = g.nz(9), x = g.i(-3, 3); let y = a * x * x * x + b * x + c, s = 3 * a * x * x + b
    guard s <= 60 else { return nil }
    return Q("f(x) = \(poly([a, 0, b, c])) is always increasing. Let g be its inverse. Find g′(\(m(y))).", Rat(1, s), "Which x gives f(x) = \(m(y))?", ["f(\(m(x))) = \(m(y)), so g(\(m(y))) = \(m(x))", "f′(\(m(x))) = \(s)", "g′ = 1/\(s)"]) }

private let t_d4_ftc: ProblemTemplate = T("d4.ftc", "Fundamental Theorem", "The rate of an accumulating area is the height at the edge",
  "Move the edge by dx and you add a strip f(edge)·dx. If the edge moves at its own speed, multiply by that speed.") { g in
    let a = g.i(1, 4), n = g.i(1, 3), c = g.nz(9), k = g.i(2, 3), x = g.i(1, 2); let u = ipow(x, k), v = (a * ipow(u, n) + c) * k * ipow(x, k - 1); guard abs(v) <= 2000 else { return nil }
    return Q("F(x) = ∫ from \(g.i(0, 5)) to x\(sup(k)) of (\(terms([(a, pw("t", n)), (c, "")]))) dt. Find F′(\(x)).", v, "How fast is the upper limit itself moving?", ["F′(x) = f(x\(sup(k)))·\(k)\(pw("x", k - 1))", "f(\(u)) = \(m(a * ipow(u, n) + c))", "= \(m(v))"]) }

private let t_d4_ftc2: ProblemTemplate = T("d4.ftc2", "Fundamental Theorem", "Two moving edges: gain on one side, lose on the other",
  "The top edge adds area as it moves right and the bottom edge removes it. Each contributes height × its own speed.") { g in
    let a = g.i(1, 4), c = g.nz(9), p = g.i(2, 5), q = g.i(1, 4), x = g.i(1, 4); guard p > q else { return nil }
    func f(_ t: Int) -> Int { a * t * t + c }
    let v = f(p * x) * p - f(q * x) * q
    return Q("F(x) = ∫ from \(co(q, "x")) to \(co(p, "x")) of (\(terms([(a, "t²"), (c, "")]))) dt. Find F′(\(x)).", v, "Both limits move. What does each one do to the area?", ["F′ = \(p)·f(\(co(p, "x"))) − \(q)·f(\(co(q, "x")))", "f(\(p * x)) = \(m(f(p * x))), f(\(q * x)) = \(m(f(q * x)))", "= \(m(v))"]) }

private let t_d4_param: ProblemTemplate = T("d4.param", "Parametric Curves", "Slope is vertical speed over horizontal speed",
  "dy/dx = (dy/dt)/(dx/dt). Time cancels, and only the direction of motion is left.") { g in
    let a = g.i(1, 5), b = g.nz(6), c = g.i(1, 4), d = g.nz(9), t = g.nz(4); let xp = 2 * a * t + b, yp = 3 * c * t * t + d; guard xp != 0, yp != 0 else { return nil }; let v = Rat(yp, xp); guard v.d <= 20 else { return nil }
    return D2("A curve is traced by x = \(poly([a, b, 0], "t")), y = \(poly([c, 0, d, 0], "t")). Find dy/dx at t = \(m(t)).", v, "How fast is it moving up? How fast is it moving right?", ["dx/dt = \(m(xp)), dy/dt = \(m(yp))", "dy/dx = \(v.s)"]) }

private let t_d4_param2: ProblemTemplate = T("d4.param2", "Parametric Curves", "The second derivative needs dx/dt again",
  "d²y/dx² isn't y″/x″. Differentiate the slope with respect to t, then divide by dx/dt to convert to per-x.") { g in
    let a = g.i(1, 4), c = g.i(1, 6), t = g.nz(4)
    // x = a t², y = c t³ : dy/dx = 3c t/(2a); d2 = (3c/2a)/(2at) = 3c/(4a² t)
    let v = Rat(3 * c, 4 * a * a * t); guard v.d <= 48 else { return nil }
    return D2("A curve is traced by x = \(co(a, "t²")), y = \(co(c, "t³")). Find d²y/dx² at t = \(m(t)).", v, "You want how slope changes per unit of x, not per unit of t. How do you convert?", ["dy/dx = \(Rat(3 * c, 2 * a).s)t", "d/dt of that = \(Rat(3 * c, 2 * a).s); divide by dx/dt = \(co(2 * a, "t"))", "= \(v.s)"]) }

private let t_d4_partial: ProblemTemplate = T("d4.partial", "Partial Derivatives", "Freeze every variable but one",
  "∂f/∂x is the slope if you walk due east. y isn't changing, so treat it exactly like a number.") { g in
    let a = g.nz(4), b = g.nz(6), c = g.nz(6), x = g.nz(3), y = g.nz(3), w = g.i(0, 2)
    let f = terms([(a, "x²y"), (b, "xy³"), (c, "y")])
    switch w {
    case 0: return D2("f(x, y) = \(f). Find ∂f/∂x at (\(m(x)), \(m(y))).", Rat(2 * a * x * y + b * y * y * y), "What does y count as here?", ["f_x = \(terms([(2 * a, "xy"), (b, "y³")]))", "= \(m(2 * a * x * y + b * y * y * y))"])
    case 1: return D2("f(x, y) = \(f). Find ∂f/∂y at (\(m(x)), \(m(y))).", Rat(a * x * x + 3 * b * x * y * y + c), "What does x count as here?", ["f_y = \(terms([(a, "x²"), (3 * b, "xy²"), (c, "")]))", "= \(m(a * x * x + 3 * b * x * y * y + c))"])
    default: return D2("f(x, y) = \(f). Find the mixed partial ∂²f/∂x∂y at (\(m(x)), \(m(y))).", Rat(2 * a * x + 3 * b * y * y), "Does the order of the two derivatives matter?", ["f_xy = \(terms([(2 * a, "x"), (3 * b, "y²")]))", "= \(m(2 * a * x + 3 * b * y * y))"]) } }

private let t_d4_direct: ProblemTemplate = T("d4.direct", "Gradient", "Slope in a direction is the gradient's shadow on it",
  "∇f·u uses a UNIT vector. Forgetting to divide by the length makes a longer arrow look like a steeper hill.") { g in
    let a = g.nz(4), b = g.nz(4), c = g.nz(4), x = g.nz(3), y = g.nz(3), (p, q, h) = g.pick([(3, 4, 5), (4, -3, 5), (-3, 4, 5), (5, 12, 13), (6, 8, 10), (-8, 6, 10), (1, 0, 1), (0, -2, 2)])
    let fx = 2 * a * x + b * y, fy = b * x + 2 * c * y; let v = Rat(fx * p + fy * q, h); guard v.d <= 13 else { return nil }
    return D2("f(x, y) = \(terms([(a, "x²"), (b, "xy"), (c, "y²")])). How fast does f change at (\(m(x)), \(m(y))) as you move in the direction of ⟨\(m(p)), \(m(q))⟩?", v, "How long is that direction vector? Does it matter?", ["∇f = ⟨\(m(fx)), \(m(fy))⟩", "Unit vector: ⟨\(m(p)), \(m(q))⟩/\(h)", "= (\(m(fx * p + fy * q)))/\(h) = \(v.s)"]) }

private let t_d4_steep: ProblemTemplate = T("d4.steep", "Gradient", "The steepest slope is the gradient's length",
  "∇f·u is largest when u lines up with ∇f. Then the dot product is just |∇f|.") { g in
    let (p, q, h) = g.pick([(3, 4, 5), (4, 3, 5), (5, 12, 13), (12, 5, 13), (8, 15, 17), (6, 8, 10), (8, 6, 10), (7, 24, 25), (9, 12, 15), (20, 21, 29)]), s1 = g.pick([1, -1]), s2 = g.pick([1, -1]), x = g.nz(3), y = g.nz(3), a = g.nz(4), b = g.nz(4)
    let c = s1 * p - 2 * a * x, d = s2 * q - 2 * b * y
    return D2("The temperature is T(x, y) = \(terms([(a, "x²"), (b, "y²"), (c, "x"), (d, "y")])). At (\(m(x)), \(m(y))), what is the greatest rate of increase in any direction?", Rat(h), "Which direction is steepest, and how steep is it?", ["∇T = ⟨\(m(s1 * p)), \(m(s2 * q))⟩", "|∇T| = √(\(p * p) + \(q * q)) = \(h)"]) }

private let t_d4_chainmv: ProblemTemplate = T("d4.chainmv", "Partial Derivatives", "Add one chain-rule path for each route",
  "Changing t moves x and y, and each of those moves z. The total change is the sum along both routes.") { g in
    let fx = g.nz(9), fy = g.nz(9), xp = g.nz(9), yp = g.nz(9), x = g.nz(5), y = g.nz(5), t = g.i(0, 6)
    return D2("z = f(x, y). At t = \(t), (x, y) = (\(m(x)), \(m(y))), dx/dt = \(m(xp)) and dy/dt = \(m(yp)). At that point f_x = \(m(fx)) and f_y = \(m(fy)). Find dz/dt.", Rat(fx * xp + fy * yp), "How many ways can a change in t reach z?", ["dz/dt = f_x·x′ + f_y·y′", "\(m(fx * xp)) + (\(m(fy * yp)))", "= \(m(fx * xp + fy * yp))"]) }

private let t_d4_lagrange: ProblemTemplate = T("d4.lagrange", "Lagrange Multipliers", "At the best point, the level curve just touches the constraint",
  "If the curves crossed, you could slide along the constraint and do better. Touching means their gradients are parallel.") { g in
    let (p, q, h) = g.pick([(3, 4, 5), (5, 12, 13), (8, 15, 17), (7, 24, 25), (6, 8, 10), (20, 21, 29), (9, 40, 41), (4, 3, 5), (12, 5, 13), (15, 8, 17)]), r = g.i(1, 20), w = g.i(0, 1)
    if w == 0 { return D2("Find the maximum of f(x, y) = \(p)x + \(q)y on the circle x² + y² = \(r * r).", Rat(h * r), "At the best point, how does ∇f line up with the circle?", ["⟨\(p), \(q)⟩ = λ⟨2x, 2y⟩: (x, y) points along ⟨\(p), \(q)⟩", "Max = \(r)·√(\(p * p) + \(q * q))", "= \(h * r)"]) }
    let a = g.i(1, 6), b = g.i(1, 6), k = g.i(1, 12); let S = 2 * a * b * k; let v = a * b * k * k
    return D2("Maximize xy when \(co(a, "x")) + \(co(b, "y")) = \(S), with x and y positive. What is the maximum value of xy?", Rat(v), "What does ∇(xy) = λ∇(constraint) say about \(co(a, "x")) and \(co(b, "y"))?", ["y = λ\(a), x = λ\(b) → \(co(a, "x")) = \(co(b, "y"))", "Each is \(S / 2): x = \(b * k), y = \(a * k)", "xy = \(v)"]) }

private let t_d4_saddle: ProblemTemplate = T("d4.saddle", "Partial Derivatives", "Use D = f_xx·f_yy − f_xy² to classify",
  "D > 0 means the surface bends the same way in every direction. D < 0 means up one way and down another: a saddle.") { g in
    // Pick the kind first and keep drawing until it fits, so each comes up a third
    // of the time and guessing "saddle" isn't a strategy.
    let want = g.i(0, 2), p = g.i(-3, 3), q = g.i(-3, 3); var a = 0, b = 0, c = 0, D0 = 0
    repeat { a = g.nz(5); b = g.nz(9); c = g.nz(5); D0 = 4 * a * c - b * b } while D0 == 0 || (D0 < 0 ? 0 : a > 0 ? 1 : 2) != want
    let all = ["Saddle point", "Local minimum", "Local maximum"], r = all[want]
    let f = terms([(a, "x²"), (b, "xy"), (c, "y²"), (-(2 * a * p + b * q), "x"), (-(b * p + 2 * c * q), "y")])
    return C("f(x, y) = \(f) has a critical point at (\(m(p)), \(m(q))). What kind is it?", [r] + all.filter { $0 != r } + ["Not a critical point"], "If you only checked along the x and y directions, what could you miss?", ["f_xx = \(m(2 * a)), f_yy = \(m(2 * c)), f_xy = \(m(b))", "D = \(m(4 * a * c)) − \(b * b) = \(m(D0))", r]) }

private let t_d4_taylor: ProblemTemplate = T("d4.taylor", "Taylor Series", "The coefficient of xⁿ hides the nth derivative",
  "The series is built so its nth derivative at 0 matches f's. So f⁽ⁿ⁾(0) = n!·(coefficient), with no differentiating needed.") { g in
    let n = g.i(2, 6), k = g.nz(3), c = g.i(1, 6), w = g.i(0, 2)
    switch w {
    case 0: let p = g.i(1, 2), v = Rat(fact(n) * c * ipow(k, n - p), fact(n - p)); guard abs(v.n) <= 2500 else { return nil }
        return D2("f(x) = \(co(c, pw("x", p)))e^(\(co(k, "x"))). Find the \(ord(n)) derivative of f at x = 0.", v, "Do you need to differentiate \(n) times? What series do you already know?", ["e^(\(co(k, "x"))) has coefficient (\(m(k)))\(sup(n - p))/\(n - p)! on x\(sup(n - p))", "So xⁿ (n = \(n)) has coefficient \(c)·(\(m(k)))\(sup(n - p))/\(fact(n - p))", "× \(n)! = \(v.s)"])
    case 1: let v = Rat(c * fact(n) * ipow(k, n)); guard abs(v.n) <= 2500 else { return nil }
        return D2("f(x) = \(c)/(1 − \(k > 0 ? "" : "(")\(co(k, "x"))\(k > 0 ? "" : ")")). Find the \(ord(n)) derivative of f at x = 0.", v, "Which famous series is 1/(1 − u)?", ["1/(1 − u) = 1 + u + u² + …, with u = \(co(k, "x"))", "Coefficient of x\(sup(n)): \(c)·(\(m(k)))\(sup(n))", "× \(n)! = \(v.s)"])
    default: let q = n / 2 + 1, sgn = q % 2 == 0 ? 1 : -1, N = 2 * q; let v = Rat(c * sgn * fact(N), fact(q)); guard abs(v.n) <= 2500 else { return nil }
        return D2("f(x) = \(co(c, "e^(−x²)")) . Find the \(ord(N)) derivative of f at x = 0.", v, "Substitute into the series for eᵘ. Which term has x\(sup(N))?", ["e^(−x²) = ∑(−1)ᵏx²ᵏ/k!", "x\(sup(N)) coefficient: \(m(c * sgn))/\(fact(q))", "× \(N)! = \(v.s)"]) } }

let derivativesExpert: [ProblemTemplate] = [
    t_d4_implicit, t_d4_implcub, t_d4_invtrig, t_d4_invfn, t_d4_ftc, t_d4_ftc2, t_d4_param, t_d4_param2,
    t_d4_partial, t_d4_direct, t_d4_steep, t_d4_chainmv, t_d4_lagrange, t_d4_saddle, t_d4_taylor,
]

private func ord(_ n: Int) -> String { ["0th", "1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th"][n] }
/// Derivative-subject problem that states its own question.
private func D2(_ t: String, _ a: Rat, _ nudge: String, _ steps: [String]) -> Draft? { Q(t, a, nudge, steps) }
