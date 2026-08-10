# Algeblock 1.3 — Release Checklist

Update over the live listing. Bundle ID `com.Monte.Integate`, team `6Z23ZPW362`,
version **1.3**, build **4**.

The app is named **Algeblock** everywhere a user can see it — home screen, App
Store, every screen inside the app. Only the three invisible identifiers stayed
as they were:

| | Value | Why unchanged |
|---|---|---|
| Bundle ID | `com.Monte.Integate` | Family Controls (Distribution) is **Assigned** to it. Capability requests are per App ID and reviewed by hand at Apple — a new bundle ID would have meant days to weeks of waiting, plus a separate App Store listing |
| App Group | `group.com.monte.integate` | Already provisioned; changing it wipes every user's blocked-app selection |
| Defaults prefix | `mg_` | Keeps existing users' XP, streaks and totals |

---

## 1. Verify the build runs

- [ ] Quit and reopen Xcode — it caches the old project model, and this release
      moved every folder and target
- [ ] Product → Clean Build Folder (⇧⌘K)
- [ ] Run on your iPhone
- [ ] Onboarding completes without crashing
- [ ] Settings → About shows **Version 1.3**
- [ ] Solve a problem, confirm time is earned and shields lift

Screen Time permission should carry over — the bundle ID hasn't changed. If iOS
does re-prompt, that's the re-sign, not a bug.

---

## 2. Check this release's actual changes

- [ ] **Unlocking**: everyone starts at Basic only (the old unlock list is
      dropped on first launch — intentional). 5 Basic solves open Intermediate.
      Confirm more Basic solves do **not** open Advanced — that was the bug
- [ ] Progress → pick a subject → the "Unlocks" card shows per-level progress
- [ ] **Max rank**: grind Basic to 200 XP. The card should read "Max XP rank —
      Expert difficulty still locked", not "Max Level Reached" with Expert
      padlocked directly below it
- [ ] **Question type**: Settings → Display → toggle off → the technique label
      disappears from the problem card
- [ ] **Learn tab**: worked examples show the problem on its own line above the
      steps, in serif, one step per row — no truncated "∫₀² (3x²…" headers
- [ ] **Active-use timer** — the important one, and the only one needing
      patience. Settings → "Only count down while using apps" on, earn a few
      minutes, then sit in a blocked app until it runs out. Apps must re-shield
      **without** opening Algeblock first. Then force-quit Algeblock mid-session
      and confirm it still re-locks; that path was previously disarmed entirely

---

## 3. Archive

- [ ] Scheme **Algeblock**, destination **Any iOS Device (arm64)** — Archive is
      greyed out on a simulator destination
- [ ] Edit Scheme → Archive → configuration **Release**
- [ ] Product → Archive
- [ ] In Organizer, confirm the archive embeds **three extensions**
      (DeviceActivityMonitor, ShieldAction, ShieldConfig). A missing one means
      the embed phase broke during the rename, and shields will silently not
      work in production

---

## 4. Upload

- [ ] Organizer → Distribute App → App Store Connect → Upload
- [ ] Automatically manage signing, team 6Z23ZPW362
- [ ] Leave "Upload your app's symbols" checked
- [ ] Do **not** check "Manage Version and Build Number"
- [ ] Wait for the processing-complete email (5–30 min)

If Apple rejects build 1.3 (4) as a duplicate, bump `CURRENT_PROJECT_VERSION`
to 5 in all four targets and re-archive.

---

## 5. Submit for review

App Store Connect → the existing listing → **+ Version or Platform** → 1.3

- [ ] **Rename the listing to Algeblock** — a version submission is the only
      time the app name can be changed
- [ ] Select build 1.3 (4)
- [ ] What's New — draft below
- [ ] Screenshots: only if the UI changed materially since the last release
- [ ] Export compliance: no non-exempt encryption (HTTPS only)
- [ ] Release option: **Manually release**
- [ ] Add for Review → Submit

### Review notes

> Algeblock uses Family Controls to shield user-selected apps. To test: complete
> onboarding, grant Screen Time permission, select any app to block, then solve
> one math problem to earn unlock time. Tapping a blocked app shows the custom
> shield.

### What's New draft

> Integate is now Algeblock.
>
> • Difficulty levels now unlock from solves at the level below them, per
>   subject — no more reaching Expert on easy problems alone.
> • Fixed earned time not always re-locking apps in "only count down while
>   using apps" mode.
> • New setting to hide the question type, so you work out the approach yourself.
> • Cleaner worked examples in the Learn tab.
> • Fixed the Progress screen claiming max level while Expert was still locked.

---

## 6. After approval

- [ ] `git tag v1.3 && git push origin v1.3`

---

## If you ever do want com.Monte.Algeblock

It's a deliberate, separate project, not a rename:

1. Register `com.Monte.Algeblock` + the three extension App IDs + a new App Group
2. Request Family Controls (Distribution) on each — Apple reviews by hand
3. Create a new App Store listing; the existing one cannot be moved across
4. Accept that current users stay on the old app and never get updates

Commit `2a17e0b` has the full rename if you want it as a starting point.
