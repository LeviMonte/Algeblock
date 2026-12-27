//
//  PhysicsCore.swift — Basic (first course), Intermediate (AP Physics 1/2), Advanced (AP C on-ramp).
//

import Foundation

private let t_p1_fma: ProblemTemplate = T("p1.fma", "Newton's 2nd Law", "Net force, not any single force, sets acceleration",
  "Forces add with direction. Only what's left over after they cancel changes the motion.") { g in
    let mk = g.i(1, 40), a = g.i(1, 15), f = g.i(1, 90)
    return Q("A \(mk) kg sled is pulled forward with \(mk * a + f) N while friction pushes back with \(f) N. Find its acceleration in m/s².", a,
             "How much force is left over once friction takes its share?", ["Net force = \(mk * a + f) − \(f) = \(mk * a) N", "a = F/m = \(mk * a)/\(mk) = \(a) m/s²"]) }

private let t_p1_masscmp: ProblemTemplate = T("p1.masscmp", "Newton's 2nd Law", "More push speeds it up, more mass slows that down",
  "a = F/m. Whatever multiplies the force multiplies the acceleration, and whatever multiplies the mass divides it.") { g in
    let a = g.i(2, 60), k = g.i(2, 9), a2 = g.i(2, 6); let r = Rat(a * a2, k); guard r.d <= 5 else { return nil }
    return Q("A push gives an empty cart an acceleration of \(a) m/s². The loaded cart has \(k) times the mass, and you push \(a2) times as hard. What's its acceleration in m/s²?", r,
             "What does each change do to a = F/m by itself?", ["Force × \(a2), mass × \(k)", "a = \(a)·\(a2)/\(k) = \(r.s) m/s²"]) }

private let t_p1_tension2: ProblemTemplate = T("p1.tension2", "Newton's 2nd Law", "Pick the system that makes the force you want external",
  "The rope only has to accelerate what's behind it. Isolate that piece and the tension is the only force on it.") { g in
    let a = g.i(1, 20), b = g.i(1, 20), c = g.i(1, 9)
    return Q("A \(a) kg cart pulls a \(b) kg cart by a light rope on a frictionless track. The front cart is pulled with \((a + b) * c) N. Find the tension in the rope between the carts, in newtons.", b * c,
             "Which cart does the rope actually have to accelerate?", ["Together: a = \((a + b) * c)/\(a + b) = \(c) m/s²", "Rope pulls only the rear cart: T = \(b)·\(c) = \(b * c) N"]) }

private let t_p1_weight: ProblemTemplate = T("p1.weight", "Newton's 2nd Law", "Mass travels with you, weight doesn't",
  "Mass is how much stuff there is. Weight is how hard the local gravity pulls on it.") { g in
    let mk = g.i(2, 90), gx = g.i(2, 25); guard gx != 10 else { return nil }
    return Q("A robot weighs \(mk * 10) N on Earth (g = 10). It's sent to a planet where g = \(gx) m/s². What does it weigh there, in newtons?", mk * gx,
             "What about the robot stays the same on both planets?", ["Mass = \(mk * 10)/10 = \(mk) kg everywhere", "W = \(mk)·\(gx) = \(mk * gx) N"]) }

private let t_p1_vat: ProblemTemplate = T("p1.vat", "Kinematics", "Acceleration is speed gained every second",
  "a = 5 m/s² literally means five more m/s, every second. Multiplying by time gives the total gained.") { g in
    let v = g.i(0, 30), a = g.nz(9), t = g.i(2, 15); let r = v + a * t; guard r >= 0 else { return nil }
    return Q("A car \(v == 0 ? "at a stop" : "moving at \(v) m/s") \(a > 0 ? "speeds up" : "brakes") at \(abs(a)) m/s² for \(t) s. How fast is it going then, in m/s?", r,
             "How much speed changes in one second? In \(t)?", ["Change: \(abs(a))·\(t) = \(abs(a) * t) m/s", "v = \(v) \(a > 0 ? "+" : "−") \(abs(a) * t) = \(r) m/s"]) }

private let t_p1_dist: ProblemTemplate = T("p1.dist", "Kinematics", "Distance is average speed times time",
  "With steady acceleration the average speed is halfway between start and end. That's where the ½ in ½at² comes from.") { g in
    let v = g.i(0, 30), a = g.i(1, 3), t = g.i(2, 24); guard a * t * t % 2 == 0 else { return nil }
    return Q("A train \(v == 0 ? "starts from rest at a sign" : "passes a sign at \(v) m/s") and speeds up steadily at \(a) m/s². How far past the sign is it after \(t) s, in meters?", v * t + a * t * t / 2,
             "What's its speed at the end? What's its average speed?", ["End speed: \(v + a * t) m/s; average: \(Rat(2 * v + a * t, 2).s) m/s", "d = average × \(t) = \(v * t + a * t * t / 2) m"]) }

private let t_p1_stop: ProblemTemplate = T("p1.stop", "Kinematics", "Double the speed, four times the stopping distance",
  "At double the speed you take twice as long to stop and move twice as fast on average. The two effects multiply.") { g in
    let d = g.i(2, 60), k = g.i(2, 6)
    return Q("A bike needs \(d) m to stop from a certain speed. With the same braking, how many meters does it need from \(k) times that speed?", d * k * k,
             "Going \(k)× faster changes the stopping time and the average speed. How do those combine?", ["v² = 2ad, so d ∝ v²", "\(d)·\(k)² = \(d * k * k) m"]) }

private let t_p1_drop: ProblemTemplate = T("p1.drop", "Kinematics", "Falling distance grows with the square of time",
  "Each second it falls farther than the one before, because it's already moving faster.") { g in
    let t = g.i(1, 9), up = g.i(0, 20); guard 5 * t * t > up else { return nil }
    return Q("A stone is dropped from rest down a shaft and takes \(t) s to hit the bottom. The top of the shaft is \(up) m above the ground. How far below ground level is the bottom, in meters? (g = 10, ignore air)", 5 * t * t - up,
             "How far does it fall in total? Where did it start?", ["Fall = ½(10)(\(t)²) = \(5 * t * t) m", "Below ground: \(5 * t * t) − \(up) = \(m(5 * t * t - up)) m"]) }

private let t_p1_avgspeed: ProblemTemplate = T("p1.avgspeed", "Kinematics", "Average speed is total distance over total time",
  "You spend longer on the slow part, so it counts for more. Averaging the two speeds ignores that.") { g in
    let a = g.i(2, 30), b = g.i(2, 30), t1 = g.i(1, 9), t2 = g.i(1, 9); let r = Rat(a * t1 + b * t2, t1 + t2); guard a != b, r.d <= 5 else { return nil }
    return Q("A runner covers \(a * t1) m at \(a) m/s, then \(b * t2) m at \(b) m/s. What is the average speed for the whole run, in m/s?", r,
             "How long did each part take?", ["Times: \(t1) s and \(t2) s", "Total: \(a * t1 + b * t2) m in \(t1 + t2) s", "\(r.s) m/s"]) }

private let t_p1_ke: ProblemTemplate = T("p1.ke", "Work", "Kinetic energy grows with v squared",
  "Speed counts twice: a faster object is harder to stop and covers more ground while you're stopping it.") { g in
    let mk = 2 * g.i(1, 20), v = g.i(2, 14); let e = mk / 2 * v * v; guard e <= 2500 else { return nil }
    return Q("How much work does it take to get a \(mk) kg cart from rest to \(v) m/s on a frictionless track, in joules?", e,
             "Where does all of the work end up?", ["W = ½mv²", "= ½·\(mk)·\(v * v) = \(e) J"]) }

private let t_p1_mom: ProblemTemplate = T("p1.mom", "Momentum", "Total momentum stays put when nothing outside pushes",
  "The two carts push each other equally and oppositely for the same time, so whatever momentum one gains the other loses.") { g in
    let a = g.i(1, 15), b = g.i(1, 15), v = g.i(2, 40); let r = Rat(a * v, a + b); guard r.d <= 4 else { return nil }
    return Q("A \(a) kg cart rolling at \(v) m/s bumps into a parked \(b) kg cart and they lock together. How fast do they move, in m/s?", r,
             "What's the total momentum before? What's moving after?", ["Before: \(a)·\(v) = \(a * v)", "After: (\(a) + \(b))v", "v = \(r.s) m/s"]) }

private let t_p1_density: ProblemTemplate = T("p1.density", "Fluids", "Floating depth compares densities",
  "A floating object sinks until the displaced water weighs as much as the whole object. So the submerged fraction is the density ratio.") { g in
    let d = g.i(2, 19), h = g.i(1, 30); let r = Rat(d * 5 * h, 100); guard r.d <= 20 else { return nil }
    return Q("A block \(h) cm tall with density \(d * 50) kg/m³ floats upright in water (1000 kg/m³). How many centimeters of it are underwater?", r,
             "How much water must be pushed aside to hold the block up?", ["Submerged fraction = \(d * 50)/1000 = \(Rat(d, 20).s)", "\(Rat(d, 20).s)·\(h) = \(r.s) cm"]) }

private let t_p1_ohm: ProblemTemplate = T("p1.ohm", "Circuits", "In series the current is shared, the voltage is split",
  "There's only one path, so every resistor carries the same current. Bigger resistors use up more of the voltage.") { g in
    let a = g.i(1, 20), b = g.i(1, 20), i = g.i(1, 9)
    return Q("Resistors of \(a) Ω and \(b) Ω are in series with a \((a + b) * i) V battery. What is the voltage across the \(b) Ω resistor?", b * i,
             "How much current goes through each one?", ["I = \((a + b) * i)/\(a + b) = \(i) A", "V = \(i)·\(b) = \(b * i) V"]) }

private let t_p1_graph: ProblemTemplate = T("p1.graph", "Kinematics", "Area under a velocity graph is distance",
  "Each thin strip is speed × a bit of time, which is a bit of distance. Adding strips gives the area.") { g in
    let v = g.i(2, 30), a = 2 * g.i(1, 6), b = g.i(1, 12), c = 2 * g.i(1, 6)
    let up: Int = v * a / 2, flat: Int = v * b, down: Int = v * c / 2, sum: Int = up + flat + down
    return Q("A velocity–time graph rises in a straight line from 0 to \(v) m/s over \(a) s, stays flat for \(b) s, then falls in a straight line to 0 over \(c) s. How far did the object go, in meters?", sum,
             "What shapes make up the area under this graph?", ["Triangle \(up) + rectangle \(flat) + triangle \(down)", "= \(sum) m"]) }

private let t_p1_power: ProblemTemplate = T("p1.power", "Circuits", "Volts are energy per charge, amps are charge per second",
  "Multiply them and the charge cancels. What's left is energy per second, which is power.") { g in
    let v = g.pick([3, 5, 6, 9, 12, 24, 120]), i = g.i(1, 12), t = g.i(2, 60)
    switch g.i(0, 2) {
    case 0: return Q("A lamp draws \(i) A from a \(v) V supply. How much energy does it use in \(t) s, in joules?", v * i * t, "How much energy does it use every second?", ["P = IV = \(i)·\(v) = \(v * i) W", "E = \(v * i)·\(t) = \(v * i * t) J"])
    case 1: return Q("A charger rated at \(v * i) W runs on \(v) V. How much current does it draw, in amps?", i, "What do volts and amps multiply to?", ["P = IV", "I = \(v * i)/\(v) = \(i) A"])
    default: let r = g.i(1, 30); guard i * i * r <= 2500 else { return nil }
        return Q("A \(r) Ω heater carries \(i) A. How much power does it turn into heat, in watts?", i * i * r, "What voltage is across it?", ["V = IR = \(i)·\(r) = \(i * r) V", "P = IV = \(i)·\(i * r) = \(i * i * r) W"]) }
    }

let physicsBasic: [ProblemTemplate] = [
    t_p1_fma, t_p1_masscmp, t_p1_tension2, t_p1_weight, t_p1_vat, t_p1_dist, t_p1_stop, t_p1_drop,
    t_p1_avgspeed, t_p1_ke, t_p1_mom, t_p1_density, t_p1_ohm, t_p1_power, t_p1_graph,
]

private let t_p2_workfric: ProblemTemplate = T("p2.workfric", "Work", "Whatever friction takes is missing from ½mv²",
  "Energy in minus energy lost to heat equals energy of motion. No need to find the acceleration.") { g in
    let mk = 2 * g.i(1, 6), v = g.i(2, 12), d = g.i(1, 12), f = g.i(1, 20)
    let F = Rat(mk / 2 * v * v, d) + Rat(f); guard F.d == 1 else { return nil }
    return Q("A \(mk) kg crate starts from rest. You push it \(d) m with \(F.s) N while friction pushes back with \(f) N. How fast is it moving then, in m/s?", v,
             "How much of your work survives friction?", ["Net work = (\(F.s) − \(f))·\(d) = \(mk / 2 * v * v) J", "½(\(mk))v² = \(mk / 2 * v * v) → v = \(v) m/s"]) }

private let t_p2_workangle: ProblemTemplate = T("p2.workangle", "Work", "Only the part of the force along the motion does work",
  "A force straight sideways to the motion can't speed it up or slow it down. That's why the normal force does no work here.") { g in
    let F = 2 * g.i(2, 50), d = g.i(1, 25), f = g.i(0, 20)
    return Q("You drag a box \(d) m along a level floor with a \(F) N pull at 60° above horizontal (cos 60° = ½). Friction is \(f) N. Find the net work done on the box, in joules.", F / 2 * d - f * d,
             "How much of your pull points along the floor?", ["Along the floor: \(F)·½ = \(F / 2) N", "Net: (\(F / 2) − \(f))·\(d) = \(m(F / 2 * d - f * d)) J"]) }

private let t_p2_incline: ProblemTemplate = T("p2.incline", "Work", "Height matters, path doesn't",
  "Gravity's work depends only on vertical drop. A steep ramp and a gentle one give the same speed if they're frictionless.") { g in
    let v = g.i(1, 9), v0 = g.i(0, 8), w = v0 * v0 + 20 * v
    guard let e = isqrt(w) else { return nil }
    return Q("A skier \(v0 == 0 ? "starts from rest at the top of a frictionless slope" : "moving at \(v0) m/s reaches the top of a frictionless slope") \(v) m high. How fast is she going at the bottom, in m/s? (g = 10)", e,
             "Does the angle of the slope matter? What about her mass?", ["½v² = ½(\(v0))² + 10·\(v)", "v² = \(v0 * v0) + \(20 * v) = \(w)", "v = \(e) m/s"]) }

private let t_p2_power: ProblemTemplate = T("p2.power", "Work", "Power is force times speed",
  "Work per second = force × distance per second. At a steady climb the motor only fights gravity.") { g in
    let mk = g.i(2, 90), h = g.i(2, 30), t = g.i(2, 30); let p = Rat(mk * 10 * h, t); guard p.d == 1 else { return nil }
    return Q("A winch lifts \(mk) kg through \(h) m in \(t) s at constant speed. Find its power output in watts. (g = 10)", p,
             "How much energy per second does the load gain?", ["W = mgh = \(mk * 10 * h) J", "P = \(mk * 10 * h)/\(t) = \(p.s) W"]) }

private let t_p2_explode: ProblemTemplate = T("p2.explode", "Momentum", "Total momentum starts at zero and stays there",
  "The pieces must carry equal and opposite momentum. The lighter one has to move faster to match.") { g in
    let a = g.i(1, 20), b = g.i(1, 20), v = g.i(2, 40); let r = Rat(a * v, b); guard r.d <= 6, v <= 12, r.n <= 14 * r.d, a >= 4, b >= 4, a != b else { return nil }
    return Q("Two skaters at rest push off each other. The \(a * 5) kg skater glides away at \(v) m/s. How fast does the \(b * 5) kg skater move, in m/s?", r,
             "What was the total momentum before they pushed?", ["0 = \(a * 5)·\(v) − \(b * 5)·v", "v = \(r.s) m/s"]) }

private let t_p2_impulse: ProblemTemplate = T("p2.impulse", "Momentum", "A bounce takes more impulse than a stop",
  "Direction matters: going from +v to −u is a change of v + u, bigger than just stopping.") { g in
    let mk = g.i(1, 9), v = g.i(2, 40), u = g.i(1, 30), t = g.i(1, 9); guard u < v else { return nil }
    let F = Rat(mk * (v + u), t); guard F.d == 1 else { return nil }
    return Q("A 0.\(mk) kg ball hits a wall at \(v) m/s and bounces straight back at \(u) m/s. It touches the wall for 0.0\(t) s. Find the size of the average force on the ball, in newtons.", F * Rat(10),
             "Is the change in velocity v − u or v + u?", ["Δp = 0.\(mk)·(\(v) + \(u)) = \(Rat(mk * (v + u), 10).s) kg·m/s", "F = Δp ÷ 0.0\(t) = \((F * Rat(10)).s) N"]) }

private let t_p2_keloss: ProblemTemplate = T("p2.keloss", "Momentum", "Momentum survives a sticky crash, kinetic energy doesn't",
  "The fraction of energy kept is m₁/(m₁ + m₂), whatever the speed. The rest goes into bending and heating things.") { g in
    let a = g.i(1, 20), b = g.i(1, 20), v = g.i(2, 60)
    return Q("A \(a) kg lump moving at \(v) m/s sticks to a \(b) kg lump at rest. What fraction of the original kinetic energy is lost?", Rat(b, a + b),
             "Write the kinetic energy before and after. Does v survive in the ratio?", ["v′ = \(a)v/\(a + b)", "KE′/KE = (\(a + b)·(\(a)/\(a + b))²)/\(a) = \(Rat(a, a + b).s)", "Lost: \(Rat(b, a + b).s)"]) }

private let t_p2_circ: ProblemTemplate = T("p2.circ", "Circular Motion", "Turning is accelerating, and it needs an inward force",
  "Velocity changes direction even at constant speed. The force needed grows as v², so taking a curve twice as fast needs four times the grip.") { g in
    let mk = g.i(1, 30), v = g.i(2, 12), r = g.i(1, 60); let F = Rat(mk * v * v, r); guard F.d <= 6, 10 * v * v <= 9 * 10 * r else { return nil }
    return Q("A \(mk) kg crate sits on the floor of a truck. The truck goes around a flat curve of radius \(r) m at \(v) m/s, and the crate doesn't slide. How much friction force acts on the crate, in newtons?", F,
             "Which way does the acceleration point? What supplies it?", ["F = mv²/r toward the center", "= \(mk)·\(v * v)/\(r) = \(F.s) N"]) }

private let t_p2_liftscale: ProblemTemplate = T("p2.liftscale", "Newton's 2nd Law", "A scale reads the push, not the pull of gravity",
  "The floor must hold you up and also accelerate you. Accelerating up means pushing harder than mg.") { g in
    let mk = g.i(20, 100), a = g.nz(6), up = g.i(0, 1) == 0
    return Q("A \(mk) kg person stands on a scale in an elevator that is moving \(up ? "upward" : "downward") and has an acceleration of \(abs(a)) m/s² pointing \(a > 0 ? "up" : "down"). What does the scale read, in newtons? (g = 10)", mk * (10 + a),
             "Does it matter which way the elevator is moving, or only which way it accelerates?", ["N − mg = ma, with a = \(m(a))", "N = \(mk)(10 \(a > 0 ? "+" : "−") \(abs(a))) = \(mk * (10 + a)) N", "The direction of motion is a distraction."]) }

private let t_p2_hlaunch: ProblemTemplate = T("p2.hlaunch", "Kinematics", "Sideways motion and falling don't affect each other",
  "Gravity only pulls down. The time in the air comes from the height alone, and the sideways speed just coasts for that long.") { g in
    let t = g.i(1, 8), v = g.i(2, 60)
    return Q("A ball rolls off a cliff \(5 * t * t) m high at \(v) m/s horizontally. How far from the base does it land, in meters? (g = 10)", v * t,
             "How long would it take to fall if it were just dropped?", ["\(5 * t * t) = 5t² → t = \(t) s", "x = \(v)·\(t) = \(v * t) m"]) }

private let t_p2_spring: ProblemTemplate = T("p2.spring", "Work", "Double the stretch, four times the energy",
  "The force itself grows as you stretch, so energy adds up as ½kx². Force is linear and energy is quadratic.") { g in
    let k = 2 * g.i(1, 9), x = g.i(1, 5), y = g.i(2, 9); guard y > x else { return nil }
    let e = k / 2 * (y * y - x * x)
    return Q("A spring has k = \(k) N/cm. It's already stretched \(x) cm. How much more work does it take to stretch it to \(y) cm, in N·cm?", e,
             "Is stretching from \(x) to \(y) the same work as from 0 to \(y - x)?", ["W = ½k(x₂² − x₁²)", "= \(k / 2)(\(y * y) − \(x * x)) = \(e) N·cm"]) }

private let t_p2_parallel: ProblemTemplate = T("p2.parallel", "Circuits", "Every branch gets the full voltage",
  "Parallel branches connect to the same two points. Adding one opens another path, so the total current goes up.") { g in
    let a = g.i(1, 24), b = g.i(1, 24), v = g.i(2, 60); let r = Rat(v, a) + Rat(v, b); guard r.d <= 4 else { return nil }
    return Q("A \(v) V battery has a \(a) Ω and a \(b) Ω resistor connected to it in parallel. Find the total current from the battery, in amps.", r,
             "What voltage does each resistor feel?", ["\(v)/\(a) = \(Rat(v, a).s) A and \(v)/\(b) = \(Rat(v, b).s) A", "Total: \(r.s) A"]) }

private let t_p2_gscale: ProblemTemplate = T("p2.gscale", "Gravitation", "Gravity: multiply by mass, divide by distance squared",
  "Gravity spreads over a sphere whose area grows as r². Three times farther means one-ninth as strong.") { g in
    let k = g.i(1, 6), c = g.i(2, 12), w = 10 * g.i(1, 30); let r = Rat(w * c, k * k); guard r.d <= 3, r.n <= 2500 else { return nil }
    return Q("An astronaut weighs \(w) N on planet X. Planet Y has \(c) times the mass and \(k == 1 ? "the same radius" : "\(k) times the radius"). What does she weigh on the surface of Y, in newtons?", r,
             "What does each change do to GMm/r² on its own?", ["Mass: ×\(c)", "Radius: ÷\(k)² = ÷\(k * k)", "\(w)·\(c)/\(k * k) = \(r.s) N"]) }

private let t_p2_buoy: ProblemTemplate = T("p2.buoy", "Fluids", "The buoyant force is the weight of the water pushed aside",
  "Water pressure is higher at the bottom than the top. The net push equals the weight of the water that used to be there.") { g in
    let v = g.i(1, 40), d = g.i(2, 12)
    return Q("A solid rock with volume \(v) liters and density \(d) kg/L hangs from a string, fully underwater. Find the tension in the string in newtons. (water: 1 kg/L, g = 10)", v * (d - 1) * 10,
             "Which three forces act on the rock?", ["Weight = \(v)·\(d)·10 = \(v * d * 10) N", "Buoyancy = \(v)·1·10 = \(v * 10) N", "T = \(v * (d - 1) * 10) N"]) }

private let t_p2_standing: ProblemTemplate = T("p2.standing", "Waves", "Only waves that fit the boundaries survive",
  "Fixed ends must be still, so the string holds a whole number of half-wavelengths. Everything else cancels itself.") { g in
    let n = g.i(1, 9), L = g.i(1, 12), v = 2 * g.i(5, 150); let f = Rat(n * v, 2 * L); guard f.d == 1, f.n <= 2500 else { return nil }
    return Q("A string \(L) m long is fixed at both ends. Waves travel along it at \(v) m/s. Find the frequency of the standing wave with \(n) loop\(n == 1 ? "" : "s"), in Hz.", f,
             "How many wavelengths fit on the string?", ["\(n) half-wavelength\(n == 1 ? "" : "s"): λ = \(Rat(2 * L, n).s) m", "f = v/λ = \(f.s) Hz"]) }

private let t_p2_friccoef: ProblemTemplate = T("p2.friccoef", "Newton's 2nd Law", "Mass cancels when friction is what stops you",
  "A heavier object has more friction but is harder to slow by exactly the same factor. Stopping distance depends only on v, μ and g.") { g in
    let v = g.i(2, 40), mu = g.i(1, 9), mk = g.i(2, 60); let d = Rat(v * v, 2 * mu); guard d.d <= 4 else { return nil }
    return Q("A \(mk) kg box slides onto a rough floor at \(v) m/s. The coefficient of kinetic friction is 0.\(mu). How far does it slide, in meters? (g = 10)", d,
             "Do you actually need the mass?", ["a = μg = \(mu) m/s²", "d = v²/(2a) = \(v * v)/\(2 * mu) = \(d.s) m"]) }

private let t_p2_coulomb: ProblemTemplate = T("p2.coulomb", "Electric Forces", "Electric force: multiply by each charge, divide by distance squared",
  "It has the same shape as gravity. The push spreads out over a sphere, and a sphere's area grows as r².") { g in
    let F = 2 * g.i(1, 120), a = g.i(1, 6), b = g.i(1, 6), k = g.i(2, 6), far = g.i(0, 1) == 0; guard a * b > 1 else { return nil }
    let r = far ? Rat(F * a * b, k * k) : Rat(F * a * b * k * k); guard r.d <= 4, r.n <= 2500, r != Rat(F) else { return nil }
    func times(_ n: Int) -> String { n == 1 ? "stays the same" : "is multiplied by \(n)" }
    return Q("Two small charged balls push on each other with \(F) mN. The first ball's charge \(times(a)), the second's \(times(b)), and the distance between them is \(far ? "multiplied" : "divided") by \(k). What is the force now, in mN?", r,
             "What does each change do to kq₁q₂/r² on its own?", ["Charges: ×\(a * b)", "Distance: \(far ? "÷" : "×")\(k)² = \(far ? "÷" : "×")\(k * k)", "F = \(r.s) mN"]) }

private let t_p2_qe: ProblemTemplate = T("p2.qe", "Electric Fields", "A field is force per charge",
  "The field is there whether or not anything feels it. Put a charge in and F = qE. Then it's an ordinary Newton's second law problem.") { g in
    let q = g.i(1, 12), E = 100 * g.i(1, 30), mg = g.i(1, 30), t = g.i(1, 9), up = g.i(0, 1) == 0
    // q in μC, m in grams: F = qE·10⁻⁶ N, a = qE·10⁻³/m
    let a = Rat(q * E, 1000 * mg)
    if up { guard a.d <= 4 else { return nil }
        return Q("A \(mg) g bead with a charge of \(q) μC is let go in a uniform electric field of \(E) N/C. Ignore gravity. What is its acceleration, in m/s²?", a, "What force does the field put on it?", ["F = qE = \(q * E) × 10⁻⁶ N", "a = F/m = \(mg == 1 ? "" : "\(Rat(q * E, 1000).s) ÷ \(mg) = ")\(a.s) m/s²"]) }
    let v = a * Rat(t); guard v.d <= 3, a.d <= 4 else { return nil }
    return Q("A \(mg) g bead with a charge of \(q) μC starts from rest in a uniform electric field of \(E) N/C. Ignore gravity. How fast is it moving after \(t) s, in m/s?", v, "What force does the field put on it?", ["a = qE/m = \(mg == 1 ? "" : "\(Rat(q * E, 1000).s) ÷ \(mg) = ")\(a.s) m/s²", "v = at = \(v.s) m/s"]) }

private let t_p2_qvb: ProblemTemplate = T("p2.qvb", "Magnetism", "The magnetic force always points sideways, so all it can do is turn things",
  "Nothing pushes along the path, so the speed can't change. The sideways push qvB is exactly what bends the path into a circle: qvB = mv²/r.") { g in
    if g.i(0, 1) == 0 {
        let r = g.i(1, 60), a = g.i(1, 6), b = g.i(1, 6), c = g.i(1, 4); let v = Rat(r * a, b * c); guard v.d <= 4, a > 1 || b > 1 || c > 1, v != Rat(r) else { return nil }
        func times(_ n: Int, _ s: String) -> String { n == 1 ? "the same \(s)" : "\(n) times the \(s)" }
        return Q("A particle circles in a uniform magnetic field with radius \(r) cm. A second particle with the same mass has \(times(a, "speed")) and \(times(b, "charge")), in a field \(c == 1 ? "just as strong" : "\(c) times as strong"). What is the radius of its circle, in cm?", v,
                 "The magnetic force is what makes it turn. What does that say about r?", ["qvB = mv²/r, so r = mv/(qB)", "r = \(r)·\(a)/(\(b)·\(c)) = \(v.s) cm"]) }
    let v0 = g.i(2, 90), t = g.i(2, 30)
    return Q("A charged particle enters a uniform magnetic field at \(v0) m/s, at a right angle to the field. No other force acts on it. How fast is it moving \(t) s later, in m/s?", v0,
             "How much work does the magnetic force do?", ["The force is always sideways, so it does no work", "Speed stays \(v0) m/s. Only the direction changes."]) }

private let t_p2_mixres: ProblemTemplate = T("p2.mixres", "Circuits", "Shrink the circuit one step at a time",
  "Any group of resistors can be swapped for a single one that draws the same current. Start with the pair deepest inside.") { g in
    let a = g.i(1, 12), b = g.i(1, 30), c = g.i(1, 30), i = g.i(1, 6); let p = Rat(b * c, b + c); guard p.d == 1 else { return nil }
    let V = i * (a + p.n), w = g.i(0, 1) == 0; let ib = Rat(i * c, b + c); guard ib.d <= 4 else { return nil }
    return Q("A \(V) V battery is in series with a \(a) Ω resistor, followed by a \(b) Ω and a \(c) Ω resistor in parallel with each other. Find the current through the \(w ? "\(a) Ω resistor that's in series" : "\(b) Ω resistor in the parallel pair"), in amps.", w ? Rat(i) : ib,
             "What single resistor could replace the parallel pair?", ["Parallel pair: \(b)·\(c)/(\(b) + \(c)) = \(p.s) Ω", "Total: \(a) + \(p.s) = \(a + p.n) Ω", "I = \(V)/\(a + p.n) = \(i) A"] + (w ? [] : ["Pair's voltage: \(i)·\(p.s) = \(i * p.n) V", "\(i * p.n)/\(b) = \(ib.s) A"])) }

private let t_p2_qcap: ProblemTemplate = T("p2.qcap", "Circuits", "Capacitors in parallel add up; in series they get in each other's way",
  "Side by side, each one stores its own charge at the full voltage. In a row, they all hold the same charge and have to split the voltage.") { g in
    let a = g.i(1, 30), b = g.i(1, 30), v = g.i(2, 24), ser = g.i(0, 1) == 0
    let c = ser ? Rat(a * b, a + b) : Rat(a + b), q = c * Rat(v); guard c.d == 1, q.n <= 2500 else { return nil }
    return Q("A \(a) μF and a \(b) μF capacitor are connected in \(ser ? "series" : "parallel") across a \(v) V battery. How much charge does the battery move, in μC?", q,
             "Which do the two share here, the charge or the voltage?", [ser ? "C = \(a)·\(b)/(\(a) + \(b)) = \(c.s) μF" : "C = \(a) + \(b) = \(c.s) μF", "Q = CV = \(c.s)·\(v) = \(q.s) μC"]) }

let physicsIntermediate: [ProblemTemplate] = [
    t_p2_workfric, t_p2_workangle, t_p2_incline, t_p2_power, t_p2_explode, t_p2_impulse, t_p2_keloss,
    t_p2_circ, t_p2_liftscale, t_p2_hlaunch, t_p2_spring, t_p2_parallel, t_p2_gscale, t_p2_buoy,
    t_p2_standing, t_p2_friccoef, t_p2_coulomb, t_p2_qe, t_p2_qvb, t_p2_mixres, t_p2_qcap,
]

private let t_p3_vint: ProblemTemplate = T("p3.vint", "Kinematics (Integral)", "Displacement is the integral of velocity",
  "v dt is a tiny displacement. Adding them all, negative ones included, gives net change in position.") { g in
    let a = 3 * g.nz(4), b = 2 * g.nz(8), c = g.i(-9, 9), t = g.i(1, 5); let r = polyInt([a, b, c], 0, t); guard r.n != 0 else { return nil }
    return Q("A particle has velocity v(t) = \(poly([a, b, c], "t")) m/s. Find its displacement from t = 0 to t = \(t) s, in meters. Include the sign.", r,
             "The velocity keeps changing. How do you add up v·dt?", ["Δx = ∫₀^\(t) (\(poly([a, b, c], "t"))) dt", "= [\(poly([a / 3, b / 2, c, 0], "t"))] from 0 to \(t) = \(r.s) m"]) }

private let t_p3_total: ProblemTemplate = T("p3.total", "Kinematics (Integral)", "Distance counts backtracking, displacement cancels it",
  "Integrate |v|. Find when v = 0, because that's where the object turns around, and treat each leg separately.") { g in
    let k = g.i(1, 6), r = g.i(1, 6), t = g.i(2, 12); guard t > r else { return nil }
    let d = k * r * r + k * (t - r) * (t - r)
    return Q("A particle moves along a line with v(t) = \(poly([2 * k, -2 * k * r], "t")) m/s. Find the total distance it travels from t = 0 to t = \(t) s, in meters.", d,
             "Does it ever turn around? When?", ["v = 0 at t = \(r) s: it reverses", "First leg: \(k * r * r) m backward; second: \(k * (t - r) * (t - r)) m forward", "Total \(d) m"]) }

private let t_p3_aint: ProblemTemplate = T("p3.aint", "Kinematics (Integral)", "Integrate acceleration, then add where you started",
  "The integral of a gives only the change in v. Forgetting the starting value is the most common slip.") { g in
    let a = 2 * g.nz(6), b = g.nz(9), v0 = g.i(-12, 12), t = g.i(1, 8); let r = v0 + a / 2 * t * t + b * t
    return Q("A particle has acceleration a(t) = \(poly([a, b], "t")) m/s² and v(0) = \(m(v0)) m/s. Find v(\(t)) in m/s.", r,
             "What does ∫a dt tell you: the velocity, or how much it changed?", ["Δv = ∫₀^\(t) (\(poly([a, b], "t"))) dt = \(m(r - v0))", "v = \(m(v0)) + (\(m(r - v0))) = \(m(r)) m/s"]) }

private let t_p3_xint: ProblemTemplate = T("p3.xint", "Kinematics (Integral)", "Two integrals, two starting values",
  "Each integration loses a constant. Physics gives them back as v(0) and x(0).") { g in
    let a = 6 * g.nz(3), v0 = g.nz(9), x0 = g.nz(12), t = g.i(1, 5)
    let r = a / 6 * t * t * t + v0 * t + x0
    return Q("A particle has a(t) = \(co(a, "t")) m/s², v(0) = \(m(v0)) m/s and x(0) = \(m(x0)) m. Where is it at t = \(t) s, in meters?", r,
             "How many times must you integrate, and what do you add each time?", ["v(t) = \(poly([a / 2, 0, v0], "t"))", "x(t) = \(poly([a / 6, 0, v0, x0], "t"))", "x(\(t)) = \(m(r)) m"]) }

private let t_p3_vmax: ProblemTemplate = T("p3.vmax", "Kinematics (Integral)", "Velocity peaks when acceleration is zero",
  "While a > 0 the speed is still climbing. The maximum comes at the instant a passes through zero, not when a is largest.") { g in
    let k = g.i(1, 6), T0 = g.i(1, 9); let v = k * T0 * T0
    return Q("A dragster starts from rest with acceleration a(t) = \(2 * k * T0) − \(co(2 * k, "t")) m/s². What is its maximum speed, in m/s?", v,
             "What is true about a at the instant v is largest?", ["a = 0 at t = \(T0) s", "v = \(co(2 * k * T0, "t")) − \(co(k, "t²"))", "v(\(T0)) = \(v) m/s"]) }

private let t_p3_projpeak: ProblemTemplate = T("p3.projpeak", "Projectiles", "At the top, only the vertical velocity is zero",
  "Gravity never touches the horizontal part, so the ball is still moving at the peak. It just isn't rising.") { g in
    let (x, y, h) = g.pick([(3, 4, 5), (4, 3, 5), (5, 12, 13), (12, 5, 13), (8, 15, 17), (15, 8, 17), (7, 24, 25), (24, 7, 25)]), k = g.i(1, 6), w = g.i(0, 3)
    let vx = x * k, vy = y * k
    switch w {
    case 0: return Q("A ball is launched at \(h * k) m/s at an angle with sinθ = \(y)/\(h). How fast is it moving at the very top, in m/s?", vx, "Which part of the velocity does gravity change?", ["Horizontal part: cosθ = \(x)/\(h)", "Speed at top = \(h * k)·\(x)/\(h) = \(vx) m/s"])
    case 1: return Q("A ball is launched at \(h * k) m/s at an angle with sinθ = \(y)/\(h). How high does it rise, in meters? (g = 10)", Rat(vy * vy, 20), "Which part of the velocity carries it up?", ["v_y = \(vy) m/s", "h = v_y²/(2g) = \(Rat(vy * vy, 20).s) m"])
    case 2: return Q("A ball is launched from level ground at \(h * k) m/s with sinθ = \(y)/\(h). How far away does it land, in meters? (g = 10)", Rat(2 * vx * vy, 10), "How long is it in the air? What happens sideways meanwhile?", ["Time in air = 2v_y/g = \(Rat(2 * vy, 10).s) s", "Range = \(vx)·\(Rat(2 * vy, 10).s) = \(Rat(2 * vx * vy, 10).s) m"])
    default: return Q("A ball is launched from level ground at \(h * k) m/s with sinθ = \(y)/\(h). Where, as a second angle, could you aim at the same speed and land in the same spot? Give sin of that angle.", Rat(x, h), "Range depends on the product of the two velocity components. What if you swapped them?", ["R = 2v_x·v_y/g doesn't change if v_x and v_y trade places", "New sin = old cos = \(Rat(x, h).s)"]) } }

private let t_p3_incfric: ProblemTemplate = T("p3.incfric", "Newton's 2nd Law", "Tilt your axes along the slope",
  "Along the slope, gravity's pull is mg sinθ and friction's limit is μmg cosθ. Mass cancels everywhere.") { g in
    let (s, c, h) = g.pick([(3, 4, 5), (4, 3, 5)]), mu = Rat(g.i(1, 6), g.pick([4, 8, 2, 3])), mk = g.i(1, 40), up = g.i(0, 1) == 1
    let base = Rat(10 * s, h), fr = mu * Rat(10 * c, h); let a = up ? base + fr : base - fr; guard a.n > 0, a.d <= 4, mu.n < mu.d * 2 else { return nil }
    return Q("A \(mk) kg block slides \(up ? "up (after a quick shove)" : "down") a ramp with sinθ = \(s)/\(h) and cosθ = \(c)/\(h). The coefficient of kinetic friction is \(mu.s). Find the size of its acceleration in m/s². (g = 10)", a,
             "Friction opposes the sliding. Is it helping gravity or fighting it here?", ["g sinθ = \(base.s), μg cosθ = \(fr.s)", "Sliding \(up ? "up: both point down the slope, so they add" : "down: friction points up the slope, so subtract")", "a = \(a.s) m/s²"]) }

private let t_p3_bank: ProblemTemplate = T("p3.bank", "Circular Motion", "On a banked curve the road itself can turn you",
  "The normal force leans inward. At one speed its horizontal part is exactly enough, so no friction is needed.") { g in
    let (a, b) = g.pick([(3, 4), (1, 2), (1, 5), (4, 5), (5, 12), (1, 4), (2, 5), (1, 10), (9, 10), (3, 5)]), v = g.i(2, 50); let r = Rat(v * v * b, 10 * a); guard r.d <= 2 else { return nil }
    return Q("A curve is banked at an angle with tanθ = \(a)/\(b). Cars going \(v) m/s need no friction at all. Find the radius of the curve in meters. (g = 10)", r,
             "Draw the normal force. Which part of it holds the car up, and which part turns it?", ["N cosθ = mg, N sinθ = mv²/r", "tanθ = v²/(rg)", "r = \(v * v)/(10·\(a)/\(b)) = \(r.s) m"]) }

private let t_p3_pendT: ProblemTemplate = T("p3.pendT", "Circular Motion", "At the bottom, tension has two jobs",
  "It holds the weight up and also supplies the inward force. Since v² comes from the height, the string's length cancels.") { g in
    let mk = g.i(1, 30), (n, d) = g.pick([(1, 2), (3, 5), (4, 5), (0, 1), (1, 4), (1, 5), (9, 10), (7, 10)]), L = g.i(1, 9)
    let T0 = Rat(mk * 10) * (Rat(3) - Rat(2 * n, d)); guard T0.d <= 2 else { return nil }
    return Q("A \(mk) kg pendulum bob on a \(L) m string is released from rest at an angle with cosθ = \(Rat(n, d).s) from vertical. Find the tension at the lowest point, in newtons. (g = 10)", T0,
             "How fast is it going at the bottom? Is the tension equal to the weight there?", ["v² = 2gL(1 − cosθ)", "T − mg = mv²/L = 2mg(1 − \(Rat(n, d).s))", "T = mg(3 − 2cosθ) = \(T0.s) N"]) }

private let t_p3_elastic: ProblemTemplate = T("p3.elastic", "Momentum", "In an elastic collision, relative speed just reverses",
  "Combining momentum and energy gives v₁ − v₂ = −(v₁′ − v₂′). That turns a quadratic problem into two linear equations.") { g in
    let a = g.i(1, 12), b = g.i(1, 12), v = g.i(2, 20), first = g.i(0, 1) == 0
    let r = first ? Rat((a - b) * v, a + b) : Rat(2 * a * v, a + b); guard a != b, r.d <= 4 else { return nil }
    return Q("A \(a) kg puck at +\(v) m/s hits a \(b) kg puck at rest head-on, and the collision is perfectly elastic. Find the \(first ? "\(a) kg" : "\(b) kg") puck's velocity afterward in m/s\(first ? ", with sign" : "").", r,
             "How does the speed at which they separate compare with the speed at which they came together?", ["Momentum: \(a)·\(v) = \(a)v₁ + \(b)v₂", "Elastic: v₂ − v₁ = \(v)", "\(first ? "v₁" : "v₂") = \(r.s) m/s"]) }

private let t_p3_balance: ProblemTemplate = T("p3.balance", "Torque", "Put the pivot where the unknown force acts",
  "Torque can be taken about any point. Choosing the location of a force you don't care about removes it from the equation.") { g in
    let L = g.i(2, 12), M = 2 * g.i(1, 30), p = g.i(1, 60), x = g.i(1, 11); guard x < L else { return nil }
    let f = Rat(M * 10 * L, 2 * L) + Rat(p * 10 * x, L); guard f.d == 1 else { return nil }
    return Q("A uniform \(M) kg plank \(L) m long rests on supports at its two ends. A \(p) kg person stands \(x) m from the left end. Find the upward force from the right support in newtons. (g = 10)", f,
             "Where should you put the pivot so the left support's force drops out?", ["About the left end: F·\(L) = \(M * 10)·\(Rat(L, 2).s) + \(p * 10)·\(x)", "F = \(f.s) N"]) }

private let t_p3_shm: ProblemTemplate = T("p3.shm", "Oscillations", "Maximum speed is amplitude times angular frequency",
  "All the spring energy ½kA² becomes ½mv² at the middle, so v = A√(k/m).") { g in
    let w = g.i(1, 20), mk = g.i(1, 9), A = g.i(1, 30); guard mk * w * w <= 2000 else { return nil }
    return Q("A \(mk) kg block on a spring (k = \(mk * w * w) N/m) is pulled \(A) cm from equilibrium and released. Find its maximum speed in cm/s.", A * w,
             "Where is it moving fastest? Where has the energy gone?", ["ω = √(k/m) = \(w) rad/s", "v = Aω = \(A)·\(w) = \(A * w) cm/s"]) }

private let t_p3_shmpart: ProblemTemplate = T("p3.shmpart", "Oscillations", "Energy tracks position squared",
  "Potential energy is (x/A)² of the total. Halfway out, only a quarter is stored and the block still has most of its speed.") { g in
    let a = g.i(1, 11), b = g.i(2, 12), E = g.i(1, 90); guard a < b else { return nil }; let r = Rat(E) * (Rat(1) - Rat(a * a, b * b)); guard r.d <= 12 else { return nil }
    return Q("A block oscillating on a spring has total energy \(E) J and amplitude \(b) cm. How much kinetic energy does it have \(a) cm from the center, in joules?", r,
             "What fraction of the energy is stored in the spring there?", ["U/E = (\(a)/\(b))² = \(Rat(a * a, b * b).s)", "K = \(E)(1 − \(Rat(a * a, b * b).s)) = \(r.s) J"]) }

private let t_p3_atwoodinc: ProblemTemplate = T("p3.atwoodinc", "Newton's 2nd Law", "Treat the connected blocks as one object",
  "The string's tension is internal, so it cancels. The leftover pull divided by the total mass gives the shared acceleration.") { g in
    let a = g.i(1, 20), b = g.i(1, 20), (s, h) = g.pick([(1, 2), (3, 5), (4, 5)]); let F = Rat(10 * b) - Rat(10 * a * s, h), r = F / Rat(a + b); guard r.n != 0, r.d <= 3 else { return nil }
    return Q("A \(a) kg block on a frictionless ramp with sinθ = \(s)/\(h) is tied over a light pulley to a hanging \(b) kg block. Find the hanging block's acceleration in m/s², taking down as positive. (g = 10)", r,
             "Which two forces fight each other along the string?", ["Hanging weight: \(10 * b) N; ramp pull: \(Rat(10 * a * s, h).s) N", "Net \(F.s) N moves \(a + b) kg", "a = \(r.s) m/s²"]) }

private let t_p3_atwood: ProblemTemplate = T("p3.atwood", "Newton's 2nd Law", "Tension is between the two weights, not equal to either",
  "If T equaled the heavy weight, that block wouldn't accelerate. It must be less than one weight and more than the other.") { g in
    let a = g.i(1, 30), b = g.i(1, 30); let t = Rat(20 * a * b, a + b); guard a > b, t.d <= 3 else { return nil }
    return Q("Blocks of \(a) kg and \(b) kg hang from a string over a light, frictionless pulley. Find the tension in the string, in newtons. (g = 10)", t,
             "Before calculating: must the tension be more or less than \(b * 10) N?", ["a = (\(a) − \(b))·10/\(a + b) = \(Rat(10 * (a - b), a + b).s)", "T = \(b)(10 + a) = \(t.s) N"]) }

private let t_p3_springfric: ProblemTemplate = T("p3.springfric", "Energy", "Friction's work depends on the full path length",
  "Friction isn't conservative, so distance slid matters, not displacement. It drains energy every meter in either direction.") { g in
    let k = 2 * g.i(1, 60), x = g.i(1, 6), f = g.i(1, 60); let d = Rat(k / 2 * x * x, f); guard d.d <= 4, d.n > x * d.d else { return nil }
    return Q("A spring with k = \(k) N/m is compressed \(x) m and launches a block along a rough floor. Friction is \(f) N the whole way. How far from the release point does the block stop, in meters?", d,
             "Where has all the spring's energy gone when the block is at rest?", ["½(\(k))(\(x)²) = \(k / 2 * x * x) J", "\(f)·d = \(k / 2 * x * x)", "d = \(d.s) m"]) }

private let t_p3_powert: ProblemTemplate = T("p3.powert", "Energy", "Instantaneous power is force times velocity right now",
  "Average power uses total work and total time. Instantaneous power depends on how fast the object moves at that moment, so it grows even when the force is constant.") { g in
    let mk = g.i(1, 12), a = g.i(1, 6), b = g.i(0, 9), t = g.i(1, 6); let v = a * t * t + b * t, F = mk * (2 * a * t + b); guard F * v <= 2500 else { return nil }
    return Q("A \(mk) kg cart moves with v(t) = \(poly([a, b, 0], "t")) m/s. How much power is the net force delivering at t = \(t) s, in watts?", F * v,
             "You need force and velocity at the same instant. How do you get force from v(t)?", ["a(\(t)) = \(2 * a * t + b) m/s² → F = \(F) N", "v(\(t)) = \(v) m/s", "P = Fv = \(F * v) W"]) }

private let t_p3_scale: ProblemTemplate = T("p3.scale", "Reasoning", "Track each factor separately",
  "Write the formula, then ask what each change multiplies it by. You never need the actual numbers.") { g in
    let a = g.i(2, 6), b = g.i(2, 6), (t, n, d, f): (String, Int, Int, String) = g.pick([
        ("the kinetic energy of an object if its mass is multiplied by \(a) and its speed by \(b)", a * b * b, 1, "½mv²"),
        ("the centripetal force if the speed is multiplied by \(a) and the radius by \(b)", a * a, b, "mv²/r"),
        ("the gravitational force between two objects if one mass is multiplied by \(a) and the distance by \(b)", a, b * b, "GMm/r²"),
        ("the stopping distance of a car if its speed is multiplied by \(a) and the friction force by \(b)", a * a, b, "mv²/(2f)"),
        ("the energy in a spring if k is multiplied by \(a) and the stretch by \(b)", a * b * b, 1, "½kx²"),
        ("the period of a mass on a spring if the mass is multiplied by \(a * a) and k by \(b * b)", a, b, "2π√(m/k)"),
        ("the range of a projectile if its launch speed is multiplied by \(a) and gravity by \(b)", a * a, b, "v² sin(2θ)/g"),
        ("the power dissipated in a resistor if the voltage is multiplied by \(a) and the resistance by \(b)", a * a, b, "V²/R")])
    return Q("By what factor does this change: \(t)?", Rat(n, d), "Which variables are squared, and which are in the denominator?", ["Formula: \(f)", "Factor = \(Rat(n, d).s)"]) }

private let t_p3_fbdtrap: ProblemTemplate = T("p3.fbdtrap", "Reasoning", "List only forces that something actually exerts",
  "Every real force has a source you can name. ‘Force of motion’ and ‘centripetal force’ aren't extra pushes: one doesn't exist, and the other is just a name for the net inward force.") { g in
    let v = g.i(2, 30), (t, r, w1, w2, w3): (String, String, String, String, String) = g.pick([
        ("A hockey puck slides at a constant \(v) m/s across frictionless ice. Which forces act on it?", "Gravity and the normal force", "Gravity, the normal force and a forward force", "Only a forward force", "Gravity, the normal force and friction"),
        ("A ball thrown upward at \(v) m/s is halfway up. Ignoring air, which forces act on it?", "Only gravity", "Gravity and the force of the throw", "Only the force of the throw", "No forces until it stops"),
        ("A ball thrown upward at \(v) m/s is at its highest point. Ignoring air, what is its acceleration?", "10 m/s² downward", "Zero", "10 m/s² upward", "It depends on \(v) m/s"),
        ("A car goes around a flat curve at a steady \(v) m/s. What pushes it toward the center?", "Static friction from the road", "The engine", "Its own inertia", "A centripetal force in addition to friction"),
        ("A truck going \(v) m/s hits a parked bicycle. Which one feels the larger force during the hit?", "Both feel the same size force", "The bicycle", "The truck", "Whichever is moving")])
    return C(t, [r, w1, w2, w3], "For each force you name: what object is exerting it?", ["Name the source of every force", "Answer: \(r)"]) }

private let t_p3_cmmove: ProblemTemplate = T("p3.cmmove", "Center of Mass", "With no outside push, the center of mass stays put",
  "The person and boat push each other. Those internal forces can rearrange the pieces but can't move the average position.") { g in
    let a = g.i(2, 20), b = g.i(2, 60), L = g.i(2, 12); let r = Rat(a * L, a + b); guard r.d <= 5 else { return nil }
    return Q("A \(a * 5) kg person stands at one end of a \(b * 5) kg boat \(L) m long, at rest on still water. They walk to the other end. How far does the boat move, in meters? (Ignore water resistance.)", r,
             "What can't move if nothing outside pushes sideways?", ["Center of mass fixed: \(a * 5)(\(L) − d) = \(b * 5)d", "d = \(a * 5)·\(L)/\(5 * (a + b)) = \(r.s) m"]) }

private let t_p3_reverse: ProblemTemplate = T("p3.reverse", "Reasoning", "Use the whole flight's displacement, not up and down separately",
  "If you can predict the outcome from the cause, you can solve for the cause from the outcome. Same equation, different unknown.") { g in
    let t = g.i(2, 9), h = g.i(1, 60); let v = Rat(5 * t * t - h, t); guard v.d <= 2, v.n > 0 else { return nil }
    return Q("A stone is thrown straight up from a cliff \(h) m above the water and splashes down \(t) s later. How fast was it thrown, in m/s? (g = 10)", v,
             "Treat the whole flight as one motion. What's its final height, measured from the cliff top?", ["−\(h) = v(\(t)) − 5(\(t)²)", "v = (\(5 * t * t) − \(h))/\(t) = \(v.s) m/s"]) }

/// The second line is the way into E&M: one idea each, before Expert mixes them.
let physicsAdvanced: [ProblemTemplate] = [
    t_p4_linecharge, t_p4_shell, t_p4_pcharge, t_p4_rctau, t_p4_rltau, t_p4_wirepair, t_p4_indenergy,
    t_p3_vint, t_p3_total, t_p3_aint, t_p3_xint, t_p3_vmax, t_p3_projpeak, t_p3_incfric, t_p3_bank,
    t_p3_pendT, t_p3_elastic, t_p3_balance, t_p3_shm, t_p3_shmpart, t_p3_atwoodinc, t_p3_atwood,
    t_p3_springfric, t_p3_powert, t_p3_scale, t_p3_fbdtrap, t_p3_cmmove, t_p3_reverse,
]
