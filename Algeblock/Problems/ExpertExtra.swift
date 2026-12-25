//
//  ExpertExtra.swift
//  Algeblock
//
//  The parts of AP Physics C and of a first course in vector calculus and
//  differential equations that the first bank left thin.
//

import Foundation

// MARK: - Electricity and magnetism

let t_p4_linecharge: ProblemTemplate = T("p4.linecharge", "Gauss's Law", "A line's field spreads around a circle, not a sphere",
  "Wrap the wire in a cylinder. Its side grows as r while the charge inside doesn't change, so E falls as 1/r instead of 1/r².") { g in
    let r = g.i(1, 30), s = g.i(1, 60), E = g.i(2, 400); guard r != s else { return nil }
    let a = Rat(E * r, s); guard a.d <= 6 else { return nil }
    return Q("A very long straight wire carries charge spread evenly along it. The electric field \(r) cm from the wire is \(E) N/C. What is it \(s) cm from the wire, in N/C?", a,
             "What closed surface has the same field all over its curved side?",
             ["E·2πrL = λL/ε₀, so E ∝ 1/r", "E = \(E)·\(r)/\(s) = \(a.s) N/C"]) }

private let t_p4_sheets: ProblemTemplate = T("p4.sheets", "Gauss's Law", "Fields from separate sheets just add",
  "A big flat sheet makes the same field at every distance, pointing away on both sides. With two sheets, the arrows help each other in one region and fight in another.") { g in
    let a = g.i(1, 400), b = g.i(1, 400), neg = g.i(0, 1) == 0, mid = g.i(0, 1) == 0; guard a != b else { return nil }
    let v = mid == neg ? a + b : abs(a - b)
    return Q("Two very large flat sheets of charge face each other. Alone, sheet A (positive) makes a field of \(a) N/C and sheet B (\(neg ? "negative" : "positive")) makes a field of \(b) N/C. How strong is the total field \(mid ? "between them" : "outside, beyond sheet B"), in N/C?", v,
             "Draw one arrow for each sheet at that spot. Do they agree?",
             [mid ? "Between them, A pushes toward B." : "Beyond B, A pushes away from both sheets.",
              neg ? "B pulls toward itself." : "B pushes away from itself.",
              mid == neg ? "Same direction: \(a) + \(b) = \(v) N/C" : "Opposite directions: |\(a) − \(b)| = \(v) N/C"]) }

let t_p4_shell: ProblemTemplate = T("p4.shell", "Conductors", "There's no field inside metal, so the inner wall cancels what it surrounds",
  "Draw a Gaussian surface inside the metal. E is zero there, so the charge it encloses must be zero. Whatever the inner wall used up has to be made up on the outside.") { g in
    let q = g.nz(60), S = g.nz(60), outer = g.i(0, 1) == 0
    return Q("A \(m(q)) nC point charge sits at the center of a hollow metal ball that carries a net charge of \(m(S)) nC. How much charge is on the ball's \(outer ? "outer" : "inner") surface, in nC?", outer ? q + S : -q,
             "What is the electric field inside the metal itself? What does that say about the charge enclosed?",
             ["E = 0 in the metal, so inner surface = \(m(-q)) nC"] + (outer ? ["Outer = \(m(S)) − (\(m(-q))) = \(m(q + S)) nC"] : [])) }

private let t_p4_arcv: ProblemTemplate = T("p4.arcv", "Electric Potential", "If every bit of charge is the same distance away, you don't need an integral",
  "Potential is k dq/r added up. When r never changes it comes out front, and what's left is the total charge, however it's spread around.") { g in
    let (x, R, h) = g.pick([(3, 4, 5), (4, 3, 5), (6, 8, 10), (8, 6, 10), (5, 12, 13), (12, 5, 13), (9, 12, 15), (12, 9, 15), (8, 15, 17), (15, 8, 17)])
    let q = g.nz(60), w = g.i(0, 1); let v = Rat(9 * q, w == 0 ? h : R); guard v.d <= 6 else { return nil }
    return Q(w == 0 ? "A thin ring of radius \(R) m carries \(m(q)) nC. Find the potential on its axis, \(x) m from its center, in volts. (k = 9×10⁹)"
                    : "A thin rod carrying \(m(q)) nC is bent into a \(g.pick(["quarter circle", "half circle", "three-quarter circle"])) of radius \(R) m. Find the potential at the center of the circle, in volts. (k = 9×10⁹)", v,
             "How far is each bit of the charge from the point?",
             [w == 0 ? "Every bit is √(\(R)² + \(x)²) = \(h) m away" : "Every bit is \(R) m away", "V = kQ/r = 9(\(m(q)))/\(w == 0 ? h : R) = \(v.s) V"]) }

private let t_p4_rodfield: ProblemTemplate = T("p4.rodfield", "Electric Fields", "Chop it into point charges and add them up",
  "Each slice is a point charge at its own distance. Integrating dx/x² from the near end to the far end gives 1/near − 1/far.") { g in
    let L = g.i(1, 12), a = g.i(1, 12), q = L * g.i(1, 20) * (g.i(0, 1) == 0 ? a : a + L)
    let E = Rat(9 * q, a * (a + L)); guard E.d <= 6, q <= 900 else { return nil }
    return Q("A thin rod \(L) m long carries \(q) nC spread evenly. Find the electric field on the rod's own line, \(a) m beyond one end, in N/C. (k = 9×10⁹)", E,
             "Take a slice dx of the rod at distance x from the point. How much charge is in it, and how much field does it make?",
             ["dq = (\(Rat(q, L).s)) dx, and dE = k dq/x²", "∫ dx/x² from \(a) to \(a + L) = 1/\(a) − 1/\(a + L) = \(Rat(L, a * (a + L)).s)", "E = 9·\(Rat(q, L).s)·\(Rat(L, a * (a + L)).s) = \(E.s) N/C"]) }

private let t_p4_biot: ProblemTemplate = T("p4.biot", "Magnetism", "Only the curved part makes field at the center",
  "In Biot–Savart, a piece of wire pointing straight at you contributes nothing, because dL × r̂ is zero. A partial loop gives its share of a full loop's field.") { g in
    let B = g.i(2, 120), R = g.i(1, 12), r = g.i(1, 12), th = g.pick([30, 45, 60, 90, 120, 135, 180, 270])
    let a = Rat(B * R * th, r * 360); guard a.d <= 6 else { return nil }
    return Q("A full circular loop of radius \(R) cm carrying a certain current makes \(B) μT at its center. A wire with the same current comes straight in toward a point P, follows a \(th)° arc of radius \(r) cm centered on P, and heads straight out again. Find the field at P, in μT.", a,
             "Which parts of the wire make any field at P?",
             ["The straight parts point at P, so they add nothing", "B ∝ (fraction of a circle)/radius", "\(B)·(\(th)/360)·(\(R)/\(r)) = \(a.s) μT"]) }

private let t_p4_looptorque: ProblemTemplate = T("p4.looptorque", "Magnetism", "A field twists a loop until it faces along the field",
  "The forces on opposite sides are equal and opposite but not lined up, so they cancel as a push and survive as a twist: τ = NIAB sin θ.") { g in
    let N = 10 * g.i(1, 20), I = g.i(1, 6), s = g.i(1, 5), b = g.i(1, 9), th = g.pick([90, 30]), plane = g.i(0, 1) == 0
    let a = Rat(N * I * s * s * b, 1000) * (th == 90 ? Rat(1) : Rat(1, 2)); guard a.d <= 50 else { return nil }
    return Q("A square coil with \(N) turns and sides of \(s)0 cm carries \(I) A in a uniform 0.\(b) T field. \(plane ? "The flat face of the coil \(th == 90 ? "lies along the field, at a 0° angle to it" : "is tilted at a 60° angle to the field")." : "The line perpendicular to the coil's face makes a \(th)° angle with the field.") Find the torque on the coil, in N·m.", a,
             "What would the torque be if the coil already faced straight along the field?",
             [plane ? "θ is measured from the perpendicular, so θ = 90° − \(90 - th)° = \(th)°" : "τ = NIAB sin θ, with θ = \(th)°", "A = (0.\(s) m)² = \(Rat(s * s, 100).s) m²", "sin \(th)° = \(th == 90 ? "1" : "1/2")", "τ = NIAB sin θ = \(a.s) N·m"]) }

let t_p4_rctau: ProblemTemplate = T("p4.rctau", "Circuits", "RC sets the clock",
  "Current depends on the charge that's left, so the capacitor loses the same fraction in every stretch of time. In each time RC, it drops by a factor of e.") { g in
    let R = g.i(1, 60), c = g.i(1, 60), k = g.i(1, 5); guard R * c * k <= 2500 else { return nil }
    return Q("A \(c) μF capacitor is charged up, then discharged through a \(R) kΩ resistor. How long until its voltage is 1/\(k == 1 ? "e" : "e" + sup(k)) of what it started at, in milliseconds?", R * c * k,
             "What number with units of time can you make from R and C?",
             ["V = V₀e^(−t/RC)", "RC = \(R) kΩ · \(c) μF = \(R * c) ms", "t = \(k == 1 ? "" : "\(k)")RC = \(R * c * k) ms"]) }

let t_p4_rltau: ProblemTemplate = T("p4.rltau", "Circuits", "An inductor makes current take its time",
  "Changing the current costs voltage, L dI/dt. As the current climbs, the resistor takes more of the battery's voltage and less is left to keep it climbing.") { g in
    let R = g.i(1, 40), L = g.i(1, 600), V = R * g.i(1, 12), w = g.i(0, 1)
    if w == 0 { let t = Rat(L, R); guard t.d <= 6 else { return nil }
        return Q("A \(V) V battery is connected to a \(R) Ω resistor in series with a \(L) mH inductor. What is the circuit's time constant, in milliseconds?", t, "Would a bigger R make the current settle sooner or later?", ["τ = L/R", "= \(L)/\(R) = \(t.s) ms"]) }
    let i = g.i(1, V / R); let a = Rat((V - i * R) * 1000, L); guard a.d <= 4, i * R < V else { return nil }
    return Q("A \(V) V battery is connected to a \(R) Ω resistor in series with a \(L) mH inductor. How fast is the current growing at the moment it reaches \(i) A, in A/s?", a, "How much of the battery's voltage is the resistor using right then?", ["\(V) = \(i)·\(R) + L dI/dt", "L dI/dt = \(V - i * R) V", "dI/dt = \(V - i * R)/0.\(String(repeating: "0", count: max(0, 3 - String(L).count)))\(L) = \(a.s) A/s"]) }

let t_p4_wirepair: ProblemTemplate = T("p4.wirepair", "Magnetism", "Each wire sits in the other one's field",
  "One wire makes B ∝ I₁/d, and the other feels F = I₂LB. So the force goes as the product of the currents over the distance.") { g in
    let F = g.i(1, 120), a = g.i(1, 6), b = g.i(1, 6), c = g.i(2, 6); let r = Rat(F * a * b, c); guard r.d <= 6, a * b > 1 else { return nil }
    func times(_ n: Int) -> String { n == 1 ? "kept the same" : "multiplied by \(n)" }
    return Q("Two long parallel wires pull on each other with \(F) mN of force. The current in the first is \(times(a)), the current in the second is \(times(b)), and the distance between them is multiplied by \(c). What is the force now, in mN?", r,
             "How does the field of one wire depend on its current and on distance?", ["F ∝ I₁I₂/d", "Factor: \(a)·\(b)/\(c)", "F = \(r.s) mN"]) }

private let t_p4_floatwire: ProblemTemplate = T("p4.floatwire", "Magnetism", "A field can hold a wire up",
  "The push on a wire is F = BIL, at right angles to both the wire and the field. Aim it upward and it can match the weight.") { g in
    let mg = g.i(1, 60), L = g.i(1, 5), b = g.i(1, 9), k = g.i(0, 1); let i = Rat(mg * 100, 1000) / (Rat(b, 10) * Rat(L, 10) * Rat(10)); guard i.d <= 6 else { return nil }
    let a = k == 0 ? i : i * Rat(2)
    return Q("A straight wire \(L) m long with a mass of \(mg)0 g lies horizontally in a horizontal 0.\(b) T field at right angles to it. What current \(k == 0 ? "makes it float" : "makes it accelerate upward at 10 m/s²"), in amps? (g = 10)", a,
             "Draw the forces on the wire. What must the magnetic one equal?", ["Weight = 0.\(mg < 10 ? "0\(mg)" : "\(mg)") kg · 10 = \(Rat(mg, 10).s) N", k == 0 ? "BIL = mg" : "BIL − mg = ma, so BIL = 2mg", "I = \(a.s) A"]) }

let t_p4_indenergy: ProblemTemplate = T("p4.indenergy", "Faraday's Law", "A current keeps energy in its field",
  "Building up a current means pushing against its own EMF. That work isn't lost: ½LI² is stored, and it all comes back when the current stops.") { g in
    let L = g.i(1, 60), I = g.i(1, 9), k = g.i(2, 6), w = g.i(0, 1)
    if w == 0 { return Q("A \(2 * L) mH inductor carries \(I) A. How much energy is stored in it, in millijoules?", L * I * I, "What's this like for a moving mass, ½mv²?", ["U = ½LI²", "= ½·\(2 * L)·\(I * I) = \(L * I * I) mJ"]) }
    let d = L * I * I * (k * k - 1); guard d <= 2500 else { return nil }
    return Q("The current in a \(2 * L) mH inductor goes from \(I) A up to \(k * I) A. How much more energy does it store than before, in millijoules?", d, "Is it enough to square the change in current?", ["U = ½LI²", "½·\(2 * L)·(\(k * I)² − \(I)²) = \(L)·\(k * k * I * I - I * I)", "= \(d) mJ"]) }

let physicsExpertMoreEM: [ProblemTemplate] = [
    t_p4_sheets, t_p4_arcv, t_p4_rodfield, t_p4_biot, t_p4_looptorque,
    t_p4_floatwire, 
]

// MARK: - Mechanics

private let t_p4_parallel: ProblemTemplate = T("p4.parallel", "Rotation", "Moving the axis away from the center costs Md²",
  "About any axis, an object turns as if its mass were at its center (that's Md²) while also spinning about its own center (that's I_cm).") { g in
    let M = g.i(1, 12), L = 2 * g.i(1, 6), d = g.i(1, 6), k = g.i(0, 1)
    if k == 0 { guard 2 * d <= L else { return nil }; let a = Rat(M * L * L, 12) + Rat(M * d * d)
        return Q("A uniform \(M) kg rod is \(L) m long. Find its moment of inertia about an axis perpendicular to it, \(d) m from its center, in kg·m².", a, "What is it about the center? What does moving the axis add?", ["I_cm = ML²/12 = \(Rat(M * L * L, 12).s)", "I = I_cm + Md² = \(Rat(M * L * L, 12).s) + \(M * d * d) = \(a.s) kg·m²"]) }
    let R = g.i(1, 6), a = Rat(M * R * R, 2) + Rat(M * d * d); guard d <= R else { return nil }
    return Q("A uniform \(M) kg disk has a radius of \(R) m. Find its moment of inertia about an axis perpendicular to its face, \(d) m from its center, in kg·m².", a, "What is it about the center? What does moving the axis add?", ["I_cm = ½MR² = \(Rat(M * R * R, 2).s)", "I = I_cm + Md² = \(Rat(M * R * R, 2).s) + \(M * d * d) = \(a.s) kg·m²"]) }

private let t_p4_orbitE: ProblemTemplate = T("p4.orbitE", "Gravitation", "In a circular orbit, the total energy is minus the kinetic energy",
  "Gravity supplies the circle: GMm/r² = mv²/r, so K = GMm/2r while U = −GMm/r. Add them and you get −K.") { g in
    let K = g.i(1, 400), n = g.i(2, 6), w = g.i(0, 2)
    let a = w == 0 ? Rat(K) : w == 1 ? Rat(-2 * K) : Rat(K) - Rat(K, n); guard a.d <= 6 else { return nil }
    return Q("A satellite in a circular orbit has \(K) MJ of kinetic energy. " + ["How much energy would it take to free it from the planet completely, in MJ?", "What is its gravitational potential energy, in MJ? (Zero is infinitely far away.)", "How much energy would it take to move it to a circular orbit \(n) times as large, in MJ?"][w], a,
             "In a circular orbit, how do kinetic and potential energy compare?", ["K = GMm/2r and U = −GMm/r = −2K", "E = K + U = −\(K) MJ"] + [["It needs E = 0, so add \(K) MJ"], ["U = \(m(-2 * K)) MJ"], ["E ∝ 1/r, so the new E is −\(Rat(K, n).s)", "Difference: \(a.s) MJ"]][w]) }

private let t_p4_escape: ProblemTemplate = T("p4.escape", "Gravitation", "To escape, trade all your kinetic energy for height",
  "½mv² = GMm/R, so v = √(2GM/R). Your own mass drops out, and so does the direction you go.") { g in
    let p = g.i(1, 6), q = g.i(1, 6), s = g.i(1, 6), v = g.i(2, 60); guard p != q else { return nil }
    let M = p * p * s, R = q * q * s, a = Rat(v * p, q); guard a.d <= 6, M <= 150, R <= 150, M > 1 || R > 1 else { return nil }
    return Q("The escape speed from planet A is \(v) km/s. Planet B has \(M == 1 ? "the same mass" : "\(M) times the mass") and \(R == 1 ? "the same radius" : "\(R) times the radius"). What is the escape speed from B, in km/s?", a,
             "Write energy conservation from the surface to infinitely far away.", ["v = √(2GM/R)", "Factor: √(\(M)/\(R)) = \(Rat(p, q).s)", "v = \(a.s) km/s"]) }

private let t_p4_coast: ProblemTemplate = T("p4.coast", "Drag", "If drag grows with speed, the speed fades but never quite hits zero",
  "m dv/dt = −bv says the rate of loss is proportional to what's left. That's exponential decay with a time constant of m/b.") { g in
    let mk = 5 * g.i(4, 30), b = g.i(1, 30), v = g.i(2, 6), k = g.i(1, 4); let t = Rat(mk * k, b); guard t.d <= 6 else { return nil }
    return Q("A \(mk) kg canoe is gliding at \(v) m/s when you stop paddling. The water drags on it with F = −\(co(b, "v")) (SI units). How long until it has slowed to \(v)/\(k == 1 ? "e" : "e" + sup(k)) m/s, in seconds?", t,
             "Write Newton's second law. What function is proportional to its own slope?", ["\(mk) dv/dt = −\(co(b, "v"))", "v = \(v)e^(−\(b)t/\(mk))", "\(b)t/\(mk) = \(k), so t = \(t.s) s"]) }

private let t_p4_clutch: ProblemTemplate = T("p4.clutch", "Rotation", "Spinning things can collide too",
  "Friction between the disks is internal, so angular momentum is kept. Kinetic energy isn't, just like a sticky crash in a straight line.") { g in
    let a = g.i(1, 20), b = g.i(1, 20), w = g.i(2, 60), k = g.i(0, 1); let f = Rat(a * w, a + b); guard f.d <= 6 else { return nil }
    if k == 0 { return Q("A disk with moment of inertia \(a) kg·m² spins at \(w) rad/s. A second disk, not spinning, with moment of inertia \(b) kg·m² is dropped onto it on the same axle, and they end up turning together. How fast, in rad/s?", f, "Is there any outside torque about the axle?", ["\(a)·\(w) = (\(a) + \(b))ω", "ω = \(f.s) rad/s"]) }
    return Q("A disk with moment of inertia \(a) kg·m² spins at \(w) rad/s. A second disk, not spinning, with moment of inertia \(b) kg·m² is dropped onto it on the same axle, and they end up turning together. What fraction of the kinetic energy is lost?", Rat(b, a + b), "Write K as L²/2I. Which of those changes?", ["L stays the same and K = L²/2I", "K′/K = \(a)/\(a + b)", "Lost: \(Rat(b, a + b).s)"]) }

let physicsExpertMoreMechanics: [ProblemTemplate] = [t_p4_parallel, t_p4_orbitE, t_p4_escape, t_p4_coast, t_p4_clutch]

// MARK: - Differential equations

private func ode(_ p: Int, _ q: Int) -> String { "y″" + (p == 0 ? "" : (p > 0 ? " + " : " − ") + co(abs(p), "y′")) + (q == 0 ? "" : (q > 0 ? " + " : " − ") + co(abs(q), "y")) }

private let t_i4_repeated: ProblemTemplate = T("i4.repeated", "Differential Equations", "A repeated root brings an extra x",
  "One root gives only one exponential, and a second-order equation needs two solutions. x·e^(rx) is the other one.") { g in
    let r = g.nz(5), A = g.nz(9), B = g.nz(9); let z = Rat(-A, B)
    return Q("Solve \(ode(-2 * r, r * r)) = 0 with y(0) = \(m(A)) and y′(0) = \(m(A * r + B)). At what x does y equal zero?", z,
             "What's the polynomial in r, and how many different roots does it have?", ["r² \(-2 * r > 0 ? "+" : "−") \(2 * abs(r))r + \(r * r) = 0 has one root, \(m(r)), twice", "y = (\(m(A))\(tail(B).isEmpty ? "" : (B > 0 ? " + " : " − ") + co(abs(B), "x")))e^(\(co(r, "x")))", "Zero when x = \(z.s)"]) }

private let t_i4_complex: ProblemTemplate = T("i4.complex", "Differential Equations", "Imaginary roots mean it swings",
  "Roots a ± bi give e^(ax) times a sine and a cosine of bx. The real part says how fast it dies away, and the imaginary part says how fast it swings.") { g in
    let a = g.i(-6, 6), b = g.i(1, 12), w = g.i(0, 1); guard a != 0 || w == 0 else { return nil }
    return w == 0 ? Q("Solutions of \(ode(-2 * a, a * a + b * b)) = 0 swing back and forth. How many full swings do they make as x goes from 0 to 2π?", b, "What are the roots of the polynomial in r? What does the imaginary part do?", ["r = \(m(a)) ± \(b == 1 ? "" : "\(b)")i", "The solutions contain cos \(co(b, "x")) and sin \(co(b, "x"))", "\(b) full swing\(b == 1 ? "" : "s")"])
                  : Q("Solutions of \(ode(-2 * a, a * a + b * b)) = 0 swing back and forth inside an envelope e^(kx). Find k.", a, "What are the roots of the polynomial in r? What does the real part do?", ["r = \(m(a)) ± \(b == 1 ? "" : "\(b)")i", "The solutions are e^(\(co(a, "x"))) times a swing", "k = \(m(a))"]) }

private let t_i4_undet: ProblemTemplate = T("i4.undet", "Differential Equations", "Guess something shaped like the right-hand side",
  "Differentiating e^(kx) only multiplies it by k. So a multiple of e^(kx) goes in, a multiple of e^(kx) comes out, and you just match the number.") { g in
    let p = g.i(-6, 6), q = g.nz(9), k = g.nz(4), c = g.nz(12); let v = k * k + p * k + q; guard v != 0 else { return nil }
    let K = Rat(c, v)
    return Q("One solution of \(ode(p, q)) = \(co(c, "e^(\(co(k, "x")))")) has the form y = Ke^(\(co(k, "x"))). Find K.", K, "What do y′ and y″ turn into for that guess?", ["y′ = \(co(k, "y")) and y″ = \(k * k == 1 ? "" : "\(k * k)")y", "K(\(k * k)\(tail(p * k))\(tail(q))) = \(m(c))", "K = \(K.s)"]) }

private let t_i4_reson: ProblemTemplate = T("i4.reson", "Differential Equations", "Friction makes the best pushing speed a little slower",
  "The steady swings have size F/√((k − mω²)² + (bω)²). Making the bottom as small as possible lands a bit under the natural frequency, and more friction pulls it lower.") { g in
    let M = g.i(1, 5), b = g.i(1, 12), k = g.i(2, 200), F = g.i(1, 20); let w2 = Rat(k, M) - Rat(b * b, 2 * M * M); guard w2.n > 0, w2.d <= 8 else { return nil }
    return Q("A mass on a spring with friction follows \(co(M, "y″")) + \(co(b, "y′")) + \(co(k, "y")) = \(co(F, "cos(ωt)")). At what value of ω² are the steady swings biggest?", w2, "Which part of the amplitude depends on ω, and is it on the top or the bottom?",
             ["Make (\(k) − \(co(M, "ω²")))² + \(co(b * b, "ω²")) as small as possible", "Let u = ω²: −\(2 * M)(\(k) − \(co(M, "u"))) + \(b * b) = 0", "u = \(w2.s)"]) }

private let t_i4_laplace: ProblemTemplate = T("i4.laplace", "Differential Equations", "Multiplying by e^(at) slides the Laplace transform over by a",
  "∫e^(−st)·e^(at)f(t) dt is the same integral with s − a where s used to be. So one table entry covers every exponential.") { g in
    let c = g.i(1, 12), n = g.i(0, 3), a = g.i(-4, 6), s = g.i(1, 12); guard s > a, a != 0 || n > 0 else { return nil }
    let v = Rat(c * fact(n), ipow(s - a, n + 1)); guard v.d <= 60 else { return nil }
    let f = (c == 1 && (n > 0 || a != 0) ? "" : "\(c)") + pw("t", n) + (a == 0 ? "" : "e^(\(co(a, "t")))")
    return Q("F(s) is the Laplace transform of f(t) = \(f). Find F(\(s)).", v, "What is the transform without the exponential? What does the exponential do to s?", ["tⁿ → n!/sⁿ⁺¹", a == 0 ? "No exponential, so s stays put" : "e^(\(co(a, "t"))) replaces s with s\(tail(-a))", "F(\(s)) = \(c)·\(fact(n))/\(s - a)\(n == 0 ? "" : sup(n + 1)) = \(v.s)"]) }

private let t_i4_system: ProblemTemplate = T("i4.system", "Differential Equations", "Along an eigenvector, two equations act like one",
  "In that direction x and y grow at the same rate λ, so the solution is just e^(λt). In the long run the largest λ wins.") { g in
    let l1 = g.i(-6, 9), l2 = g.i(-6, 9), a = g.i(-6, 9); guard l1 > l2 else { return nil }
    let d = l1 + l2 - a, bc = a * d - l1 * l2; guard bc != 0, abs(bc) <= 40 else { return nil }
    let divs = (1...abs(bc)).filter { bc % $0 == 0 && $0 <= 9 && abs(bc / $0) <= 9 }; guard !divs.isEmpty else { return nil }
    let b = g.pick(divs), c = bc / b
    return Q("Two quantities follow x′ = \(terms([(a, "x"), (b, "y")])) and y′ = \(terms([(c, "x"), (d, "y")])). After a long time, almost every solution behaves like e^(λt). Find λ.", l1, "Write it as a matrix. What do its trace and determinant tell you?", ["Trace = \(m(a + d)), determinant = \(m(a * d - b * c))", "λ² \(-(a + d) >= 0 ? "+" : "−") \(abs(a + d))λ \(l1 * l2 >= 0 ? "+" : "−") \(abs(l1 * l2)) = 0", "λ = \(m(l1)) or \(m(l2)), and the larger one wins"]) }

// MARK: - Vector calculus

private let t_i4_stokes: ProblemTemplate = T("i4.stokes", "Vector Calculus", "The trip around the edge equals the curl through the middle",
  "Every inside edge of a grid is walked twice in opposite directions and cancels. Only the outer edge survives, so the loop integral adds up all the little swirls.") { g in
    let p = g.nz(9), q = g.nz(9), r = g.nz(9), R = g.i(1, 9); let (a, b, c, h) = g.pick([(1, 2, 2, 3), (2, 1, 2, 3), (2, 2, 1, 3), (2, 3, 6, 7), (0, 3, 4, 5), (3, 0, 4, 5)])
    // F = (qz, rx, py) has curl (p, q, r).
    let v = Rat((p * a + q * b + r * c) * R * R, h); guard v.d == 1 else { return nil }
    let n = [a, b, c].map { $0 == 0 ? "0" : "\($0)/\(h)" }.joined(separator: ", ")
    return Q("Let F = ⟨\(co(q, "z")), \(co(r, "x")), \(co(p, "y"))⟩. C is a circle of radius \(R) in a plane whose unit normal is ⟨\(n)⟩, traveled counterclockwise as seen from the tip of the normal. Find ∮F · dr divided by π.", v, "Going around the circle directly looks painful. What does Stokes let you do instead?", ["curl F = ⟨\(m(p)), \(m(q)), \(m(r))⟩, the same everywhere", "curl F · n = \(Rat(p * a + q * b + r * c, h).s)", "Times the area, π·\(R * R), and divided by π: \(v.s)"]) }

private let t_i4_tilt: ProblemTemplate = T("i4.tilt", "Vector Calculus", "Tilting a surface stretches its area",
  "A flat patch over a unit square of floor has area √(1 + z_x² + z_y²). A plane tilts the same amount everywhere, so that factor comes right out.") { g in
    let (a, b, h) = g.pick([(2, 2, 3), (4, 8, 9), (8, 4, 9), (6, 18, 19), (18, 6, 19), (8, 8, 0)]); guard h > 0 else { return nil }
    let s = g.i(0, 1) == 0 ? 1 : -1, u = g.i(0, 1) == 0 ? 1 : -1, k = g.nz(9), w = g.i(1, 12), l = g.i(1, 12), tri = g.i(0, 1) == 0
    let A = tri ? Rat(w * l, 2) : Rat(w * l), v = A * Rat(h)
    return Q("Find the area of the part of the plane z = \(terms([(s * a, "x"), (u * b, "y"), (k, "")])) that lies above the \(tri ? "triangle with corners (0, 0), (\(w), 0) and (0, \(l))" : "rectangle 0 ≤ x ≤ \(w), 0 ≤ y ≤ \(l)").", v, "How much bigger is a tilted patch than its shadow?", ["√(1 + \(a * a) + \(b * b)) = \(h)", "Shadow area: \(A.s)", "\(h)·\(A.s) = \(v.s)"]) }

private let t_i4_cyl: ProblemTemplate = T("i4.cyl", "Vector Calculus", "Round region: switch to r, and remember the extra r",
  "A little patch in polar form is dr wide and r dθ long, so farther-out patches are bigger. Leaving out that r is the classic mistake.") { g in
    let R = g.i(1, 6), k = g.i(1, 9), w = g.i(0, 1)
    if w == 0 { let v = Rat(k * ipow(R, 4), 2); return Q("Find the volume between the xy-plane and z = \(co(k, "(x² + y²)")), over the disk x² + y² ≤ \(R * R). Give your answer divided by π.", v, "What does x² + y² become? What does dA become?", ["∫∫ \(k == 1 ? "" : "\(k)")r²·r dr dθ", "= 2π·\(k)·\(R)⁴/4", "Divided by π: \(v.s)"]) }
    let v = Rat(k * ipow(R, 4), 2)
    return Q("Find the volume above the xy-plane and below z = \(k * R * R) − \(co(k, "(x² + y²)")). Give your answer divided by π.", v, "Where does the surface hit the xy-plane? What shape is that?", ["It meets the plane at r = \(R)", "∫∫ (\(k * R * R) − \(k == 1 ? "" : "\(k)")r²) r dr dθ", "Divided by π: \(v.s)"]) }

private let t_i4_sph: ProblemTemplate = T("i4.sph", "Vector Calculus", "Slice a ball into shells",
  "If something depends only on the distance ρ from the center, a thin shell of area 4πρ² all has the same value. Then it's an ordinary integral in ρ.") { g in
    let n = g.i(1, 4), R = g.i(1, 5), k = g.i(1, 9); let v = Rat(4 * k * ipow(R, n + 3), n + 3)
    let f = [1: "√(x² + y² + z²)", 2: "(x² + y² + z²)", 3: "(x² + y² + z²)^(3/2)", 4: "(x² + y² + z²)²"][n]!
    return Q("A solid ball x² + y² + z² ≤ \(R * R) has density \(co(k, f)). Find its total mass divided by π.", v, "What does the density look like in terms of distance from the center?", ["Density = \(k == 1 ? "" : "\(k)")\(pw("ρ", n)), and a shell has volume 4πρ² dρ", "4π·\(k)∫\(pw("ρ", n + 2)) dρ from 0 to \(R)", "Divided by π: 4·\(k)·\(R)\(sup(n + 3))/\(n + 3) = \(v.s)"]) }

let integralsExpertMore: [ProblemTemplate] = [
    t_i4_repeated, t_i4_complex, t_i4_undet, t_i4_reson, t_i4_laplace, t_i4_system,
    t_i4_stokes, t_i4_tilt, t_i4_cyl, t_i4_sph,
]
