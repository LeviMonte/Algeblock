//
//  PhysicsExpert.swift — AP Physics C: Mechanics and E&M. g = 10 m/s² throughout.
//

import Foundation

private let shapes: [(String, Rat)] = [("solid sphere", Rat(2, 5)), ("solid disk", Rat(1, 2)),
                                       ("hollow spherical shell", Rat(2, 3)), ("thin hoop", Rat(1))]


private let t_p4_roll: ProblemTemplate = T("p4.roll", "Rotational Dynamics", "Energy splits between moving and spinning",
  "Rolling without slipping ties ω to v, so spin energy is always the fraction β = I/(mr²) of ½mv². Mass and radius cancel; only the shape matters.") { g in
    let (n, b) = g.pick(shapes), v = g.i(2, 40)
    let h = (Rat(1) + b) * Rat(v * v, 20)
    return Q("A \(n) (I = \(b == Rat(1) ? "" : b.s + " ")mr²) starts from rest and rolls without slipping down a ramp. At the bottom its center moves at \(v) m/s. How high did it start, in meters? (g = 10)", h,
             "Where does the starting mgh end up? Name every kind of kinetic energy it has at the bottom.",
             ["mgh = ½mv² + ½Iω², with ω = v/r", "½Iω² = \(b.s) · ½mv²", "h = (1 + \(b.s)) · v²/(2g) = \((Rat(1) + b).s) · \(v * v)/20 = \(h.s) m"]) }

private let t_p4_rollslick: ProblemTemplate = T("p4.rollslick", "Rotational Dynamics", "No friction means no torque, so the spin can't change",
  "On the frictionless side nothing can exert a torque about the center, so the spin energy is stranded. Only translational energy converts back to height.") { g in
    let (n, b) = g.pick(shapes), h = g.i(2, 160)
    let r = Rat(h) / (Rat(1) + b)
    return Q("A \(n) (I = \(b == Rat(1) ? "" : b.s + " ")mr²) is released from rest at height \(h) m on a rough hill and rolls without slipping to the bottom. It then goes up a second hill that is perfectly frictionless. What maximum height does it reach, in meters?", r,
             "On the frictionless hill, what happens to its spin?",
             ["Bottom: mg(\(h)) = ½mv²(1 + \(b.s))", "Going up without friction, ω stays constant, so only ½mv² becomes height", "h₂ = \(h)/(1 + \(b.s)) = \(r.s) m"]) }

private let t_p4_atwood: ProblemTemplate = T("p4.atwood", "Rotational Dynamics", "A massive pulley needs a net torque, so the tensions differ",
  "If both tensions were equal the pulley couldn't angularly accelerate. The pulley behaves like extra inertia I/R² that never contributes weight.") { g in
    let a = g.i(2, 20), b = g.i(1, 19), M = 2 * g.i(1, 12)
    guard a > b else { return nil }
    let r = Rat((a - b) * 10, a + b + M / 2)
    guard r.d <= 9 else { return nil }
    return Q("Masses of \(a) kg and \(b) kg hang on either side of a solid disk pulley of mass \(M) kg (I = ½MR²). The string doesn't slip. Find the acceleration of the masses in m/s². (g = 10)", r,
             "Is the tension the same on both sides? What would the pulley do if it were?",
             ["Net driving force: (\(a) − \(b))(10) = \((a - b) * 10) N", "Inertia: \(a) + \(b) + I/R² = \(a + b) + \(M / 2) = \(a + b + M / 2) kg", "a = \((a - b) * 10)/\(a + b + M / 2) = \(r.s) m/s²"]) }

private let t_p4_spool: ProblemTemplate = T("p4.spool", "Rotational Dynamics", "Unwinding is falling with extra rotational inertia",
  "The string's tension supplies the torque and also holds the object back. Eliminating it leaves a = g/(1 + β): shape alone decides.") { g in
    let (n, b) = g.pick(Array(shapes.dropFirst(0))), mk = g.i(1, 60)
    let t = Rat(mk * 10) * b / (Rat(1) + b)
    return Q("A string is wrapped around a \(n) of mass \(mk) kg (I = \(b == Rat(1) ? "" : b.s + " ")mr²). The free end is tied to the ceiling and the object is released, unwinding as it falls. Find the tension in the string in newtons. (g = 10)", t,
             "Write one equation for the fall and one for the spin. What links a and α?",
             ["mg − T = ma and Tr = Iα with a = αr, so T = \(b.s)·ma", "a = g/(1 + \(b.s)) = \((Rat(10) / (Rat(1) + b)).s) m/s²", "T = \(b.s) · \(mk) · a = \(t.s) N"]) }

private let t_p4_rodstick: ProblemTemplate = T("p4.rodstick", "Rotational Dynamics", "Angular momentum about the pivot survives the collision",
  "The pivot pushes on the rod during impact, so linear momentum isn't conserved. That force acts at the pivot, though, so it exerts no torque about it.") { g in
    let mk = g.i(1, 6), M = 3 * g.i(1, 6), L = g.i(1, 4), v = g.i(2, 30)
    let w = Rat(3 * mk * v, L * (3 * mk + M))
    guard w.d <= 9 else { return nil }
    return Q("A rod of mass \(M) kg and length \(L) m hangs from a frictionless pivot at its top end (I = ⅓ML²). A \(mk) kg ball of clay moving horizontally at \(v) m/s hits the bottom end and sticks. Find the angular speed just after impact, in rad/s.", w,
             "The pivot exerts a force during the hit. What quantity does that force NOT change?",
             ["Before: L = mvL = \(mk)·\(v)·\(L) = \(mk * v * L)", "After: I = mL² + ⅓ML² = \(mk * L * L) + \((Rat(M * L * L, 3)).s) = \((Rat(mk * L * L) + Rat(M * L * L, 3)).s)", "ω = \(mk * v * L)/\((Rat(mk * L * L) + Rat(M * L * L, 3)).s) = \(w.s) rad/s"]) }

private let t_p4_carousel: ProblemTemplate = T("p4.carousel", "Rotational Dynamics", "Pulling mass inward speeds up the spin",
  "With no outside torque Iω is fixed, so shrinking I raises ω. Kinetic energy L²/(2I) goes up too, paid for by the work of walking inward.") { g in
    let M = 2 * g.i(20, 100), p = g.i(20, 80), w = g.i(1, 12), R = g.i(2, 5), r1 = g.i(1, 4)
    guard r1 < R else { return nil }
    let i1 = M / 2 * R * R + p * R * R, i2 = M / 2 * R * R + p * r1 * r1
    let ans = Rat(i1 * w, i2)
    guard ans.d <= 7 else { return nil }
    return Q("A \(p) kg student stands at the rim of a freely spinning disk of mass \(M) kg and radius \(R) m (I = ½MR²), turning at \(w) rad/s. She walks inward until she is \(r1) m from the center. Find the new angular speed in rad/s.", ans,
             "Does anything outside the disk-plus-student system twist it?",
             ["I₁ = ½(\(M))(\(R)²) + \(p)(\(R)²) = \(i1)", "I₂ = ½(\(M))(\(R)²) + \(p)(\(r1)²) = \(i2)", "ω₂ = I₁ω₁/I₂ = \(ans.s) rad/s"]) }

private let t_p4_torquet: ProblemTemplate = T("p4.torquet", "Rotational Dynamics", "Angular impulse is the area under torque vs. time",
  "τ = dL/dt is Newton's second law for rotation. When the torque changes you can't use τ = Iα once with a single α. You add up τ dt.") { g in
    let a = g.i(1, 6), b = g.i(0, 9), t = g.i(1, 6), i = g.i(1, 12)
    let j = polyInt([3 * a, 0, b], 0, t), w = j / Rat(i)
    guard w.d <= 6 else { return nil }
    return Q("A wheel with rotational inertia \(i) kg·m² starts from rest. A torque τ(t) = \(poly([3 * a, 0, b], "t")) N·m acts on it. Find its angular speed at t = \(t) s, in rad/s.", w,
             "The torque isn't constant. What does its integral over time give you?",
             ["ΔL = ∫₀^\(t) (\(poly([3 * a, 0, b], "t"))) dt = \(j.s)", "ω = ΔL/I = \(j.s)/\(i) = \(w.s) rad/s"]) }

private let t_p4_loop: ProblemTemplate = T("p4.loop", "Circular Motion", "Energy gives the speed, Newton's second law gives the force",
  "Height sets v² at the top; the circle then demands mv²/R of inward force. Gravity supplies mg of it and the track supplies only what's missing.") { g in
    let R = g.i(1, 12), mk = g.i(1, 12), x = g.i(1, 9)
    let h2 = 5 * R + x                        // 2h
    let N = Rat(mk * 10 * (h2 - 5 * R), R)
    guard N.d <= 6 else { return nil }
    return Q("A \(mk) kg block slides from rest down a frictionless track from height \(Rat(h2, 2).s) m, then through a vertical loop of radius \(R) m. Find the force the track exerts on it at the top of the loop, in newtons. (g = 10)", N,
             "How high is the top of the loop above the ground? Which forces point toward the center there?",
             ["Top: v² = 2g(h − 2R) = \(10 * (h2 - 4 * R))", "N + mg = mv²/R", "N = \(mk)·\(10 * (h2 - 4 * R))/\(R) − \(mk * 10) = \(N.s) N"]) }

private let t_p4_imp: ProblemTemplate = T("p4.imp", "Momentum", "Impulse is the integral of force over time",
  "Each instant contributes F dt of momentum. The force doesn't have to be constant, only integrable.") { g in
    let a = 3 * g.i(1, 5), b = 2 * g.nz(6), c = g.i(0, 9), t = g.i(1, 5), mk = g.i(1, 10), v0 = g.i(1, 9)
    let j = polyInt([a, b, c], 0, t), v = Rat(v0) + j / Rat(mk)
    guard v.d <= 5 else { return nil }
    return Q("A \(mk) kg cart moving at \(v0) m/s in the +x direction feels a net force F(t) = \(poly([a, b, c], "t")) N. Find its velocity at t = \(t) s, in m/s.", v,
             "F changes with time. Which integral of F gives a change in velocity?",
             ["J = ∫₀^\(t) (\(poly([a, b, c], "t"))) dt = \(j.s) N·s", "Δv = J/m = \((j / Rat(mk)).s)", "v = \(v0) + (\((j / Rat(mk)).s)) = \(v.s) m/s"]) }

private let t_p4_workx: ProblemTemplate = T("p4.workx", "Work", "Work is the integral of force over distance",
  "Force as a function of position pairs with energy, not momentum. ∫F dx gives ½mv² directly, with no time needed.") { g in
    let a = 3 * g.i(0, 4), b = 2 * g.i(0, 8), c = g.i(1, 9), d = g.i(1, 6), mk = 2 * g.i(1, 6)
    let w = polyInt([a, b, c], 0, d); guard a + b > 0, w.isInt, w.n % (mk / 2) == 0, let v = isqrt(w.n / (mk / 2)) else { return nil }
    return Q("A \(mk) kg block starts from rest at x = 0 on a frictionless floor. The force on it is F(x) = \(poly([a, b, c])) N. How fast is it moving at x = \(d) m, in m/s?", v,
             "The force depends on position, not time. Which quantity does that make easy to find?",
             ["W = ∫₀^\(d) (\(poly([a, b, c]))) dx = \(w.s) J", "½(\(mk))v² = \(w.s)", "v = \(v) m/s"]) }

private let t_p4_dragdist: ProblemTemplate = T("p4.dragdist", "Drag", "Trade dt for dx when force depends on speed",
  "Newton gives m dv/dt = −bv. Since v = dx/dt, m dv = −b dx: speed falls in proportion to distance, so the object covers a finite distance even though it never quite stops.") { g in
    let mk = g.i(1, 24), v = g.i(2, 40), b = g.i(1, 12)
    let x = Rat(mk * v, b); guard x.d <= 5 else { return nil }
    return Q("A \(mk) kg boat cuts its engine at \(v) m/s. The only horizontal force on it is drag, F = −\(co(b, "v")) (SI units). How far does it travel before it effectively stops, in meters?", x,
             "You want distance, not time. Can you rewrite dv/dt so that time disappears?",
             ["m dv/dt = −\(co(b, "v")) and v dt = dx", "m dv = −\(b == 1 ? "" : "\(b) ")dx, so mv₀ = bx", "x = \(mk)·\(v)/\(b) = \(x.s) m"]) }

private let t_p4_terminal: ProblemTemplate = T("p4.terminal", "Drag", "At terminal speed the net force is zero",
  "As speed rises drag grows until it equals gravity. After that there is no net force and the speed holds.") { g in
    let v = g.i(2, 40), c = g.i(1, 12), k = g.i(2, 6), w = g.i(0, 1)
    guard (c * v * v) % 10 == 0, c * v * v <= 9000 else { return nil }
    let mk = c * v * v / 10
    if w == 0 { return Q("A \(mk) kg object falls with air drag F = \(co(c, "v²")) (SI units). What speed does it settle at, in m/s? (g = 10)", v,
             "What's true about the forces once the speed stops changing?", ["Drag = weight: \(co(c, "v²")) = \(mk * 10)", "v² = \(v * v), so v = \(v) m/s"]) }
    guard v % k == 0 else { return nil }
    let u = v / k, a = Rat(10) * (Rat(1) - Rat(1, k * k)); guard a.d <= 36 else { return nil }
    return Q("A \(mk) kg object falls with air drag F = \(co(c, "v²")) (SI units). What is its downward acceleration at the moment it falls at \(u) m/s? (g = 10)", a,
             "Draw the two forces at that speed. Which is bigger, and by how much?",
             ["Drag = \(c)·\(u)² = \(c * u * u) N; weight = \(mk * 10) N", "a = (\(mk * 10) − \(c * u * u))/\(mk) = \(a.s) m/s²", "(It would stop accelerating at \(v) m/s.)"]) }

private let t_p4_uforce: ProblemTemplate = T("p4.uforce", "Energy", "Force is the downhill slope of potential energy",
  "F = −dU/dx: objects get pushed toward lower U, harder where the curve is steeper.") { g in
    let a = g.nz(4), b = g.nz(8), c = g.nz(9), x = g.nz(3), mk = g.i(1, 6)
    let f = -(3 * a * x * x + 2 * b * x + c), r = Rat(f, mk); guard r.d <= 6, f != 0 else { return nil }
    return Q("A \(mk) kg particle has potential energy U(x) = \(poly([a, b, c, 0])) J. Find its acceleration at x = \(m(x)) m, in m/s². Include the sign.", r,
             "How do you get a force out of a potential-energy function?",
             ["F = −dU/dx = −(\(poly([3 * a, 2 * b, c])))", "At x = \(m(x)): F = \(m(f)) N", "a = F/m = \(r.s) m/s²"]) }

private let t_p4_uequil: ProblemTemplate = T("p4.uequil", "Energy", "Stable equilibrium is a valley of U(x)",
  "Equilibrium needs dU/dx = 0. It's stable only where U curves upward, because then any nudge creates a force back toward the bottom.") { g in
    let p = g.i(-9, 8), q = g.i(-8, 9), k = g.i(1, 4); guard p < q, (p + q) % 2 == 0 || k % 2 == 0 else { return nil }
    // U' = 6k(x−p)(x−q)
    let cs = [2 * k, -3 * k * (p + q), 6 * k * p * q, 0]
    return Q("A particle has U(x) = \(poly(cs)) J. It has two equilibrium positions. At what x (in meters) is the equilibrium stable?", q,
             "Both points have zero force. What must the shape of U look like for the particle to come back when nudged?",
             ["U′ = \(poly(polyDeriv(cs))) = \(6 * k)(x\(tail(-p)))(x\(tail(-q))) → x = \(m(p)), \(m(q))", "U″ = \(poly(polyDeriv(polyDeriv(cs)))): negative at \(m(p)), positive at \(m(q))", "Stable at x = \(m(q)) m"]) }

private let t_p4_smallosc: ProblemTemplate = T("p4.smallosc", "Oscillations", "Every smooth valley is a spring up close",
  "Near a minimum U ≈ U₀ + ½U″(x − x₀)². That's a spring with k = U″(x₀), so ω² = U″/m whatever the full curve looks like.") { g in
    let x0 = g.i(1, 5), w = g.i(1, 9), a = g.i(1, 4)
    // U = a x³ − 3a x0² x ; U'' at x0 = 6 a x0
    let k = 6 * a * x0; guard k % (w * w) == 0 else { return nil }
    let mk = k / (w * w)
    return Q("A \(mk) kg bead moves in the potential U(x) = \(poly([a, 0, -3 * a * x0 * x0, 0])) J. For small oscillations about its stable equilibrium, find the angular frequency ω in rad/s.", w,
             "Zoom in on the bottom of the valley. What plays the role of the spring constant?",
             ["U′ = 0 at x = \(x0) (the valley)", "k_eff = U″(\(x0)) = \(6 * a)·\(x0) = \(k) N/m", "ω = √(\(k)/\(mk)) = \(w) rad/s"]) }

private let t_p4_springcatch: ProblemTemplate = T("p4.springcatch", "Oscillations", "Momentum for the collision, energy for the spring",
  "The sticky collision destroys kinetic energy, so energy conservation only starts after it. Using one principle across both stages is the classic mistake.") { g in
    let m1 = g.i(1, 6), m2 = g.i(1, 12), v = g.i(2, 30), w = g.i(1, 6)
    let M = m1 + m2, k = M * w * w, A = Rat(m1 * v, M * w); guard A.d <= 6, k <= 600 else { return nil }
    return Q("A \(m1) kg lump of clay moving at \(v) m/s hits and sticks to a \(m2) kg block at rest, attached to a spring (k = \(k) N/m) on a frictionless floor. Find the maximum compression of the spring in meters.", A,
             "There are two stages here. Is the same quantity conserved in both?",
             ["Collision: \(m1)·\(v) = \(M)·v′ → v′ = \(Rat(m1 * v, M).s) m/s", "Spring: ½(\(M))v′² = ½(\(k))A²", "A = v′√(m/k) = v′/\(w) = \(A.s) m"]) }

private let t_p4_physpend: ProblemTemplate = T("p4.physpend", "Oscillations", "A physical pendulum matches a simple one of length I/(md)",
  "Both obey θ″ = −(mgd/I)θ. Comparing with g/L shows a swinging rigid body acts like a point mass at distance I/(md).") { g in
    let L = 3 * g.i(1, 60), kind = g.i(0, 3)
    let (d, r): (String, Rat) = [("A uniform rod of length \(L) cm swings about one end (I = ⅓ML²)", Rat(2 * L, 3)),
                                 ("A thin hoop of radius \(L) cm swings about a nail at its rim (I = 2MR²)", Rat(2 * L)),
                                 ("A solid disk of radius \(L) cm swings about a pin at its rim (I = 3/2 MR²)", Rat(3 * L, 2)),
                                 ("A solid sphere of radius \(L) cm swings about a point on its surface (I = 7/5 MR²)", Rat(7 * L, 5))][kind]
    return Q("\(d). What length of simple pendulum, in centimeters, would have the same small-swing period?", r,
             "For small angles, what plays the role of g/L in the rigid body's equation of motion?",
             ["Iα = −mgdθ → ω² = mgd/I", "Simple pendulum: ω² = g/L_eq", "L_eq = I/(md) = \(r.s) cm"]) }

private let t_p4_kepler: ProblemTemplate = T("p4.kepler", "Gravitation", "T² grows as r³",
  "Gravity supplies the centripetal force, so v² = GM/r and T = 2πr/v. Going farther means a longer path at a lower speed, so both effects lengthen the period.") { g in
    let k = g.i(2, 7), t = g.i(1, 40), out = g.i(0, 1) == 1
    let a = out ? t * k * k * k : t
    let given = out ? t : t * k * k * k
    guard a <= 2500, given <= 2500 else { return nil }
    return Q("A moon orbits a planet in a circle with a period of \(given) days. A second moon's orbit radius is \(out ? "\(k * k) times as large" : "1/\(k * k) as large"). What is the second moon's period in days?", a,
             "How does orbital speed change with radius? Then how does the period change?",
             ["T² ∝ r³, so T ∝ r^(3/2)", "Factor: \(out ? "\(k * k)" : "(1/\(k * k))")^(3/2) = \(out ? "" : "1/")\(k * k * k)", "T = \(a) days"]) }

private let t_p4_ellipse: ProblemTemplate = T("p4.ellipse", "Gravitation", "Gravity always points at the center, so angular momentum is fixed",
  "A central force has zero torque about the center. At the closest and farthest points v ⟂ r, so rv is the same at both.") { g in
    let rp = g.i(2, 30), ra = g.i(3, 90), va = g.i(1, 30); guard ra > rp, (ra * va) % rp == 0 else { return nil }
    let vp = ra * va / rp
    return Q("A comet is \(ra) million km from the Sun at its farthest point, moving at \(va) km/s. How fast is it moving at its closest point, \(rp) million km away, in km/s?", vp,
             "What torque does the Sun exert on the comet about the Sun?",
             ["No torque: r₁v₁ = r₂v₂ at the two ends", "v = \(ra)·\(va)/\(rp) = \(vp) km/s"]) }

private let t_p4_cmrod: ProblemTemplate = T("p4.cmrod", "Center of Mass", "Weight each slice by its own mass",
  "The center of mass is ∫x dm / ∫dm. A rod that gets denser along its length has its balance point pulled toward the heavy end.") { g in
    let a = g.i(0, 8), b = g.i(1, 8), L = g.i(1, 9)
    let mass = polyInt([b, a], 0, L), mom = polyInt([b, a, 0], 0, L), x = mom / mass
    return Q("A thin rod lies from x = 0 to x = \(L) m with linear density λ(x) = \(poly([b, a])) kg/m. Find its center of mass in meters.", x,
             "How much mass is in a slice dx? How do you average position using those weights?",
             ["M = ∫₀^\(L) (\(poly([b, a]))) dx = \(mass.s) kg", "∫₀^\(L) x(\(poly([b, a]))) dx = \(mom.s)", "x_cm = \(mom.s) ÷ \(mass.s) = \(x.s) m"]) }

private let t_p4_irod: ProblemTemplate = T("p4.irod", "Rotational Dynamics", "Rotational inertia adds up r² dm",
  "Distance is squared because a piece twice as far moves twice as fast AND has twice the lever arm. Mass far from the axis dominates.") { g in
    let a = 3 * g.i(0, 5), b = 4 * g.i(0, 5), L = g.i(1, 4); guard a + b > 0 else { return nil }
    let r = polyInt([b, a, 0, 0], 0, L)
    return Q("A rod runs from x = 0 to x = \(L) m with linear density λ(x) = \(poly([b, a])) kg/m. Find its rotational inertia about an axis at x = 0, perpendicular to the rod, in kg·m².", r,
             "What is the contribution of one slice dx at position x?",
             ["dI = x² dm = x²(\(poly([b, a]))) dx", "I = ∫₀^\(L) \(terms([(b, "x³"), (a, "x²")])) dx = \(r.s) kg·m²"]) }

private let t_p4_stack: ProblemTemplate = T("p4.stack", "Newton's 2nd Law", "Friction is the only force that can accelerate the top block",
  "The top block can't accelerate faster than μg, because friction is all that pulls it. If the pair moves together, the whole system shares that limit.") { g in
    let a = g.i(1, 12), b = g.i(1, 20), mu = g.i(1, 9)
    return Q("A \(a) kg block sits on a \(b) kg slab on a frictionless floor. The coefficient of static friction between them is 0.\(mu). What is the largest horizontal force you can apply to the SLAB without the top block slipping, in newtons? (g = 10)", mu * (a + b),
             "Which force makes the top block accelerate at all? What's its limit?",
             ["Top block: a_max = μg = \(mu) m/s²", "Whole system: F = (\(a) + \(b))·\(mu) = \(mu * (a + b)) N"]) }

private let t_p4_stacktop: ProblemTemplate = T("p4.stacktop", "Newton's 2nd Law", "Ask which block friction is dragging along",
  "Now friction accelerates the slab, not the block. The slab's acceleration limit is μm₁g/m₂, and that sets the limit for the pair.") { g in
    let a = g.i(1, 12), b = g.i(1, 20), mu = g.i(1, 9); let r = Rat(mu * a * (a + b), b); guard r.d <= 6 else { return nil }
    return Q("A \(a) kg block sits on a \(b) kg slab on a frictionless floor. The coefficient of static friction between them is 0.\(mu). What is the largest horizontal force you can apply to the TOP BLOCK without it slipping on the slab, in newtons? (g = 10)", r,
             "This time you pull the top block. What accelerates the slab?",
             ["Slab: friction ≤ 0.\(mu)·\(a)·10 = \(mu * a) N, so a_max = \(Rat(mu * a, b).s) m/s²", "System: F = (\(a) + \(b))·a_max = \(r.s) N"]) }

private let t_p4_rocket: ProblemTemplate = T("p4.rocket", "Momentum", "Thrust is the rate exhaust carries momentum away",
  "Every second dm/dt of gas leaves at speed u, taking u·dm/dt of momentum. By Newton's third law that's a forward force.") { g in
    let u = 100 * g.i(5, 30), r = g.i(2, 40), M = 100 * g.i(1, 60); let a = Rat(u * r, M) - Rat(10)
    guard a.n > 0, a.d <= 4, a.n / a.d <= 90 else { return nil }
    return Q("A rocket of total mass \(M) kg lifts off vertically, expelling \(r) kg of gas per second at \(u) m/s relative to the rocket. Find its initial acceleration in m/s². (g = 10)", a,
             "How much momentum leaves with the exhaust each second?",
             ["Thrust = u·dm/dt = \(u)·\(r) = \(u * r) N", "Net force = \(u * r) − \(M * 10)", "a = \(u * r)/\(M) − 10 = \(a.s) m/s²"]) }

private let t_p4_race: ProblemTemplate = T("p4.race", "Rotational Dynamics", "Less inertia per mr² wins the race",
  "a = g sinθ/(1 + β). Mass, radius and even the slope's steepness don't affect the order. Only how the mass is spread out does.") { g in
    let objs = g.shuffled([("a solid sphere", 40), ("a solid disk", 50), ("a hollow spherical shell", 67), ("a thin hoop", 100), ("a frictionless sliding block", 0)])
    let ms = [g.i(1, 9), g.i(1, 9), g.i(1, 9)]
    let three = Array(objs.prefix(3)); let ans = three.min { $0.1 < $1.1 }!
    let t = "\(three[0].0) (\(ms[0]) kg), \(three[1].0) (\(ms[1]) kg) and \(three[2].0) (\(ms[2]) kg)"
    return C("Three objects are released together from the top of the same ramp: \(t). Rolling objects don't slip. Which reaches the bottom first?",
             [ans.0] + three.filter { $0.0 != ans.0 }.map { $0.0 } + ["They all tie"],
             "Which object has to put the smallest share of its energy into something other than moving forward?",
             ["a = g sinθ/(1 + β), where β = I/(mr²); a sliding block has β = 0", "Sphere 2/5 < disk 1/2 < shell 2/3 < hoop 1", "Smallest β here: \(ans.0). The masses don't matter."]) }

private let t_p4_limit: ProblemTemplate = T("p4.limit", "Reasoning", "Test a formula where you already know the answer",
  "A right formula must behave in extreme cases: equal masses should balance, a huge mass should barely move. Checking limits catches errors without redoing the algebra.") { g in
    let k = g.i(1, 60)
    switch g.i(0, 3) {
    case 0: return C("Without deriving it: masses m₁ > m₂ hang over a disk pulley of mass \(2 * k) kg. Which expression could be the acceleration?",
             ["(m₁ − m₂)g/(m₁ + m₂ + \(k))", "(m₁ + m₂)g/(m₁ − m₂ + \(k))", "(m₁ − m₂)g/(m₁ + m₂ − \(k))", "(m₁ − m₂ + \(k))g/(m₁ + m₂)"],
             "What must a be when m₁ = m₂? What if the pulley were enormous?",
             ["If m₁ = m₂, a must be 0. That removes two options.", "A heavier pulley must make a smaller, so it adds to the denominator.", "(m₁ − m₂)g/(m₁ + m₂ + \(k))"])
    case 1: return C("Without deriving it: a block of mass M sits on a frictionless table, tied over a light pulley to a hanging \(k) kg mass. Which expression could be the tension?",
             ["\(k)Mg/(M + \(k))", "\(k)g(M + \(k))/M", "\(k)Mg/(M − \(k))", "\(k)²g/(M + \(k))"],
             "What must the tension be if M is zero? What if M is enormous?",
             ["If M = 0 there's nothing to pull, so T = 0.", "If M is enormous nothing moves, so T = \(k)g.", "Only \(k)Mg/(M + \(k)) does both."])
    case 2: return C("Without deriving it: a \(k) kg cart at speed v hits and sticks to a cart of mass M at rest. Which expression could be the kinetic energy lost?",
             ["½·\(k)Mv²/(M + \(k))", "½·\(k)²v²/(M + \(k))", "½·\(k)(M + \(k))v²/M", "½·M²v²/(M + \(k))"],
             "What if M were zero? What if it were a wall?",
             ["If M = 0 nothing is hit, so nothing is lost.", "If M is enormous the cart stops, losing ½·\(k)v².", "Only ½·\(k)Mv²/(M + \(k)) does both."])
    default: return C("Without deriving it: a \(k) Ω resistor and a resistor R are connected in parallel. Which expression could be their combined resistance?",
             ["\(k)R/(R + \(k))", "(R + \(k))/(\(k)R)", "\(k)R/(R − \(k))", "R²/(R + \(k))"],
             "What if R were zero? What if R were enormous?",
             ["R = 0 is a bare wire, so the total must be 0.", "An enormous R does nothing, so the total must be \(k).", "Only \(k)R/(R + \(k)) does both."])
    } }

private let t_p4_dim: ProblemTemplate = T("p4.dim", "Reasoning", "Units alone can fix the exponents",
  "Both sides of a physical law must have the same units. With only a few relevant quantities, that often pins down the whole formula up to a pure number.") { g in
    let (t, a, w): (String, Rat, String) = g.pick([
        ("The speed of waves on a string depends only on tension F and mass per length μ: v = F^p μ^q", Rat(1, 2), "p"),
        ("The speed of waves on a string depends only on tension F and mass per length μ: v = F^p μ^q", Rat(-1, 2), "q"),
        ("A spring oscillator's period depends only on m and k: T = C m^p k^q", Rat(-1, 2), "q"),
        ("The power needed to push through air depends on density ρ, area A and speed v: P = C ρ^p A^q v^s", Rat(3), "s"),
        ("The drag force at high speed depends on density ρ, area A and speed v: F = C ρ^p A^q v^s", Rat(2), "s"),
        ("The period of a planet's orbit depends on r and GM: T = C r^p (GM)^q", Rat(3, 2), "p"),
        ("The period of a planet's orbit depends on r and GM: T = C r^p (GM)^q", Rat(-1, 2), "q"),
        ("Escape speed depends on GM and R: v = C (GM)^p R^q", Rat(-1, 2), "q"),
        ("The frequency of a vibrating droplet depends on surface tension σ (N/m), density ρ and radius r: f = C σ^p ρ^q r^s", Rat(-3, 2), "s")])
    return Q("\(t). Using units alone, find the exponent \(w).", a, "Write each quantity in kg, m and s. What must match on both sides?",
             ["Write every quantity in kg, m, s", "Match the power of each unit on both sides", "\(w) = \(a.s)"]) }

private let t_p4_spotE: ProblemTemplate = T("p4.spotE", "Reasoning", "Find the first line that isn't justified",
  "Conservation laws come with conditions. A sticky collision loses kinetic energy, so energy can't be carried through it. Momentum can.") { g in
    let a = g.i(1, 5), b = g.i(1, 9), v = 2 * g.i(2, 15), w = g.i(0, 2)
    let lines = [["The string's tension does no work on the swinging block.", "So ½(\(a))(\(v))² = (\(a) + \(b))gh from just before impact to the top.", "Then h = ½(\(a))(\(v))²/((\(a) + \(b))g)."],
                 ["Just after impact they move at u = \(a)·\(v)/(\(a) + \(b)).", "From then on, ½(\(a) + \(b))u² = (\(a) + \(b))gh.", "Then h = u²/(2g)."],
                 ["The collision conserves energy, so ½(\(a))(\(v))² = ½(\(a) + \(b))u².", "From then on, ½(\(a) + \(b))u² = (\(a) + \(b))gh.", "Then h = u²/(2g)."]][w]
    let right = ["Line 2", "No mistake", "Line 1"][w]
    let why = [["Line 1 is true: tension is perpendicular to the motion.", "Line 2 carries kinetic energy through a sticky collision, which loses some.", "Fix: momentum for the impact, then energy for the swing."],
               ["Line 1 is momentum conservation, which holds in the impact.", "Line 2 starts after the impact, when only gravity does work.", "Every line holds up."],
               ["The lump sticks, so the collision does not conserve energy.", "Line 1 should be momentum: \(a)·\(v) = (\(a) + \(b))u.", "The other two lines are fine."]][w]
    return C("A \(a) kg clay ball at \(v) m/s sticks to a hanging \(b) kg block, which swings up to height h. A student writes:\n(1) \(lines[0])\n(2) \(lines[1])\n(3) \(lines[2])\nWhich line contains the first mistake?",
             [right] + ["Line 1", "Line 2", "Line 3", "No mistake"].filter { $0 != right }, "During which part of this is mechanical energy really conserved? Is momentum?", why) }

let physicsExpertMechanics: [ProblemTemplate] = [
    t_p4_roll, t_p4_rollslick, t_p4_atwood, t_p4_spool, t_p4_rodstick, t_p4_carousel, t_p4_torquet,
    t_p4_loop, t_p4_imp, t_p4_workx, t_p4_dragdist, t_p4_terminal, t_p4_uforce, t_p4_uequil, t_p4_smallosc,
    t_p4_springcatch, t_p4_physpend, t_p4_kepler, t_p4_ellipse, t_p4_cmrod, t_p4_irod, t_p4_stack,
    t_p4_stacktop, t_p4_rocket, t_p4_race, t_p4_limit, t_p4_dim, t_p4_spotE,
]


private let t_p4_insphere: ProblemTemplate = T("p4.insphere", "Gauss's Law", "Only the charge you've enclosed counts",
  "Inside a uniform ball, enclosed charge grows as r³ while the Gaussian surface grows as r², so E grows as r. Outside, all the charge is enclosed and E falls as 1/r².") { g in
    let R = g.i(2, 20), r = g.i(1, 60), k = g.i(1, 60); guard r != R else { return nil }
    let E = k * R; let a = r < R ? Rat(E * r, R) : Rat(E * R * R, r * r); guard a.d <= 9 else { return nil }
    return Q("An insulating ball of radius \(R) cm has charge spread uniformly through its volume. The field at its surface is \(E) N/C. Find the field \(r) cm from the center, in N/C.", a,
             "Is the point inside or outside? How much charge does a sphere through it enclose?",
             r < R ? ["Q_enc ∝ r³ and area ∝ r², so E ∝ r inside", "E = \(E)·(\(r)/\(R)) = \(a.s) N/C"] : ["Outside, the ball acts like a point charge: E ∝ 1/r²", "E = \(E)·(\(R)/\(r))² = \(a.s) N/C"]) }

private let t_p4_rhor: ProblemTemplate = T("p4.rhor", "Gauss's Law", "Add up charge shell by shell",
  "A shell of radius r has volume 4πr² dr, so far shells hold much more charge. Uniform-density formulas fail as soon as ρ varies.") { g in
    let n = g.i(1, 3), c = g.i(1, 12), R = g.i(1, 5); let k = Rat(4 * c * ipow(R, n + 3), n + 3)
    return Q("A ball of radius \(R) m has charge density ρ(r) = \(co(c, pw("r", n))) μC/m³. Its total charge is kπ μC. Find k.", k,
             "What's the volume of a thin shell at radius r?",
             ["dq = ρ·4πr² dr = \(4 * c)π \(pw("r", n + 2)) dr", "Q = \(4 * c)π·\(R)\(sup(n + 3))/\(n + 3) = \(k.s)π", "k = \(k.s)"]) }

private let t_p4_flux: ProblemTemplate = T("p4.flux", "Gauss's Law", "Surround the charge with symmetry, then divide",
  "Total flux is q/ε₀ no matter the surface. Stack enough copies to center the charge, and each identical piece gets an equal share.") { g in
    let k = g.i(1, 60), (p, d) = g.pick([("at the center of a cube. Find the flux through ONE face", 6), ("at one corner of a cube. Find the total flux through the whole cube", 8),
        ("at the center of one face of a cube. Find the total flux through the whole cube", 2), ("at the midpoint of one edge of a cube. Find the total flux through the whole cube", 4),
        ("at one corner of a cube. Find the flux through one of the three faces that do NOT touch the charge", 24)])
    let r = Rat(k, d)
    return Q("A point charge q with q/ε₀ = \(k) N·m²/C sits \(p), in N·m²/C.", r,
             "How many identical cubes would you need to completely surround the charge?",
             ["Total flux from the charge = q/ε₀ = \(k)", "By symmetry the piece asked about gets 1/\(d) of it", "Φ = \(k)/\(d) = \(r.s)"]) }

private let t_p4_vgrad: ProblemTemplate = T("p4.vgrad", "Electric Potential", "The field is the downhill slope of V",
  "E points toward decreasing potential. Each component is minus the partial derivative in that direction, holding the other coordinate still.") { g in
    let a = g.nz(5), b = g.nz(7), c = g.nz(9), x = g.nz(4), y = g.nz(4), inX = g.i(0, 1) == 0
    let e = inX ? -(2 * a * x * y + c) : -(a * x * x + 2 * b * y)
    return Q("In a region the potential is V(x, y) = \(terms([(a, "x²y"), (b, "y²"), (c, "x")])) volts (x, y in meters). Find E\(inX ? "ₓ" : "_y") at the point (\(m(x)), \(m(y))), in V/m. Include the sign.", e,
             "Which variable changes and which stays fixed when you want E\(inX ? "ₓ" : "_y")?",
             ["E\(inX ? "ₓ = −∂V/∂x" : "_y = −∂V/∂y") = −(\(inX ? terms([(2 * a, "xy"), (c, "")]) : terms([(a, "x²"), (2 * b, "y")])))", "At (\(m(x)), \(m(y))): \(m(e)) V/m"]) }

private let t_p4_dielectric: ProblemTemplate = T("p4.dielectric", "Circuits", "First ask what is held fixed: charge or voltage",
  "Disconnected, Q can't change, so U = Q²/2C falls as C rises. Connected, V can't change, so U = ½CV² rises. Same slab, opposite result.") { g in
    let k = g.i(2, 12), u = k * g.i(1, 60), on = g.i(0, 1) == 1; let a = on ? u * k : u / k; guard a <= 2500 else { return nil }
    return Q("A capacitor stores \(u) mJ. \(on ? "While it stays connected to the battery" : "The battery is disconnected, and then") a dielectric slab with κ = \(k) is slid in to fill the gap. How much energy does it store now, in mJ?", a,
             "Which can't change here, the charge or the voltage?",
             on ? ["The battery fixes V; C becomes \(k)C", "U = ½CV² → \(k) × \(u) = \(a) mJ"] : ["Isolated plates fix Q; C becomes \(k)C", "U = Q²/(2C) → \(u)/\(k) = \(a) mJ"]) }

private let t_p4_capshare: ProblemTemplate = T("p4.capshare", "Circuits", "Charge is conserved; energy isn't",
  "Connected plates trade charge until their voltages match. The missing energy goes into heat in the wires, however small their resistance.") { g in
    let a = g.i(1, 20), b = g.i(1, 20), v = g.i(2, 60); let r = Rat(a * v, a + b); guard r.d <= 5 else { return nil }
    return Q("A \(a) μF capacitor is charged to \(v) V and disconnected. It is then connected across an uncharged \(b) μF capacitor. Find the final voltage across them, in volts.", r,
             "What can't leave the isolated pair of plates?",
             ["Q = \(a)·\(v) = \(a * v) μC, shared", "C_total = \(a + b) μF at one common voltage", "V = \(a * v)/\(a + b) = \(r.s) V"]) }

private let t_p4_rcstart: ProblemTemplate = T("p4.rcstart", "Circuits", "An empty capacitor is a wire; a full one is a gap",
  "Capacitor voltage can't jump. At t = 0 it's 0 V, like a wire. Long after, no current flows into it, like an open switch.") { g in
    let r1 = g.i(1, 20), r2 = g.i(1, 20), v = g.i(2, 120), late = g.i(0, 1) == 1
    let a = late ? Rat(v, r1 + r2) : Rat(v, r1); guard a.d <= 5 else { return nil }
    return Q("A \(v) V battery is in series with R₁ = \(r1) Ω. After R₁, resistor R₂ = \(r2) Ω and an uncharged capacitor are connected in parallel with each other. What current flows through R₁ \(late ? "a long time after" : "at the instant") the switch closes, in amps?", a,
             late ? "Once the capacitor is full, how much current goes into it?" : "An uncharged capacitor has 0 V across it. What does it act like?",
             late ? ["Full capacitor: no current in that branch", "I = \(v)/(\(r1) + \(r2)) = \(a.s) A"] : ["Uncharged capacitor shorts out R₂", "I = \(v)/\(r1) = \(a.s) A"]) }

private let t_p4_rcheat: ProblemTemplate = T("p4.rcheat", "Circuits", "Half the battery's energy always becomes heat",
  "The battery delivers QV, but the capacitor stores only ½QV. The other half burns in the resistor, and R only changes how long that takes.") { g in
    let c = g.i(1, 20), v = 2 * g.i(1, 12), r = g.i(2, 90); let a = c * v * v / 2; guard a <= 2500 else { return nil }
    return Q("An uncharged \(c) μF capacitor is charged by a \(v) V battery through a \(r) Ω resistor. How much total heat is produced in the resistor, in μJ?", a,
             "Compare what the battery supplies with what the capacitor ends up storing.",
             ["Battery supplies QV = CV² = \(c * v * v) μJ", "Capacitor stores ½CV² = \(a) μJ", "Heat = \(a) μJ. R doesn't matter."]) }

private let t_p4_rl: ProblemTemplate = T("p4.rl", "Circuits", "An inductor's current can't jump",
  "V_L = L di/dt, so a sudden change would need infinite voltage. The current starts at zero with the full battery voltage across L, then settles to V/R.") { g in
    let v = g.i(4, 120), r = g.i(1, 20), l = g.i(1, 12), i = g.i(0, 9); let a = Rat(v - i * r, l); guard a.n > 0, a.d <= 6 else { return nil }
    return Q("A \(v) V battery, a \(r) Ω resistor and a \(l) H inductor are in series. At the moment the current is \(i) A, how fast is it increasing, in A/s?", a,
             "How much voltage is left for the inductor once the resistor takes its share?",
             ["\(v) − \(i)·\(r) = L di/dt", "V_L = \(v - i * r) V", "di/dt = \(v - i * r)/\(l) = \(a.s) A/s"]) }

private let t_p4_lc: ProblemTemplate = T("p4.lc", "Oscillations", "Charge and current trade energy like a mass on a spring",
  "½Q²/C plays the spring and ½LI² plays the moving mass. Peak current comes when the capacitor is empty.") { g in
    // C in μF, L in mH: √(LC) = √(cl)·10⁻⁴·√10 s, so pick cl = 10k².
    let k = g.i(1, 9), c = g.i(1, 90), q = g.i(1, 90); guard (10 * k * k) % c == 0 else { return nil }
    let l = 10 * k * k / c, a = Rat(10 * q, k); guard a.d <= 6 else { return nil }
    return Q("A \(c) μF capacitor holding \(q) μC is connected to a \(l) mH inductor. Resistance is negligible. Find the largest current that flows, in milliamps.", a,
             "When the current peaks, where is all the energy?",
             ["½Q²/C = ½LI², so I = Q/√(LC)", "LC = \(c)·\(l) × 10⁻⁹ s², so √(LC) = \(k) × 10⁻⁴ s", "I = \(q) μC ÷ (\(k) × 10⁻⁴ s) = \(a.s) mA"]) }

private let t_p4_twoloop: ProblemTemplate = T("p4.twoloop", "Circuits", "What flows into a junction flows out",
  "The junction rule is charge conservation and the loop rule is energy conservation. The node voltage is the one unknown that both branches share.") { g in
    let r1 = g.i(1, 12), r2 = g.i(1, 12), r3 = g.i(1, 12), v1 = g.i(2, 60), v2 = g.i(2, 60)
    let node = (Rat(v1, r1) + Rat(v2, r2)) / (Rat(1, r1) + Rat(1, r2) + Rat(1, r3)), a = node / Rat(r3); guard a.d <= 6 else { return nil }
    return Q("Two batteries share a common ground. A \(v1) V battery feeds node P through \(r1) Ω, and a \(v2) V battery feeds the same node through \(r2) Ω. A \(r3) Ω resistor connects P to ground. Find the current in the \(r3) Ω resistor (from P to ground), in amps.", a,
             "Call the voltage at P by one letter. Can you write every current using it?",
             ["(\(v1) − V)/\(r1) + (\(v2) − V)/\(r2) = V/\(r3)", "V = \(node.s) V", "I = V/\(r3) = \(a.s) A"]) }

private let t_p4_wirezero: ProblemTemplate = T("p4.wirezero", "Magnetism", "Fields cancel closer to the weaker current",
  "Each wire's field falls as 1/r. Between parallel currents the fields oppose, so they balance where I₁/r₁ = I₂/r₂.") { g in
    let a = g.i(1, 20), b = g.i(1, 20), d = g.i(2, 60), same = g.i(0, 1) == 1; guard a != b || same else { return nil }
    let r = same ? Rat(a * d, a + b) : Rat(a * d, abs(a - b)); guard r.d <= 6 else { return nil }
    return Q("Two long parallel wires \(d) cm apart carry \(a) A and \(b) A in \(same ? "the same direction" : "opposite directions"). How far from the \(a) A wire is the magnetic field zero (in the plane of the wires), in cm?", r,
             "Sketch the field direction from each wire between them and outside them. Where can they cancel?",
             [same ? "Same direction: the fields oppose between the wires" : "Opposite directions: the fields oppose only outside, on the weaker wire's side", same ? "\(a)/x = \(b)/(\(d) − x)" : (a > b ? "\(a)/x = \(b)/(x − \(d))" : "\(a)/x = \(b)/(x + \(d))"), "x = \(r.s) cm"]) }

private let t_p4_cyclo: ProblemTemplate = T("p4.cyclo", "Magnetism", "Equal voltage doesn't mean equal radius",
  "Accelerating through V fixes qV = ½mv², and bending gives r = mv/(qB). Combined, r ∝ √(mV/q), which is how a mass spectrometer sorts isotopes.") { g in
    let k = g.i(2, 9), q = g.pick([1, 1, 4, 9]), r = g.i(1, 60), sq = isqrt(q)!
    let a = Rat(r * k, sq); guard a.d <= 3, k != sq else { return nil }
    return Q("Two ions are accelerated from rest through the same voltage, then enter the same magnetic field perpendicular to it. Ion A follows a circle of radius \(r) cm. Ion B has \(k * k) times A's mass and \(q == 1 ? "the same charge as A" : "\(q) times A's charge"). Find B's radius in cm.", a,
             "They don't enter at the same speed. How does speed depend on q and m here?",
             ["qV = ½mv² → mv = √(2mqV)", "r = mv/(qB) ∝ √(m/q)", "Factor √(\(k * k)/\(q)) → r = \(a.s) cm"]) }

private let t_p4_rails: ProblemTemplate = T("p4.rails", "Faraday's Law", "Induced current pushes back on the motion that makes it",
  "The current feels a force BIL against the rod's motion. If it pushed forward instead, the rod would speed itself up and make free energy.") { g in
    let B = g.i(1, 6), l = g.i(1, 6), v = g.i(1, 20), R = g.i(1, 24); let F = Rat(B * B * l * l * v, R); guard F.d <= 6 else { return nil }
    return Q("A rod of length \(l) m slides at \(v) m/s along rails joined by a \(R) Ω resistor, in a \(B) T field perpendicular to the plane of the rails. What force must you apply to keep its speed constant, in newtons? (Ignore friction.)", F,
             "What current flows, and which way does the field push on it?",
             ["ε = Blv = \(B * l * v) V, I = \(Rat(B * l * v, R).s) A", "Magnetic drag = BIl = \(F.s) N", "Constant speed → you push with \(F.s) N"]) }

private let t_p4_bt: ProblemTemplate = T("p4.bt", "Faraday's Law", "EMF comes from changing flux, not from flux",
  "A huge steady field induces nothing. Only dΦ/dt matters, so differentiate B(t) first, then plug in the time.") { g in
    let a = g.i(1, 6), b = g.nz(9), c = g.i(0, 9), t = g.i(1, 8), A = g.i(1, 9), n = g.pick([1, 1, 5, 10, 20])
    let e = abs(n * A * (2 * a * t + b)); guard e > 0, e <= 2500 else { return nil }
    return Q("A \(n == 1 ? "single loop" : "coil of \(n) turns") with area \(A) m² lies perpendicular to a field B(t) = \(poly([a, b, c], "t")) T. Find the size of the induced EMF at t = \(t) s, in volts.", e,
             "Would a constant field, however strong, induce anything?",
             ["ε = N·A·|dB/dt|", "dB/dt = \(poly([2 * a, b], "t")) → \(m(2 * a * t + b)) T/s at t = \(t)", "ε = \(n)·\(A)·\(abs(2 * a * t + b)) = \(e) V"]) }

private let t_p4_qflow: ProblemTemplate = T("p4.qflow", "Faraday's Law", "Total charge depends on the flux change, not on how fast it happens",
  "Pull faster and the current is bigger but lasts less time. ∫I dt = ΔΦ/R either way.") { g in
    let n = g.i(1, 40), A = g.i(1, 9), b1 = g.i(1, 12), b2 = -g.i(0, 6), R = g.i(1, 40); let q = Rat(n * A * (b1 - b2), R); guard q.d <= 6 else { return nil }
    return Q("A coil of \(n) turns, area \(A) m² and resistance \(R) Ω faces a \(b1) T field. The field \(b2 == 0 ? "drops to zero" : "reverses to \(-b2) T in the opposite direction"). How much total charge flows through the coil, in coulombs?", q,
             "You aren't told how long it takes. Does it matter?",
             ["∫I dt = (1/R)∫(dΦ/dt) dt = NΔΦ/R", "|ΔB| = \(b1 - b2) T", "q = \(n)·\(A)·\(b1 - b2)/\(R) = \(q.s) C"]) }

private let t_p4_falloop: ProblemTemplate = T("p4.falloop", "Faraday's Law", "Terminal speed: magnetic drag balances weight",
  "Faster falling means more EMF, more current and more upward force. The speed settles where B²L²v/R = mg.") { g in
    let B = g.i(1, 5), L = g.i(1, 5), mk = g.i(1, 20), R = g.i(1, 20); let v = Rat(mk * 10 * R, B * B * L * L); guard v.d <= 4, v.n / v.d <= 60 else { return nil }
    return Q("A \(mk) kg metal bar \(L) m long slides down two long vertical rails without friction. The rails are joined at the top through a \(R) Ω resistor, and a horizontal \(B) T field points straight through the circuit. What speed does the bar settle at, in m/s? (g = 10)", v,
             "At terminal speed, what must the magnetic force equal?",
             ["I = BLv/R, and force = BIL = B²L²v/R", "Set equal to mg = \(mk * 10) N", "v = \(mk * 10)·\(R)/\(B * B * L * L) = \(v.s) m/s"]) }

private let t_p4_ampwire: ProblemTemplate = T("p4.ampwire", "Magnetism", "Inside a wire, only the current you circle counts",
  "Enclosed current grows as r² and the loop as r, so B grows linearly inside. Outside, the current is fixed and B falls as 1/r.") { g in
    let R = g.i(2, 20), r = g.i(1, 60), k = g.i(1, 40); guard r != R else { return nil }
    let B = k * R, a = r < R ? Rat(B * r, R) : Rat(B * R, r); guard a.d <= 6 else { return nil }
    return Q("A thick straight wire of radius \(R) mm carries current spread evenly over its cross-section. The magnetic field at its surface is \(B) mT. Find the field \(r) mm from the wire's central axis, in mT.", a,
             "Draw an Amperian circle through the point. What fraction of the current is inside it?",
             r < R ? ["I_enc ∝ r², and B·2πr = μ₀I_enc, so B ∝ r inside", "B = \(B)·\(r)/\(R) = \(a.s) mT"] : ["Outside, all the current is enclosed: B ∝ 1/r", "B = \(B)·\(R)/\(r) = \(a.s) mT"]) }

private let t_p4_solscale: ProblemTemplate = T("p4.solscale", "Faraday's Law", "Inductance counts turns twice",
  "More turns make more field, and that field then links more turns. That's why L ∝ N², spread over the coil's length.") { g in
    let L0 = g.i(1, 60), n = g.i(2, 6), l = g.i(1, 6), r = g.i(1, 4); let a = Rat(L0 * n * n * r * r, l); guard a.d == 1, a.n <= 2500 else { return nil }
    return Q("A long solenoid has inductance \(L0) mH. A second one has \(n) times as many turns, \(l == 1 ? "the same length" : "\(l) times the length") and \(r == 1 ? "the same radius" : "\(r) times the radius"). Find its inductance in mH.", a,
             "N affects the field AND the number of loops that field passes through. What power of N does that give?",
             ["L = μ₀N²A/ℓ", "Factor: \(n)²·\(r)²/\(l) = \(Rat(n * n * r * r, l).s)", "L = \(a.s) mH"]) }

private let t_p4_lenz: ProblemTemplate = T("p4.lenz", "Faraday's Law", "The induced current fights the change, not the field",
  "Lenz's law is energy conservation. If the induced field helped the change along, it would build itself up for free.") { g in
    let into = g.i(0, 1) == 0, grow = g.i(0, 1) == 0, v = g.i(2, 60)
    let ccw = into == grow
    return C("A wire loop lies flat on this page in a \(v) mT magnetic field pointing \(into ? "into" : "out of") the page. The field is \(grow ? "growing stronger" : "getting weaker"). Which way does the induced current flow?",
             [ccw ? "Counterclockwise" : "Clockwise", ccw ? "Clockwise" : "Counterclockwise", "No current flows", "It alternates back and forth"],
             "Which way must the loop's own field point to oppose the change?",
             ["Flux \(into ? "into" : "out of") the page is \(grow ? "increasing" : "decreasing")", "So the loop makes field \(ccw ? "out of" : "into") the page", "Right-hand rule: \(ccw ? "counterclockwise" : "clockwise")"]) }

private let t_p4_pcharge: ProblemTemplate = T("p4.pcharge", "Electric Potential", "Potential adds as numbers; field adds as arrows",
  "V is a scalar, so there are no components to break up. That's why energy methods beat force methods when charges are scattered around.") { g in
    let a = g.nz(9), b = g.nz(9), r1 = g.i(1, 6), r2 = g.i(1, 6); let v = Rat(9 * a, r1) + Rat(9 * b, r2); guard v.d == 1, v.n != 0 else { return nil }
    return Q("Point P is \(r1) m from a charge of \(m(a)) nC and \(r2) m from a charge of \(m(b)) nC. Find the electric potential at P in volts, relative to infinity. (k = 9 × 10⁹) Include the sign.", v,
             "Do you need the angle between the two charges?",
             ["V = kq₁/r₁ + kq₂/r₂", "= 9(\(m(a)))/\(r1) + 9(\(m(b)))/\(r2)", "V = \(v.s) V"]) }

let physicsExpertEM: [ProblemTemplate] = [
    t_p4_insphere, t_p4_rhor, t_p4_flux, t_p4_vgrad, t_p4_dielectric, t_p4_capshare, t_p4_rcstart,
    t_p4_rcheat, t_p4_rl, t_p4_lc, t_p4_twoloop, t_p4_wirezero, t_p4_cyclo, t_p4_rails, t_p4_bt,
    t_p4_qflow, t_p4_falloop, t_p4_ampwire, t_p4_solscale, t_p4_lenz, t_p4_pcharge,
]
