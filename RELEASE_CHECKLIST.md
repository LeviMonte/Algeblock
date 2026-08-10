# Algeblock 1.3 — Release Checklist

Rename release: **Integate → Algeblock**, including the bundle ID.
Team `6Z23ZPW362`. Version **1.3**, build **4**.

| | Old | New |
|---|---|---|
| Bundle ID | `com.Monte.Integate` | `com.Monte.Algeblock` |
| App Group | `group.com.monte.integate` | `group.com.monte.algeblock` |
| Defaults prefix | `mg_` | `ab_` |

---

## ⚠️ Read this first — the bundle ID change is not a cosmetic one

**Verified in your developer account** (Team 6Z23ZPW362, 10 Aug):
`com.Monte.Integate` → Capability Requests → **Family Controls (Distribution):
Assigned**. Capability Requests are listed *per App ID*, so a newly created
`com.Monte.Algeblock` starts at "No Requests" and needs its own — reviewed by
hand at Apple, typically several business days to a few weeks. There is no way
to inherit it from another App ID on the same team.

That is the single thing standing between this build and the App Store.

If shipping soon matters more than the identifier matching the name, run
**`Fast-track-1.3.command`** in this folder. It reverts only the bundle ID, the
App Group and the `ab_` defaults prefix, keeps Algeblock as the name everywhere
visible, and lets you archive and submit straight away as a normal update.

The live listing is bound to `com.Monte.Integate`. Changing it means Apple sees
a **different app**. Three consequences, in the order they'll bite:

1. **This build cannot update the existing listing.** It needs a new app record
   in App Store Connect. Everyone currently on Integate stays there and will
   never receive 1.3 — there is no migration path Apple supports.
2. **Family Controls has to be re-granted.** The
   `com.apple.developer.family-controls` *distribution* entitlement is issued
   per-app by Apple, by request, not by ticking a box in Xcode. The new bundle
   ID does not inherit it. Until Apple grants it, the archive will either fail
   to upload or be rejected — so **1.3 will not ship the same day**.
3. **Every existing user resets.** Progress lives under `mg_` keys in the old
   App Group; the new build reads `ab_` keys in a new group. Nothing carries
   over — not XP, not streaks, not the blocked-app selection.

If any of that is unwelcome, the fix is small and is best done *before*
archiving: revert the two identifier strings (bundle ID and App Group) to the
`Integate` originals and leave everything else named Algeblock. The user-visible
name comes from `INFOPLIST_KEY_CFBundleDisplayName`, not the bundle ID.

---

## 0. Request the Family Controls entitlement (do this first — it gates everything)

- [ ] developer.apple.com → Certificates, Identifiers & Profiles → Identifiers
- [ ] Register `com.Monte.Algeblock` plus the three extension IDs:
      `.DeviceActivityMonitorExtension`, `.ShieldActionExtension`, `.ShieldConfigExtension`
- [ ] Register App Group `group.com.monte.algeblock` and attach it to all four
- [ ] Submit the Family Controls distribution request for `com.Monte.Algeblock`
      at https://developer.apple.com/contact/request/family-controls-distribution
- [ ] Wait for Apple's approval email before archiving

Development builds work without this. Distribution builds do not.

---

## 1. Verify the build runs on device

- [ ] Quit and reopen Xcode — it caches the old project model, and this rename
      moved every folder and target
- [ ] Product → Clean Build Folder (⇧⌘K)
- [ ] Check Signing & Capabilities on **all four targets**: App Groups should
      show `group.com.monte.algeblock` and nothing else
- [ ] Run on your iPhone
- [ ] Grant Screen Time permission when prompted — the new bundle ID is an
      unknown app to iOS, so the old grant does not apply
- [ ] Onboarding completes without crashing
- [ ] Pick apps to block, solve a problem, confirm time is earned
- [ ] Tap a blocked app → custom shield appears → "Open Algeblock →" works
- [ ] Settings → About shows **Version 1.3**

---

## 2. Verify this release's actual changes

- [ ] **Unlocking**: a fresh install shows only Basic unlocked in every subject.
      5 Basic solves open Intermediate. Confirm that piling on *more* Basic
      solves does **not** open Advanced — that was the bug
- [ ] Progress → pick a subject → the "Unlocks" card shows per-level progress
- [ ] **Max rank**: grind Basic problems to 200 XP. The card should say
      "Max XP rank — Expert difficulty still locked", not "Max Level Reached"
      while Expert sits padlocked below it
- [ ] **Question type**: Settings → Display → "Show question type" off → the
      technique label disappears from the problem card
- [ ] **Learn tab**: worked examples show the problem on its own line above the
      steps, in serif, one step per row — no truncated "∫₀² (3x²…" headers
- [ ] **Active-use timer** (the important one, and the only one that needs
      patience): Settings → "Only count down while using apps" on, earn a few
      minutes, then sit in a blocked app until it runs out. Apps must re-shield
      **without** opening Algeblock first. Then force-quit Algeblock mid-session
      and confirm it still re-locks — that path was previously disarmed

---

## 3. Create the new App Store Connect record

- [ ] App Store Connect → Apps → **+** → New App
- [ ] Platform iOS, Bundle ID `com.Monte.Algeblock`, SKU of your choosing
- [ ] Name: **Algeblock** (must be unique across the whole App Store)
- [ ] Fill in privacy policy URL, category, age rating, and screenshots —
      a new record means none of the old listing's metadata carries over
- [ ] Set the version string to **1.3**

Consider what happens to the old Integate listing. Leaving it live means two
apps competing; removing it from sale strands current users but stops the
confusion. Either is defensible — just decide deliberately.

---

## 4. Archive

- [ ] Scheme **Algeblock**, destination **Any iOS Device (arm64)** — Archive is
      greyed out on a simulator destination
- [ ] Edit Scheme → Archive → build configuration **Release**
- [ ] Product → Archive
- [ ] In Organizer, confirm the archive embeds **three extensions**
      (DeviceActivityMonitor, ShieldAction, ShieldConfig). A missing one means
      the embed phase broke in the rename and shields will silently not work

---

## 5. Upload

- [ ] Organizer → Distribute App → App Store Connect → Upload
- [ ] Automatically manage signing, team 6Z23ZPW362
- [ ] Leave "Upload your app's symbols" checked
- [ ] Do **not** check "Manage Version and Build Number"
- [ ] Wait for the processing-complete email (5–30 min)

If the upload is rejected for a missing `family-controls` entitlement, step 0
hasn't come through yet. Nothing in the project can work around it.

---

## 6. Submit for review

- [ ] Select build 1.3 (4)
- [ ] What's New — see draft below
- [ ] Export compliance: no non-exempt encryption (HTTPS only)
- [ ] Release option: **Manually release**
- [ ] Add for Review → Submit

### Review notes

Screen Time apps get extra scrutiny because reviewers often can't tell what the
app does without granting Family Controls:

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

## 7. After approval

- [ ] `git tag v1.3 && git push origin v1.3`
