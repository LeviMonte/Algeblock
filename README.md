# Algeblock

**Solve first. Then decide if you still want your phone.**

Algeblock blocks the apps you pick, using Apple's Screen Time. To open one, you solve a math or physics problem. The point isn't to earn as much time as you can. It's to need less of it every week, and to get better at the math on the way.

## What it does

**Less screen time**
- Pick how many minutes a day you want now, and the goal you want to reach. It gets there a little each week.
- Give any app its own minutes and its own goal.
- After you solve one, it asks what you need your phone for. "Just bored" is an option.
- It starts easy and gets a step stricter after every ten days or so of real use, as far as Firm: problems pay less, there are fewer quick replies, and unblocking takes longer (an hour at first). The app tells you when it happens and you can say no. Full strictness only happens if you pick it. The daily limit is never part of it, and raising it always takes a day.
- Block websites by name, so Safari isn't the way around.
- Making anything stricter is instant.
- Overtime: once your time is used up, your hardest level can still earn a little. First try only, a quarter of the usual time, 10 minutes a day at most.
- Quick replies: two minutes to answer someone, three to six times a day, no problem needed. They count toward the limit.
- Gym mode opens the few apps you picked, without using your minutes. You can change them mid-workout. Meal mode keeps everything shut.
- Study mode runs work rounds and breaks (15/5, 25/5 or 50/10). Everything's locked while you work and open on the break.
- Music, maps and anything else you choose can stay open all the time.

**Better at math**
- 200,000 problems of 349 kinds: algebra, SAT math, derivatives, integrals and physics, up to AP Physics C, multivariable calculus and differential equations. All of them can be done without a calculator.
- A Learn page for every kind of problem in the bank, 152 pages in all, with a worked example for each kind. A test fails if any kind is left out.
- You never get the same problem twice.
- It doesn't tell you which method to use. After you solve it, you'll see what made it work.
- Kinds you miss come back later with different numbers.
- Four levels per subject. Work your way up, or get two in a row right to test in.

## How blocking works

1. Pick apps, categories or websites to block.
2. Open one and you'll see the block screen. Tap **Solve a problem**, then the notification.
3. Solve it, then choose whether to unlock.
4. When the time's up, iOS locks everything again, even if Algeblock isn't open. If the phone was off when that happened, it locks once it's back on.

Algeblock never learns which apps you picked. iOS only gives it anonymous tokens. See [PRIVACY.md](PRIVACY.md).

## For developers

Open `Algeblock.xcodeproj` in Xcode 26 or later. The deployment target is iOS 26. Family Controls needs Apple's approval for distribution.

Problems come from templates in `Algeblock/Problems`. `ProblemBank.bin` holds the list of seeds that were checked, 10,000 for each subject and level. If you edit a template, run the tools in `Tools/ProblemBank` to rebuild and re-check it.

## Contact

Found a wrong answer or a bug? Email Levimonte18@gmail.com or open an issue here.
