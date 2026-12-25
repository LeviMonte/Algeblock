//
//  SATMath.swift — aimed at the 800: real SAT question styles, then the harder-than-SAT versions.
//

import Foundation

private let t_s1_pct: ProblemTemplate = T("s1.pct", "Percent", "A percent is a fraction of something. Ask: of what?",
  "20% off then 20% more doesn't get you back, because the second 20% is of a smaller number.") { g in
    let p = 5 * g.i(1, 18), n = 20 * g.i(1, 40); return Q("\(p)% of a number is \(p * n / 100 * 1). What is the number?", n, "Is the unknown the part or the whole?", ["\(p)/100 · n = \(p * n / 100)", "n = \(n)"]).flatMap { (p * n) % 100 == 0 ? $0 : nil } }

private let t_s1_pctchg: ProblemTemplate = T("s1.pctchg", "Percent", "Percent changes multiply; they don't add",
  "Up 10% means ×1.1. Down 10% means ×0.9. Together that's ×0.99, a small loss, not zero.") { g in
    let a = 10 * g.i(1, 9), b = 10 * g.i(1, 9), n = 100 * g.i(1, 20), up = g.i(0, 1) == 0; let v = n / 100 * (up ? 100 + a : 100 - a) * (100 - b) / 100; guard n / 100 * (up ? 100 + a : 100 - a) * (100 - b) % 100 == 0 else { return nil }
    return Q("A $\(n) item's price goes \(up ? "up" : "down") \(a)%, and then the new price goes down \(b)%. What is the final price in dollars?", v, "The second percent is taken of which number?", ["After first: $\(n / 100 * (up ? 100 + a : 100 - a))", "Then × \(Rat(100 - b, 100).s)", "$\(v)"]) }

private let t_s1_pctof: ProblemTemplate = T("s1.pctof", "Percent", "Percent change is always compared with the start",
  "Going from 40 to 50 is +25%, but from 50 to 40 is −20%. Same gap, different base.") { g in
    let o = 5 * g.i(1, 40), p = 5 * g.nz(18); guard o * p % 100 == 0, p != 0 else { return nil }; let n = o + o * p / 100
    return Q("A club went from \(o) members to \(n). What was the percent change? (Use a negative number for a decrease.)", p, "Compared with which number, the old one or the new one?", ["Change: \(m(n - o))", "\(m(n - o))/\(o) = \(m(p))%"]) }

private let t_s1_mean: ProblemTemplate = T("s1.mean", "Statistics", "An average hides a total",
  "Mean × count = sum. Convert to totals, do the arithmetic there, then convert back.") { g in
    let n = g.i(3, 12), a = g.i(40, 95), b = g.i(40, 98); let x = b * (n + 1) - a * n; guard x > 0, x <= 200, a != b else { return nil }
    return Q("The average of \(n) scores is \(a). What must the next score be to make the average of all \(n + 1) equal \(b)?", x, "What do the first \(n) scores add up to?", ["Total so far: \(n * a)", "Total needed: \((n + 1) * b)", "Next: \(x)"]) }

private let t_s1_meanrem: ProblemTemplate = T("s1.meanrem", "Statistics", "Adding or removing shifts the total",
  "Work with sums. The missing value is just the difference between two totals.") { g in
    let n = g.i(4, 12), a = g.i(10, 90), b = g.i(10, 90); let x = a * n - b * (n - 1); guard x > 0, a != b else { return nil }
    return Q("\(n) numbers have a mean of \(a). When one number is removed, the mean of the rest is \(b). Which number was removed?", x, "What are the two totals?", ["\(n)·\(a) = \(n * a)", "\(n - 1)·\(b) = \((n - 1) * b)", "Removed: \(x)"]) }

private let t_s1_median: ProblemTemplate = T("s1.median", "Statistics", "The median only cares about the middle",
  "Making the biggest number enormous changes the mean but not the median. That's why incomes are reported as medians.") { g in
    let v = g.shuffled([g.i(1, 30), g.i(1, 30), g.i(1, 30), g.i(31, 60), g.i(31, 60)]); let s = v.sorted(), k = g.i(10, 300)
    guard Set(v).count == 5 else { return nil }
    return Q("The data set is \(v.map(String.init).joined(separator: ", ")). If the largest value is increased by \(k), what is the new median?", s[2], "Which position in the sorted list is the median?", ["Sorted: \(s.map(String.init).joined(separator: ", "))", "Raising the top value doesn't move the middle", "Median = \(s[2])"]) }

private let t_s1_area: ProblemTemplate = T("s1.area", "Geometry", "Scale lengths by k and areas by k²",
  "Area is length × length, and each one gets the factor. Volume gets it three times.") { g in
    let a = g.i(2, 40), k = g.i(2, 6), w = g.i(0, 1); let v = w == 0 ? a * k * k : a * k * k * k; guard v <= 2500 else { return nil }
    return Q("A \(w == 0 ? "triangle has area \(a) cm²" : "box has volume \(a) cm³"). Every side is made \(k) times as long. What is the new \(w == 0 ? "area in cm²" : "volume in cm³")?", v, "How many separate lengths get multiplied together?", ["Factor: \(k)\(sup(w == 0 ? 2 : 3)) = \(w == 0 ? k * k : k * k * k)", "\(v)"]) }

private let t_s1_pyth: ProblemTemplate = T("s1.pyth", "Geometry", "Right triangle: squares on the legs fill the square on the hypotenuse",
  "a² + b² = c² works for right triangles only. Knowing a few whole-number triples saves time.") { g in
    let (p, q, h) = g.pick([(3, 4, 5), (5, 12, 13), (8, 15, 17), (7, 24, 25), (20, 21, 29), (9, 40, 41)]), k = g.i(1, 12), w = g.i(0, 2)
    switch w {
    case 0: return Q("A right triangle has legs \(p * k) and \(q * k). Find its perimeter.", (p + q + h) * k, "What's missing before you can add?", ["Hypotenuse: \(h * k)", "\(p * k) + \(q * k) + \(h * k) = \((p + q + h) * k)"])
    case 1: return Q("A right triangle has hypotenuse \(h * k) and one leg \(p * k). Find its area.", Rat(p * q * k * k, 2), "Which side do you still need?", ["Other leg: \(q * k)", "½·\(p * k)·\(q * k) = \(Rat(p * q * k * k, 2).s)"])
    default: return Q("A rectangle has a diagonal of \(h * k) and a width of \(p * k). Find its perimeter.", 2 * (p + q) * k, "What shape does the diagonal cut the rectangle into?", ["Length: \(q * k)", "2(\(p * k) + \(q * k)) = \(2 * (p + q) * k)"]) } }

private let t_s1_angles: ProblemTemplate = T("s1.angles", "Geometry", "Angles in an n-gon: cut it into triangles",
  "From one corner you can draw n − 2 triangles, and each has 180°.") { g in
    let n = g.i(5, 12), d = g.i(90, 170), w = g.i(0, 1)
    if w == 0 { let x = (n - 2) * 180 - (n - 1) * d; guard x > 0, x < 360 else { return nil }; return Q("A polygon has \(n) sides. All of its angles are \(d)° except one. Find that angle, in degrees.", x, "How many triangles does a \(n)-sided shape split into?", ["Total: \(n - 2)·180 = \((n - 2) * 180)°", "Minus \(n - 1)·\(d) = \((n - 1) * d)", "\(x)°"]) }
    let a = g.i(20, 80), b = g.i(20, 90); return Q("In a triangle, one angle is \(a)° and the outside (exterior) angle at another corner is \(a + b)°. Find the third interior angle, in degrees.", b, "How is an exterior angle related to the two angles across from it?", ["Exterior = sum of the two far interior angles", "\(a + b) − \(a) = \(b)°"]) }

private let t_s1_ratio: ProblemTemplate = T("s1.ratio", "Ratios", "Find the size of one part",
  "A ratio 3 : 5 means 3 equal shares and 5 of the same shares. Once you know one share, everything follows.") { g in
    let a = g.i(1, 9), b = g.i(1, 9), k = g.i(2, 40), diff = g.i(0, 1) == 1; guard a != b, Rat(a, b).n == a else { return nil }
    return Q("The ratio of cats to dogs is \(a) : \(b). There are \(diff ? "\(abs(a - b) * k) more \(a > b ? "cats than dogs" : "dogs than cats")" : "\((a + b) * k) animals in total"). How many dogs are there?", b * k, "How many shares does the number you're given stand for?", ["\(diff ? abs(a - b) : a + b) share\(diff && abs(a - b) == 1 ? "" : "s") = \((diff ? abs(a - b) : a + b) * k)", "One share = \(k)", "Dogs: \(b)·\(k) = \(b * k)"]) }

let satBasic: [ProblemTemplate] = [
    t_s1_pct, t_s1_pctchg, t_s1_pctof, t_s1_mean, t_s1_meanrem, t_s1_median, t_s1_area, t_s1_pyth,
    t_s1_angles, t_s1_ratio,
]

private let t_s2_slope: ProblemTemplate = T("s2.slope", "Slope", "Slope is change in y for each step in x",
  "It's the same between any two points on a line. That's what makes it a line.") { g in
    let x1 = g.nz(9), y1 = g.nz(9), p = g.nz(6), q = g.i(1, 6), k = g.i(1, 5), x3 = g.nz(15); let s = Rat(p, q); let v = Rat(y1) + s * Rat(x3 - x1); guard v.d == 1, x3 != x1, x3 != x1 + q * k else { return nil }
    return Q("A line passes through (\(m(x1)), \(m(y1))) and (\(m(x1 + q * k)), \(m(y1 + p * k))). It also passes through (\(m(x3)), y). Find y.", v, "How much does y change for each step of 1 in x?", ["Slope = \(s.s)", "y = \(m(y1)) + (\(s.s))(\(m(x3 - x1)))", "= \(v.s)"]) }

private let t_s2_perp: ProblemTemplate = T("s2.perp", "Slope", "Perpendicular slopes multiply to −1",
  "Rotating by 90° swaps rise and run and flips one sign. That's exactly a negative reciprocal.") { g in
    let a = g.nz(9), b = g.nz(9), c = g.nz(20), v = Rat(b, a)
    return Q("What is the slope of a line perpendicular to \(terms([(a, "x"), (b, "y")])) = \(m(c))?", v, "What's the slope of the given line, once you solve for y?", ["y = \(Rat(-a, b).s)x + …", "Perpendicular: flip and change the sign", "= \(v.s)"]) }

private let t_s2_par: ProblemTemplate = T("s2.par", "Slope", "Parallel lines have the same slope",
  "If one were even slightly steeper, the gap between them would keep closing until they crossed.") { g in
    let a = g.nz(9), b = g.nz(9), c = g.nz(20), px = g.nz(6), k = g.i(1, 5), v = Rat(-a, b), dy = Rat(-a * k * 1, b); guard dy.d == 1 else { return nil }
    if g.i(0, 1) == 0 { return Q("What is the slope of a line parallel to \(terms([(a, "x"), (b, "y")])) = \(m(c))?", v, "What's the slope of the given line, once you solve for y?", ["y = \(v.s)x + …", "Parallel: same slope", "= \(v.s)"]) }
    let py = g.i(-9, 9)
    return Q("A line parallel to \(terms([(a, "x"), (b, "y")])) = \(m(c)) goes through (\(m(px)), \(m(py))) and (\(m(px + k)), q). Find q.", py + dy.n, "How steep does this line have to be?", ["Slope: \(v.s)", "x goes up by \(k), so y changes by \(dy.s)", "q = \(m(py + dy.n))"]) }

private let t_s2_interp: ProblemTemplate = T("s2.interp", "Slope", "In a model, slope is a rate and the intercept is a start",
  "Read units: dollars per mile × miles + dollars. The number attached to the variable is always the ‘per’ number.") { g in
    let f = g.i(2, 60), r = g.i(2, 15), n1 = g.i(2, 20), n2 = g.i(3, 40), n3 = g.i(5, 90); guard n1 < n2, n3 != n1, n3 != n2 else { return nil }
    let (t, u) = g.pick([("A gym charges a joining fee plus a fixed monthly price", "months"), ("A taxi charges a base fare plus a fixed price per mile", "miles"), ("A printer charges a setup fee plus a fixed price per poster", "posters")])
    return Q("\(t). The total is $\(f + r * n1) for \(n1) \(u) and $\(f + r * n2) for \(n2) \(u). What is the total for \(n3) \(u), in dollars?", f + r * n3, "What did the extra \(n2 - n1) \(u) cost?", ["Rate: \(r * (n2 - n1))/\(n2 - n1) = $\(r) each", "Fee: \(f + r * n1) − \(r * n1) = $\(f)", "$\(f) + \(r)·\(n3) = $\(f + r * n3)"]) }

private let t_s2_func: ProblemTemplate = T("s2.func", "Function", "f(something) means: put that something everywhere x was",
  "The parentheses don't mean multiply. f is a machine, and whatever goes in replaces every x.") { g in
    let a = g.nz(4), b = g.nz(9), c = g.nz(12), k = g.nz(6), h = g.nz(4), w = g.i(0, 1); let f = [a, b, c]
    if w == 0 { let v = polyVal(f, k) - polyVal(f, h); guard k != h else { return nil }; return Q("f(x) = \(poly(f)). Find f(\(m(k))) − f(\(m(h))).", v, "Which part cancels in the subtraction?", ["f(\(m(k))) = \(m(polyVal(f, k))), f(\(m(h))) = \(m(polyVal(f, h)))", "= \(m(v))"]) }
    let p = g.nz(4), q = g.nz(6); let inner = p * h + q; return Q("f(x) = \(poly(f)) and g(x) = \(poly([p, q])). Find f(g(\(m(h)))).", polyVal(f, inner), "Which function acts first?", ["g(\(m(h))) = \(m(inner))", "f(\(m(inner))) = \(m(polyVal(f, inner)))"]) }

private let t_s2_shift: ProblemTemplate = T("s2.shift", "Function", "Changes inside the parentheses move the graph sideways, and backward",
  "f(x − 3) reaches each value 3 later, so the graph moves right. Outside changes move it up or down, as expected.") { g in
    let px = g.nz(9), py = g.nz(9), h = g.nz(6), k = g.nz(9), s = g.i(1, 4), ax = g.i(0, 1) == 0
    return Q("The point (\(m(px)), \(m(py))) is on y = f(x). It moves to a new point on y = \(s == 1 ? "" : "\(s)")f(x\(tail(-h)))\(tail(k)). What is the new point's \(ax ? "x" : "y")-coordinate?", ax ? px + h : s * py + k, "What input makes the inside equal \(m(px))?", ["x\(tail(-h)) = \(m(px)) → x = \(m(px + h))", "y = \(s)·(\(m(py)))\(tail(k)) = \(m(s * py + k))"]) }

private let t_s2_vertex: ProblemTemplate = T("s2.vertex", "Function", "The vertex is halfway between equal heights",
  "A parabola is symmetric. If two points have the same height, the axis runs exactly between them.") { g in
    let p = g.i(-12, 11), q = g.i(-11, 14), y = g.nz(20), r = g.nz(20); guard q > p, r != p, r != q else { return nil }
    return Q("A parabola passes through (\(m(p)), \(m(y))) and (\(m(q)), \(m(y))), and it crosses the x-axis at x = \(m(r)). Where is its other x-intercept?", Rat(p + q - r), "What line is the parabola symmetric about?", ["Axis: x = \(Rat(p + q, 2).s)", "Mirror \(m(r)) across it: \(m(p + q)) − (\(m(r)))", "= \(m(p + q - r))"]).flatMap { p + q - r != r ? $0 : nil } }

private let t_s2_prob: ProblemTemplate = T("s2.prob", "Probability", "Conditional probability: shrink the group first",
  "‘Given that’ throws away everyone who doesn't fit. The denominator is the remaining group, not the total.") { g in
    let a = g.i(2, 40), b = g.i(2, 40), c = g.i(2, 40), d = g.i(2, 40), w = g.i(0, 1); let v = w == 0 ? Rat(a, a + b) : Rat(a, a + c); guard v.d <= 30 else { return nil }
    return Q("At a school, \(a) juniors take physics and \(b) juniors don't; \(c) seniors take physics and \(d) seniors don't. One student is chosen at random from \(w == 0 ? "the juniors" : "those who take physics"). What is the probability the student \(w == 0 ? "takes physics" : "is a junior")?", v, "Who's in the group you're choosing from?", ["Group: \(w == 0 ? "\(a) + \(b) = \(a + b) juniors" : "\(a) + \(c) = \(a + c) physics students")", "\(a)/\(w == 0 ? a + b : a + c) = \(v.s)"]) }

private let t_s2_circle: ProblemTemplate = T("s2.circle", "Geometry", "An arc is the same fraction of the circle as its angle",
  "90° is a quarter of the angle, a quarter of the circumference and a quarter of the area. One fraction covers all three.") { g in
    let (deg, f) = g.pick([(30, 12), (45, 8), (60, 6), (90, 4), (120, 3), (72, 5), (40, 9), (36, 10)]), r = g.i(1, 40), w = g.i(0, 1); let v = w == 0 ? Rat(2 * r, f) : Rat(r * r, f); guard v.d <= 6 else { return nil }
    return Q("A circle has radius \(r). A central angle of \(deg)° cuts off \(w == 0 ? "an arc of length" : "a sector of area") cπ. Find c.", v, "What fraction of the whole circle is \(deg)°?", ["\(deg)/360 = 1/\(f)", w == 0 ? "Circumference 2π·\(r) → \(2 * r)/\(f)" : "Area π·\(r)² → \(r * r)/\(f)", "c = \(v.s)"]) }

private let t_s2_units: ProblemTemplate = T("s2.units", "Ratios", "Multiply by fractions equal to 1",
  "60 min/1 hr equals 1, so multiplying by it changes the units and not the amount. Line up units so they cancel.") { g in
    let v = 18 * g.i(1, 20), t = g.i(1, 12); return Q("A drone flies at \(v) km/h. How many meters does it travel in \(t) seconds?", v * 1000 * t / 3600, "How many meters per second is that?", ["\(v) km/h = \(v * 1000)/3600 = \(v * 5 / 18) m/s", "× \(t) s = \(v * 5 / 18 * t) m"]) }

let satIntermediate: [ProblemTemplate] = [
    t_s2_slope, t_s2_perp, t_s2_par, t_s2_interp, t_s2_func, t_s2_shift, t_s2_vertex, t_s2_prob, t_s2_circle,
    t_s2_units,
]

private let t_s3_expo: ProblemTemplate = T("s3.expo", "Exponents", "Same base: add exponents. Power of a power: multiply them.",
  "xᵃ means a copies of x. Multiplying joins the piles and repeating makes copies of a pile.") { g in
    let a = g.i(2, 9), b = g.i(2, 9), c = g.i(2, 6), d = g.i(1, 20), neg = g.i(0, 1) == 1; let v = (a + (neg ? -b : b)) * c - d; guard v != 0 else { return nil }
    return Q("If (x\(sup(a))·x\(sup(neg ? -b : b)))\(sup(c)) / x\(d == 1 ? "" : sup(d)) = xⁿ for all x > 0, what is n?", v, "How many copies of x are inside the parentheses?", ["Inside: x\(sup(a + (neg ? -b : b)))", "To the \(c): exponent \(m((a + (neg ? -b : b)) * c))", "Minus \(d): \(m(v))"]) }

private let t_s3_fracexp: ProblemTemplate = T("s3.fracexp", "Exponents", "The bottom of the exponent is a root, the top is a power",
  "x^(1/3) is the number whose cube is x. Taking the root first keeps the numbers small.") { g in
    let r = g.i(2, 6), q = g.i(2, 4), p = g.i(1, 4), neg = g.i(0, 1) == 1; guard ipow(r, q) <= 1296, Rat(p, q).d == q, ipow(r, p) <= (neg ? 60 : 1300) else { return nil }; let k = g.i(1, 9)
    let v = neg ? Rat(k, ipow(r, p)) : Rat(k * ipow(r, p)); return Q("Evaluate \(k == 1 ? "" : "\(k)·")\(ipow(r, q))^(\(neg ? "−" : "")\(p)/\(q)).", v, "Would you rather take the root first or the power first?", ["\(ipow(r, q)) = \(r)\(sup(q)), so its root is \(r)", "\(r)\(sup(p)) = \(ipow(r, p))\(neg ? "; negative means reciprocal" : "")", "= \(v.s)"]) }

private let t_s3_expgiven: ProblemTemplate = T("s3.expgiven", "Exponents", "Use the power you're given as a building block",
  "If 2ˣ = 5, then 8ˣ = (2ˣ)³ = 125. You never need x itself.") { g in
    let b = g.pick([2, 3, 5]), v0 = g.i(2, 9), k = g.i(2, 3), c = g.i(1, 2); let v = Rat(ipow(v0, k) * ipow(b, c)); guard v.n <= 2500 else { return nil }; let sub = g.i(0, 1) == 1; let vv = sub ? Rat(ipow(v0, k), ipow(b, c)) : v; guard vv.d <= 30 else { return nil }
    return Q("If \(b)ˣ = \(v0), what is \(b)^(\(k)x \(sub ? "−" : "+") \(c))?", vv, "Can you write this using \(b)ˣ as one piece?", ["\(b)^(\(k)x) = (\(b)ˣ)\(sup(k)) = \(ipow(v0, k))", "\(sub ? "Divide" : "Multiply") by \(b)\(c == 1 ? "" : sup(c))", "= \(vv.s)"]) }

private let t_s3_growth: ProblemTemplate = T("s3.growth", "Exponents", "The base is what one step multiplies by",
  "In a·bᵗ, b = 1.05 means +5% per step. Rewriting the exponent just changes how long a step is.") { g in
    let s = g.i(1, 30), k = g.i(2, 4), p = g.i(2, 12), n = g.i(1, 4); let v = s * ipow(k, n); guard v <= 2500 else { return nil }
    return Q("The function P(t) = \(s)·\(k)^(t/\(p)) models a population after t days. What is P(\(p * n))?", v, "How many days does one factor of \(k) take?", ["t/\(p) = \(n)", "\(s)·\(k)\(sup(n)) = \(v)"]) }

private let t_s3_quadline: ProblemTemplate = T("s3.quadline", "Quadratics", "A line touches a parabola when their equation has one solution",
  "Set them equal. Two solutions mean it cuts through, none means it misses, and exactly one means it's tangent.") { g in
    let h = g.nz(9), s = g.nz(9), b = 2 * h + s, c = g.nz(20); // x² + b x + c = s x + k ; disc 0: k = c − h²
    return Q("The line y = \(co(s, "x")) + k touches the parabola y = \(poly([1, b, c])) at exactly one point. Find k.", c - h * h, "How many solutions should the combined equation have?", ["\(poly([1, 2 * h, 0])) + (\(m(c)) − k) = 0", "One solution: \(4 * h * h) = 4(\(m(c)) − k)", "k = \(m(c - h * h))"]) }

private let t_s3_equiv: ProblemTemplate = T("s3.equiv", "Quadratics", "Two equal polynomials have equal coefficients",
  "If they match for every x, each power must match separately. One identity gives several equations.") { g in
    let a = g.nz(6), b = g.nz(9), c = g.nz(6), d = g.nz(9), w = g.i(0, 1); let mid = a * d + b * c; guard a * c != 0, mid != 0 else { return nil }
    return Q("(\(poly([a, b])))(\(poly([c, d]))) = px² + qx + r for all x. What is \(w == 0 ? "q" : "p + q + r")?", w == 0 ? mid : (a + b) * (c + d), w == 0 ? "Which products give a plain x?" : "What value of x turns px² + qx + r into p + q + r?", w == 0 ? ["x-terms: \(m(a * d))x and \(m(b * c))x", "q = \(m(mid))"] : ["Plug in x = 1", "(\(m(a + b)))(\(m(c + d))) = \(m((a + b) * (c + d)))"]) }

private let t_s3_trig: ProblemTemplate = T("s3.trig", "Trigonometry", "sin of an angle is cos of its complement",
  "The two acute angles of a right triangle share the same sides. What's opposite one is adjacent to the other.") { g in
    let a = g.i(1, 6), b = g.nz(20), c = g.i(1, 6), x = g.i(3, 14), d = 90 - a * x - b - c * x
    return Q("sin(\(poly([a, b]))°) = cos(\(poly([c, d]))°), and both angles are acute. Find x.", x, "When does the sine of one angle equal the cosine of another?", ["The angles add to 90", "\(a + c)x\(tail(b + d)) = 90", "x = \(x)"]).flatMap { let p = a * x + b, q = c * x + d; return p > 0 && p < 90 && q > 0 && q < 90 ? $0 : nil } }

private let t_s3_simtri: ProblemTemplate = T("s3.simtri", "Geometry", "Similar triangles: one scale factor runs everything",
  "Equal angles force equal shape. Every length shares the same factor, and areas get its square.") { g in
    let a = g.i(1, 9), b = g.i(1, 9), s = g.i(2, 12); let v = Rat(s * a, b); guard v.d <= 2, a != b, Rat(a, b).n == a else { return nil }; let area = g.i(1, 20) * b * b
    let w = g.i(0, 1); if w == 0 { return Q("In triangle ABC, a line parallel to BC cuts AB at D and AC at E. AD = \(b * 2), DB = \(a * 2) and AE = \(s). Find EC.", v, "How are the small and large triangles related?", ["Parallel → similar, so AD/DB = AE/EC", "EC = \(s)·\(a)/\(b) = \(v.s)"]) }
    guard area * a * a / (b * b) <= 2500 else { return nil }; return Q("Two similar triangles have matching sides in the ratio \(b) : \(a). The first has area \(area). Find the area of the second.", area / (b * b) * a * a, "Does area grow by the same factor as length?", ["Area factor = (\(a)/\(b))²", "\(area)·\(a * a)/\(b * b) = \(area / (b * b) * a * a)"]) }

private let t_s3_wavg: ProblemTemplate = T("s3.wavg", "Statistics", "A combined average leans toward the bigger group",
  "Averaging two averages is only right when the groups are the same size. Otherwise weight by how many are in each.") { g in
    let n1 = g.i(5, 40), n2 = g.i(5, 40), a = g.i(50, 99), b = g.i(50, 99); let v = Rat(n1 * a + n2 * b, n1 + n2); guard v.d == 1, a != b, n1 != n2 else { return nil }
    return Q("One class of \(n1) students averages \(a) on a test. Another class of \(n2) averages \(b). What is the average of all the students together?", v, "Will it be closer to \(a) or to \(b)?", ["Total points: \(n1 * a) + \(n2 * b) = \(n1 * a + n2 * b)", "÷ \(n1 + n2) students = \(v.s)"]) }

private let t_s3_sddesign: ProblemTemplate = T("s3.sddesign", "Statistics", "Shifting data doesn't change spread; scaling does",
  "Standard deviation measures distance from the mean. Adding the same amount to everyone moves the mean along with the data.") { g in
    let sd = g.i(2, 20), a = g.nz(20), k = g.i(2, 6), mn = g.i(20, 80), w = g.i(0, 1)
    return Q("A data set has mean \(mn) and standard deviation \(sd). Every value is multiplied by \(k), and then \(abs(a)) is \(a > 0 ? "added" : "subtracted"). What is the new \(w == 0 ? "standard deviation" : "mean")?", w == 0 ? k * sd : k * mn + a, w == 0 ? "Which of the two changes affects how spread out the values are?" : "Which of the two changes affects the mean?", w == 0 ? ["Adding or subtracting doesn't change spread", "\(k)·\(sd) = \(k * sd)"] : ["\(k)·\(mn)\(tail(a)) = \(m(k * mn + a))"]) }

let satAdvanced: [ProblemTemplate] = [
    t_s3_expo, t_s3_fracexp, t_s3_expgiven, t_s3_growth, t_s3_quadline, t_s3_equiv, t_s3_trig, t_s3_simtri,
    t_s3_wavg, t_s3_sddesign,
]

private let t_s4_param: ProblemTemplate = T("s4.param", "Systems", "Infinitely many solutions means it's the same line twice",
  "Every coefficient, including the constant, must scale by the same factor. If only the left side matches, there are no solutions.") { g in
    let a = g.nz(9), b = g.nz(9), c = g.nz(12), t = g.nz(6), w = g.i(0, 1); guard t != 1 else { return nil }
    return Q("The system \(terms([(a, "x"), (b, "y")])) = \(m(c)), px + qy = \(m(c * t)) has infinitely many solutions. Find \(w == 0 ? "p + q" : "pq").", w == 0 ? t * (a + b) : t * t * a * b, "What must be true about the two equations?", ["Factor: \(m(c * t))/(\(m(c))) = \(m(t))", "p = \(m(a * t)), q = \(m(b * t))", "= \(m(w == 0 ? t * (a + b) : t * t * a * b))"]) }

let t_s4_sumsol: ProblemTemplate = T("s4.sumsol", "Quadratics", "The coefficients already know the sum and product",
  "a(x − r)(x − s) multiplies out to ax² − a(r + s)x + ars. So the sum is −b/a and the product is c/a, even when the solutions themselves are ugly.") { g in
    let a = g.i(2, 9), b = g.nz(30), c = -g.i(1, 30), w = g.i(0, 1); let v = w == 0 ? Rat(-b, a) : Rat(c, a)
    return Q("What is the \(w == 0 ? "sum" : "product") of the solutions of \(poly([a, b, c])) = 0?", v, "Do you need the solutions themselves?", ["\(w == 0 ? "Sum = −b/a" : "Product = c/a")", "= \(v.s)"]) }

private let t_s4_circeq: ProblemTemplate = T("s4.circeq", "Geometry", "A tangent meets the radius at a right angle",
  "The radius to the touching point is the shortest path from center to line. The shortest path is always perpendicular.") { g in
    let (p, q, h) = g.pick([(3, 4, 5), (4, 3, 5), (5, 12, 13), (12, 5, 13), (8, 15, 17), (15, 8, 17), (7, 24, 25), (6, 8, 10)]), a = g.nz(9), b = g.nz(9), w = g.i(0, 1), k = g.i(1, 4)
    if w == 0 { return Q("A circle is centered at (\(m(a)), \(m(b))) and passes through (\(m(a + p)), \(m(b + q))). Find the slope of the tangent line at that point.", Rat(-p, q), "What angle does the tangent make with the radius?", ["Radius slope: \(Rat(q, p).s)", "Tangent: negative reciprocal", "= \(Rat(-p, q).s)"]) }
    return Q("From a point \(h * k) units from a circle's center, a tangent segment of length \(q * k) is drawn. The circle's area is cπ. Find c.", p * p * k * k, "Draw the radius to the touching point. What triangle do you have?", ["r² = \(h * k)² − \(q * k)²", "c = r² = \(p * p * k * k)"]) }

private let t_s4_nonlinsys: ProblemTemplate = T("s4.nonlinsys", "Systems", "Substitute, then ask about the combined equation",
  "Where a line meets a parabola, both formulas give the same y. That single equation holds both x-values.") { g in
    let p = g.nz(9), q = g.nz(9), s = g.nz(6), c = g.nz(12), w = g.i(0, 1); guard p != q else { return nil }
    let P = [1, s - p - q, p * q + c]
    return Q("The graphs of y = \(poly(P)) and y = \(poly([s, c])) meet at two points. What is the \(w == 0 ? "sum of the y-coordinates" : "product of the x-coordinates") of those points?", w == 0 ? s * (p + q) + 2 * c : p * q, "What single equation do both x-values satisfy?", ["\(poly([1, -(p + q), p * q])) = 0: x = \(m(p)), \(m(q))", w == 0 ? "y-values: \(m(s * p + c)) and \(m(s * q + c))" : "Product: constant term", "= \(m(w == 0 ? s * (p + q) + 2 * c : p * q))"]) }

private let t_s4_absfn: ProblemTemplate = T("s4.absfn", "Function", "f(x) = 0 has as many answers as the graph has crossings",
  "|x − h| = d has two solutions, one or none depending on whether d is positive, zero or negative. Picture the V.") { g in
    let a = g.i(1, 6), h = g.nz(12), k = g.i(1, 12); let area = a * k * k; guard area <= 2500 else { return nil }
    return Q("The graph of y = \(a * k) − \(a == 1 ? "" : "\(a)")|x\(tail(-h))| and the x-axis enclose a triangle. Find its area.", area, "Where does the V cross the x-axis? How high is its tip?", ["Tip height \(a * k) at x = \(m(h))", "Crosses at \(m(h - k)) and \(m(h + k)): base \(2 * k)", "½·\(2 * k)·\(a * k) = \(area)"]) }

private let t_s4_compose: ProblemTemplate = T("s4.compose", "Function", "Work backward through a composition",
  "To solve f(g(x)) = c, first ask what f needs as input, then ask which x makes g give that.") { g in
    let a = g.nz(6), b = g.nz(12), c = g.nz(6), d = g.nz(12), x = g.nz(9)
    return Q("f(x) = \(poly([a, b])) and f(g(x)) = \(poly([a * c, a * d + b])). Find g(\(m(x))).", c * x + d, "f does two things to its input. Can you undo them?", ["\(m(a))·g(x)\(tail(b)) = \(poly([a * c, a * d + b]))", "g(x) = \(poly([c, d]))", "g(\(m(x))) = \(m(c * x + d))"]) }

private let t_s4_pctmix: ProblemTemplate = T("s4.pctmix", "Percent", "Track the pure stuff, not the liquid",
  "Adding water changes the total but not the amount of salt. Write one equation for the thing that's conserved.") { g in
    let a = 5 * g.i(1, 8), b = 5 * g.i(9, 18), n = g.i(1, 60), t = 5 * g.i(2, 17); guard a < t, t < b else { return nil }; let v = Rat(n * (t - a), b - t); guard v.d == 1 else { return nil }
    return Q("How many liters of \(b)% acid must be added to \(n) L of \(a)% acid to make a \(t)% solution?", v, "How much pure acid is in each part?", ["\(a)·\(n) + \(b)x = \(t)(\(n) + x)", "\(b - t)x = \(n * (t - a))", "x = \(v.s) L"]) }

private let t_s4_pctrev: ProblemTemplate = T("s4.pctrev", "Percent", "To undo a percent, divide by its multiplier",
  "After a 20% cut you have 80%. Adding 20% of the smaller number doesn't bring it back. You need +25%.") { g in
    let (cut, back) = g.pick([(20, Rat(25)), (50, Rat(100)), (10, Rat(100, 9)), (60, Rat(150)), (75, Rat(300)), (80, Rat(400)), (25, Rat(100, 3)), (90, Rat(900)), (40, Rat(200, 3)), (30, Rat(300, 7)), (70, Rat(700, 3))]), n = 10 * g.i(1, 90)
    return Q("A $\(n) stock falls \(cut)%. By what percent must it then rise to get back to $\(n)?", back, "Percent of what number, this time?", ["It's now \(100 - cut)% of the original", "Needs ×100/\(100 - cut)", "+\(back.s)%"]) }

let t_s4_volume: ProblemTemplate = T("s4.volume", "Geometry", "Scale each dimension, then multiply the factors",
  "Volumes are products, so track how each dimension's factor enters. Radius enters twice in a cylinder.") { g in
    let r = g.i(2, 6), h = g.i(2, 6), v0 = g.i(1, 60), up = g.i(0, 1) == 0, cone = g.i(0, 1) == 0; let v = up ? Rat(v0 * r * r * h) : Rat(v0 * r * r, h); guard v.d <= 6, v.n <= 2500 else { return nil }
    return Q("A \(cone ? "cone" : "cylinder") has volume \(v0). Its radius is multiplied by \(r) and its height is \(up ? "multiplied" : "divided") by \(h). Find the new volume.", v, "How many times does the radius appear in the volume formula?", ["Radius: ×\(r * r)", "Height: \(up ? "×" : "÷")\(h)", "= \(v.s)"]) }

private let t_s4_radian: ProblemTemplate = T("s4.radian", "Trigonometry", "Special angles come from two triangles",
  "Half a square and half an equilateral triangle give every exact value. The quadrant gives the sign.") { g in
    let (f, a, v): (String, String, Rat) = g.pick([("sin", "7π/6", Rat(-1, 2)), ("cos", "2π/3", Rat(-1, 2)), ("tan", "3π/4", Rat(-1)), ("sin", "5π/6", Rat(1, 2)), ("cos", "5π/3", Rat(1, 2)), ("tan", "5π/4", Rat(1)), ("cos", "4π/3", Rat(-1, 2)), ("sin", "11π/6", Rat(-1, 2)), ("sin", "3π/2", Rat(-1)), ("cos", "π", Rat(-1))]), k = g.nz(40), c = g.nz(30); let r = Rat(2 * k) * v + Rat(c)
    return Q("Find the exact value of \(m(2 * k))·\(f)(\(a))\(tail(c)).", r, "Which quadrant is \(a) in? What's the reference angle?", ["\(f)(\(a)) = \(v.s)", "\(m(2 * k))·(\(v.s))\(tail(c)) = \(r.s)"]) }

private let t_s4_inscribed: ProblemTemplate = T("s4.inscribed", "Geometry", "An inscribed angle is half the arc it sees",
  "Moving the corner around the circle doesn't change the angle, as long as it sees the same arc. A semicircle always gives 90°.") { g in
    let a = g.i(20, 85), b = g.i(10, 80), w = g.i(0, 1); guard a + b < 170, a + b != 90 else { return nil }
    if w == 0 { return Q("Points A, B and C lie on a circle with center O. Angle BAC is \(a)° and angle ABC is \(b)°. Find the central angle AOB in degrees (the one that sees the arc not containing C).", 2 * (180 - a - b) > 180 ? 360 - 2 * (180 - a - b) : 2 * (180 - a - b), "Which inscribed angle sees the same arc as angle AOB?", ["Angle ACB = 180 − \(a) − \(b) = \(180 - a - b)°", "Arc AB (not containing C) = 2·\(180 - a - b)° = \(2 * (180 - a - b))°"]).flatMap { 180 - a - b < 90 ? $0 : nil } }
    return Q("ABCD is inscribed in a circle. Angle A is \(a)° and angle B is \(a + b)°. Find angle C in degrees.", 180 - a, "What do opposite corners add up to?", ["Opposite angles of a cyclic quadrilateral sum to 180°", "C = 180 − \(a) = \(180 - a)°", "Angle B is extra information."]) }

let t_s4_expmodel: ProblemTemplate = T("s4.expmodel", "Exponents", "Rewrite the exponent to change the time unit",
  "Doubling every 3 hours and ×16 every 12 hours are the same growth. Only the step length differs.") { g in
    let k = g.i(2, 5), p = g.i(1, 12), n = g.i(2, 4); guard ipow(k, n) <= 700 else { return nil }; let s = g.i(1, 90)
    return Q("A culture starting at \(s) cells multiplies by \(k) every \(p) hour\(p == 1 ? "" : "s"). By what factor does it multiply every \(p * n) hours?", ipow(k, n), "How many \(p)-hour steps fit in \(p * n) hours?", ["\(n) steps, each ×\(k)", "\(k)\(sup(n)) = \(ipow(k, n))", "The starting number doesn't matter."]) }

private let t_s4_sample: ProblemTemplate = T("s4.sample", "Statistics", "Random choosing lets you generalize; random assigning lets you say ‘caused’",
  "They solve different problems. A random sample represents a population. Random groups rule out hidden differences.") { g in
    let n = 10 * g.i(5, 500), (t, r, a, b, c): (String, String, String, String, String) = g.pick([
        ("\(n) people chosen at random from a city were surveyed. Those who sleep more reported better grades. What can we conclude?", "Sleep and grades are linked in this city, but the cause is unknown", "Sleeping more causes better grades in this city", "Nothing, because a survey isn't an experiment", "Sleep and grades are linked everywhere"),
        ("\(n) volunteers were split at random into two groups, and the group given a new app scored higher. What can we conclude?", "The app caused higher scores among people like these volunteers", "The app would raise scores for everyone", "Nothing, because they were volunteers", "Higher scorers chose the app")])
    return C(t, [r, a, b, c], "Was anything chosen at random? Was anything assigned at random?", ["Random sample → generalize to that population", "Random assignment → cause and effect", r]) }

private let t_s4_margin: ProblemTemplate = T("s4.margin", "Statistics", "A margin of error is a range, not a mistake",
  "A random sample lands near the truth, not on it. The margin says how far off it could reasonably be, in either direction.") { g in
    let p = g.i(30, 70), e = g.i(2, 6), N = 100 * g.i(20, 900), n = 100 * g.i(4, 20), hi = g.i(0, 1) == 0
    let v = Rat(N * (hi ? p + e : p - e), 100)
    return Q("In a random poll of \(n) voters, \(p)% support a plan, with a margin of error of \(e) percentage points. The town has \(N) voters. What's the \(hi ? "largest" : "smallest") number of voters in the town who could plausibly support it?", v,
             "What range of percentages does the poll leave open?", ["Between \(p - e)% and \(p + e)%", "\(hi ? p + e : p - e)% of \(N) = \(v.s)"]) }

let satExpert: [ProblemTemplate] = [
    t_s4_param, t_s4_circeq, t_s4_nonlinsys, t_s4_absfn, t_s4_compose, t_s4_pctmix,
    t_s4_pctrev, t_s4_radian, t_s4_inscribed, t_s4_sample, t_s4_margin,
]
