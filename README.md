<img src="Algeblock/Assets.xcassets/AppIcon.appiconset/MathLogo.png" width="96" alt="Algeblock icon">

# Algeblock

An iPhone app that locks the apps you pick until you solve a math problem.

You choose what to block. When you open one of those apps, you get a problem instead. Solve it and you earn a few minutes, and then it asks whether you still want them. The goal is less screen time and better math, so the daily limit shrinks over time and the problems get harder.

## How it works

1. Pick apps, categories or websites to block.
2. Open one and the block screen comes up. Tap **Solve a problem**, then the notification.
3. Solve it and decide whether to unlock.
4. When your minutes run out, everything locks again, even if Algeblock is closed.

You set a daily limit and a goal, and the limit moves toward the goal a little each week. Single apps can have their own limits. The first couple of weeks are easy on purpose: problems pay more and mistakes are quick to undo. After that it gets stricter in small steps, and you can turn a step down.

Some days you need your phone, so there are a few ways around the lock:

- **Quick reply** opens your apps for two minutes to answer someone.
- **Study** locks everything while you work and opens it all on breaks.
- **Gym** opens up to three apps you chose.
- **Meal** keeps everything shut.

## The math

There are 200,000 problems across algebra, SAT math, derivatives, integrals and physics. They run from one-step equations to AP Physics C, multivariable calculus and differential equations, and none of them need a calculator. You won't see the same one twice.

The app doesn't say which method a problem needs. You work that out, and afterward it shows you why the method fits. Problems you miss come back later with different numbers. If you're stuck on a topic, the Learn tab has worked examples for all 349 kinds of problem.

## Building it

You need Xcode 26 and an iPhone on iOS 26. Open `Algeblock.xcodeproj` and set your own team and bundle ID. Blocking only works on a real device, because the simulator doesn't have Screen Time. To distribute it, you also have to request the Family Controls entitlement from Apple.

| Folder | What's in it |
|---|---|
| `Algeblock` | The app |
| `Algeblock/Problems` | Templates that generate the problems |
| `ShieldConfigExtension` | Draws the block screen |
| `ShieldActionExtension` | Handles its buttons |
| `DeviceActivityMonitorExtension` | Locks everything when time runs out |
| `Tools/ProblemBank` | Rebuilds the problem bank and checks every answer |

Two things to know before changing the blocking code. iOS never tells the app which apps you picked, it only hands over anonymous tokens. And the timer that locks things again can fire early, or not at all if the phone was off, so `LockRules.swift` and the monitor extension check the saved session and keep backups.

The answer checker in `Tools/ProblemBank` reads each problem's text and solves it a second way, usually numerically, instead of trusting the template that wrote it.

## Help and privacy

- [Get help or report a bug](SUPPORT.md)
- [Privacy policy](PRIVACY.md): nothing leaves your phone

This code is here to read and learn from. If you'd like to use some of it, email me first.

Levi Monte, levimonte18@gmail.com
