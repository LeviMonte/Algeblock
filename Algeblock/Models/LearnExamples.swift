//
//  LearnExamples.swift
//  Algeblock
//
//  Which checked problem Learn works out for each kind. Picked by
//  Tools/ProblemBank/pick_examples.py for numbers that don't get in the way:
//  few ones or zeros hiding a step, and an answer that isn't already in the
//  question. These are held back from the bank, so none of them is ever asked.
//

enum LearnExamples {
    static let seeds: [String: Int] = [
        "a1.ages": 99, "a1.both": 373, "a1.consec": 837, "a1.dist": 43, "a1.frac": 35, "a1.ineq": 201,
        "a1.lin": 107, "a1.pattern": 530, "a1.rate": 370, "a1.scale": 984, "a1.think": 753, "a2.absv": 911,
        "a2.disc": 88, "a2.factor": 223, "a2.factor2": 483, "a2.nosol": 76, "a2.quadform": 529, "a2.remainder": 372,
        "a2.stream": 312, "a2.sys": 72, "a2.sysexpr": 160, "a2.vieta": 120, "a3.circle": 89, "a3.compose": 87,
        "a3.expeq": 7, "a3.expquad": 100, "a3.growth": 1153, "a3.inverse": 6745, "a3.logdef": 142, "a3.logexpand": 7,
        "a3.logsolve": 9, "a3.minsum": 38, "a3.ratsimp": 38, "a3.square": 57, "a4.amgm": 3637, "a4.arith": 308,
        "a4.binom": 430, "a4.complex": 61, "a4.count": 73, "a4.divs": 10, "a4.funceq": 264, "a4.geo": 552,
        "a4.geofind": 872, "a4.mod": 5, "a4.polyroots": 18, "a4.recur": 156, "a4.tele": 216, "d1.approx": 91,
        "d1.avg": 1392, "d1.flat": 376, "d1.lim0": 40, "d1.limdef": 348, "d1.poly": 31, "d1.power": 11,
        "d1.recip": 41, "d1.root": 448, "d1.sign": 6, "d1.tangent": 211, "d1.unknown": 7, "d2.chain": 0,
        "d2.chainq": 950, "d2.chainroot": 75, "d2.compose": 59, "d2.motion": 1392, "d2.prodtable": 434, "d2.product": 78,
        "d2.quadq": 58, "d2.quot": 688, "d2.quottable": 86, "d3.closed": 2637, "d3.expd": 78, "d3.inflect": 7,
        "d3.lhop": 213, "d3.logd": 1230, "d3.mvt": 289, "d3.optbox": 11, "d3.related": 45, "d3.relcone": 237,
        "d3.second": 798, "d3.tan": 831, "d3.trig": 2, "d3.trigprod": 12, "d4.chainmv": 483, "d4.direct": 742,
        "d4.ftc": 453, "d4.ftc2": 91, "d4.implcub": 256, "d4.implicit": 489, "d4.invfn": 301, "d4.invtrig": 582,
        "d4.lagrange": 359, "d4.param": 151, "d4.param2": 42, "d4.partial": 85, "d4.saddle": 717, "d4.steep": 367,
        "d4.taylor": 399, "i1.absv": 10, "i1.combine": 3, "i1.const": 352, "i1.findk": 338, "i1.geom": 136,
        "i1.graph": 782, "i1.net": 1460, "i1.power": 2, "i1.recip": 580, "i1.riemann": 2117, "i1.root": 106,
        "i1.sum": 37, "i1.trig": 1587, "i2.acc": 35, "i2.avg": 44, "i2.between": 978, "i2.exp": 43,
        "i2.expsum": 395, "i2.linsub": 2834, "i2.log": 118, "i2.sym": 500, "i2.trap": 1286, "i2.trigsub": 126,
        "i2.xsub": 480, "i3.arclen": 111, "i3.cross": 135, "i3.disk": 91, "i3.floor": 0, "i3.improper": 7,
        "i3.inverse": 212, "i3.king": 26, "i3.rootsub": 373, "i3.shell": 8, "i3.sinsq": 141, "i3.spot": 85,
        "i3.trigsub": 254, "i3.usub": 6, "i3.washer": 109, "i4.charode": 189, "i4.complex": 205, "i4.conserv": 47,
        "i4.cyl": 13, "i4.dblrect": 28, "i4.dbltri": 253, "i4.divergence": 123, "i4.euler": 243, "i4.gamma": 338,
        "i4.greens": 12, "i4.ibpexp": 31, "i4.ibplog": 555, "i4.ibptable": 371, "i4.ibptrig": 226, "i4.jacobian": 170,
        "i4.laplace": 111, "i4.linode": 478, "i4.logistic": 60, "i4.mixing": 552, "i4.pfcoef": 301, "i4.pflog": 131,
        "i4.polar": 40, "i4.radius": 17, "i4.repeated": 162, "i4.reson": 59, "i4.sepode": 232, "i4.series": 699,
        "i4.sph": 62, "i4.stokes": 15, "i4.surface": 37, "i4.swap": 108, "i4.system": 158, "i4.tilt": 104,
        "i4.triple": 21, "i4.undet": 222, "p1.avgspeed": 342, "p1.density": 75, "p1.dist": 424, "p1.drop": 2,
        "p1.fma": 228, "p1.graph": 102, "p1.ke": 100, "p1.masscmp": 129, "p1.mom": 201, "p1.ohm": 307,
        "p1.power": 59, "p1.stop": 0, "p1.tension2": 224, "p1.vat": 20, "p1.weight": 90, "p2.buoy": 101,
        "p2.circ": 478, "p2.coulomb": 769, "p2.explode": 50, "p2.friccoef": 881, "p2.gscale": 64, "p2.hlaunch": 98,
        "p2.impulse": 1272, "p2.incline": 28, "p2.keloss": 289, "p2.liftscale": 5, "p2.mixres": 4478, "p2.parallel": 2996,
        "p2.power": 736, "p2.qcap": 966, "p2.qe": 2948, "p2.qvb": 646, "p2.spring": 295, "p2.standing": 550,
        "p2.workangle": 5, "p2.workfric": 649, "p3.aint": 230, "p3.atwood": 1450, "p3.atwoodinc": 467, "p3.balance": 373,
        "p3.bank": 156, "p3.cmmove": 12, "p3.elastic": 451, "p3.fbdtrap": 36, "p3.incfric": 213, "p3.pendT": 82,
        "p3.powert": 352, "p3.projpeak": 97, "p3.reverse": 85, "p3.scale": 10, "p3.shm": 256, "p3.shmpart": 102,
        "p3.springfric": 1272, "p3.total": 121, "p3.vint": 19, "p3.vmax": 12, "p3.xint": 37, "p4.ampwire": 200,
        "p4.arcv": 10, "p4.atwood": 33, "p4.biot": 0, "p4.bt": 175, "p4.capshare": 555, "p4.carousel": 1959,
        "p4.clutch": 138, "p4.cmrod": 57, "p4.coast": 43, "p4.cyclo": 62, "p4.dielectric": 162, "p4.dim": 6,
        "p4.dragdist": 17, "p4.ellipse": 49, "p4.escape": 173, "p4.falloop": 338, "p4.floatwire": 332, "p4.flux": 28,
        "p4.imp": 144, "p4.indenergy": 12, "p4.insphere": 310, "p4.irod": 269, "p4.kepler": 23, "p4.lc": 1312,
        "p4.lenz": 1, "p4.limit": 48, "p4.linecharge": 237, "p4.loop": 55, "p4.looptorque": 67, "p4.orbitE": 102,
        "p4.parallel": 105, "p4.pcharge": 9, "p4.physpend": 12, "p4.qflow": 348, "p4.race": 3, "p4.rails": 71,
        "p4.rcheat": 6, "p4.rcstart": 262, "p4.rctau": 224, "p4.rhor": 136, "p4.rl": 397, "p4.rltau": 985,
        "p4.rocket": 786, "p4.rodfield": 232, "p4.rodstick": 17, "p4.roll": 60, "p4.rollslick": 17, "p4.sheets": 144,
        "p4.shell": 49, "p4.smallosc": 21, "p4.solscale": 125, "p4.spool": 58, "p4.spotE": 71, "p4.springcatch": 30,
        "p4.stack": 19, "p4.stacktop": 140, "p4.terminal": 92, "p4.torquet": 122, "p4.twoloop": 1094, "p4.uequil": 271,
        "p4.uforce": 123, "p4.vgrad": 78, "p4.wirepair": 319, "p4.wirezero": 204, "p4.workx": 1031, "s1.angles": 19,
        "s1.area": 17, "s1.mean": 311, "s1.meanrem": 486, "s1.median": 262, "s1.model": 99, "s1.pct": 12,
        "s1.pctchg": 10, "s1.pctof": 178, "s1.pyth": 337, "s1.ratio": 650, "s1.table": 740, "s2.circle": 203,
        "s2.func": 834, "s2.interp": 10, "s2.meaning": 8, "s2.par": 395, "s2.perp": 7, "s2.prob": 773,
        "s2.shift": 153, "s2.slope": 88, "s2.sysword": 263, "s2.units": 12, "s2.vertex": 196, "s3.equiv": 77,
        "s3.expgiven": 108, "s3.expo": 59, "s3.form": 21, "s3.fracexp": 185, "s3.growth": 26, "s3.lintable": 108,
        "s3.quadline": 581, "s3.sddesign": 78, "s3.simtri": 2557, "s3.trig": 154, "s3.wavg": 55, "s4.absfn": 178,
        "s4.areavol": 2234, "s4.circeq": 85, "s4.compose": 156, "s4.expmodel": 664, "s4.identity": 191, "s4.inscribed": 112,
        "s4.margin": 5443, "s4.nonlinsys": 629, "s4.nosol": 101, "s4.param": 189, "s4.pctmix": 649, "s4.pctrev": 2,
        "s4.radian": 11, "s4.recip": 186, "s4.roundtrip": 2834, "s4.sample": 101, "s4.sumsol": 23, "s4.touch": 214,
        "s4.volume": 529,
    ]
}
