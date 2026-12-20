# Tasks

Newest first. Swift edits cannot be built on the Windows dev machine: every item
marked (unbuilt) must be built and tested on a Mac (Cmd+U) before release.

## Daily and weekly challenges (2026-12-20), unbuilt
- Challenges screen (was Daily screen): per player an XP bar and rank (Pub Player
  to World Champion), tabs Today / This week.
- Today: the daily game with bronze/silver/gold score tiers (15+15+20 XP), one
  quest alone and one against a friend (new ones each day, no repeats until the
  pool has been through), +20 XP for clearing all three.
- Week: a big solo quest, a big versus quest and a variety quest, +60 XP and a
  trophy for clearing all three.
- Nothing is stored: asked challenges follow from the date, progress and XP are
  worked out from saved matches (`Models/Challenges.swift`), so undo, delete
  and backup stay right. Changing the quest pools changes past XP.
- Game over shows "Tim: Treble Trouble +15 XP" for what the match moved forward.
- "Versus" = two or more people (the computer does not count).
- Tests: `OCHETests/ChallengesTests.swift`. Logic type-checked and run on
  Windows with stubs; SwiftUI parts only syntax-checked.
- To tune on the phone: tier scores of the daily game (`DailyChallenge.tiers`),
  quest targets, XP amounts, rank thresholds (`ChallengeRank.ranks`).
- Ideas for later: unlockable cosmetics for ranks, streak bonus XP.

## Paused: full app review (2026-12-10), resume here
Request: review the whole app (logic, user security/privacy, everything) and
improve it. All changes below are local only: NOT committed, NOT pushed.
Last successful CI build: ae1c6f2 (before this review).

Done, uncommitted (unbuilt):
- [x] X01: typed-in checkout now opens the game-over screen (was stuck)
- [x] X01: typed total equal to score but not finishable (159) = bust, not invalid
- [x] Checkout % now counts darts at a double (score <= 40 even, or 50), X01 + 170
- [x] 170 drill: bust ends the turn; typed finish falls back to 3 darts; checkout not overwritten
- [x] 170 drill: only ask "how many darts" when the total can really finish
- [x] Killer: knocking yourself out ends your turn; winner name from engine;
      "Going Live!" popup only when really live, else "Hit, N more to go live"
- [x] Around the Clock: doubles/triples can no longer skip the bull; reverse ends on bull
- [x] Count-Up / Halve-It: shared top score is a draw (winnerIndex nil, isFinished flag);
      GameOverView shows DRAW
- [x] All game screens: undo during the 1.5s end delay no longer opens game over
- [x] No more sideways-scrolling players: new PlayerGrid (Views/Game/PlayerGrid.swift)
      used in X01, Around the Clock, Count-Up, Halve-It, 170; compact cards from 3 players
- [x] Lifetime stats: only 301/501 darts count for averages/180s/checkouts; solo games
      are no win; profiles matched case/space-insensitively; "Player N" guests not saved
- [x] Stats chart only uses 301/501 matches
- [x] New Models/PlayerName.swift: clean names (trim, no control chars, max 20),
      duplicates become "Tim 2", empty seats "Player N"
- [x] Setup: empty name fields with placeholder; bounds-checked name binding (crash fix)
- [x] Privacy: Resources/PrivacyInfo.xcprivacy (no tracking, UserDefaults CA92.1)
- [x] Settings: "Delete All Stats and Players" with confirmation; 44pt close button
- [x] Throw for bull: real tap spots in results, winner colour bug fixed,
      "Closest" / "N% out" label, back button no longer hidden
- [x] Screen flash cleared even when flashes are off; pulse respects Reduce Motion
- [x] New OCHETests/RuleFixesTests.swift covering the fixes above

- [x] Halve-It: crash when the first player scores in round 1 (read round -1)
- [x] Halve-It: crash after the last round (target read past the end)
- [x] Draw popup in Count-Up / Halve-It instead of " wins!" with an empty name
- [x] Around the Clock: removed dead code
- [x] CI: separate unit-test job in build-ipa.yml (simulator)
- [x] Stats chart title says 301 / 501; build number 14
- [x] Large text (Dynamic Type), code review only: new DesignSystem/DynamicType.swift
      (FitOrScroll, symbolFont, scaledSquare). Tim chose to cap the whole app at
      xxxLarge (largest standard size; accessibility sizes looked ugly). Home,
      GameOver, Stats, Settings scroll only when text does not fit; icons in
      controls scale; fixed boxes (pad keys, dart chips, hint, discs, win ring)
      no longer clip
- [x] Throw for bull: results list scrolls (8 players did not fit, any text size)
- Colour concerns dropped (Tim: "dat is prima")
- [x] QOL: screen stays awake during a match (GameRouterView)
- [x] QOL: Play Again lets the next player start (GameLaunchConfig.rotatedStarter)
- [x] QOL: setup remembers last players/options/bull-throw per mode (Utilities/SetupMemory.swift,
      cleared by Delete All Data); bull throw skipped for 1 player
- [x] QOL: known players as one-tap chips in setup (Views/Components/FlowLayout.swift)
- [x] QOL: X01 card shows "Last 60 · Avg 45.2" (avg only on compact cards)
- [x] QOL: caller never speaks names (fixed phrases only). "You require 40" when a finish is on (queued after the visit call); checkout is "Game shot, and the match"
- Idea for later: resume a match after the app was closed (engine states are Codable)

Next steps:
- [ ] Ask Tim before committing/pushing; then read the CI build + test results
      and fix compile errors or failing tests

## Lime redesign (2026-12-10), not built yet
Design chosen by the owner: canvas "OCHE: lime" and `design-mockups/lime-screens.html`.
Done in code, only syntax-checked (`swiftc -parse`), never compiled or run:
- Accent is lime `#C8F53C`; green = double/finish, red = triple.
- Home: rematch card, mode tiles, Stats tile.
- Game screens: no dartboard any more; new score cards, player table for 3-4 players,
  checkout bar, one-block keypad (1-20, then 25 / BULL / MISS).
- Game over: big winner name, average bars. Stats: one dashboard plus "All matches".
- Setup, throw for bull, match detail and settings only got the new colour.
Next: push for a CI build (ask first), fix compile errors, check on the phone,
especially on a small screen.

## Build 15 (2026-12-10), not built yet

- Home screen with the board as hero; tab bar: Home, Players, Stats.
- Players tab: add, edit and delete players, with colour and photo. Renaming
  updates match history and remembered setups.
- Board back on every game screen, in whatever height is left over.
- App name is now OCHE, with a new icon (lime board).
- Recorded announcer (Higgsfield, voice "Harrison") replaces the system voice:
  `OCHE/Resources/Announcer`. There is no clip for "No score" or "You require".
- Own clips for the calls of 67 and 69.
- Sound plays with the iPhone on silent (audio session `.playback`).
- Check on a device: board size on game screens, photo picker, tab bar,
  sound with the silent switch on.

## Build 16 (2026-12-11), not built yet

- Player editor: preferred scoring method, used as that player's default.
- A picked profile photo can be moved and zoomed before it is saved.
- Home fits one screen: Quick start tiles removed, club stats added.
- Game over, Stats and Settings made compact; START pinned on the setup screen.

## After build 16, not pushed or built

- 301/501: legs and sets (first to 1-5), chosen on the setup screen. The
  starting throw moves on every leg. Tests in `OCHETests/LegsTests.swift`.
- Computer opponent for 301/501 (Easy to Pro), `Models/DartBot.swift`.
- Share a match result as a picture (`Views/Game/ShareCard.swift`).
- Knockout tournament for 3-8 players, from the "Choose a Game" screen.
- Check on a device: bot pace and strength, share sheet incl. Save Image,
  bracket layout with 5-8 players.
- Walk-on music per player (picked from Files), played before the match.
- Head to head ("Rivals" on the Stats tab) and an all-time line after a duel.
- Match awards on the game over screen (`Models/MatchAward.swift`).
- TV scoreboard over AirPlay / cable (`Views/TV`). Untested on a real TV.
- Unfinished matches are saved and can be continued from Home
  (`Models/SavedMatch.swift`). Not for the 170 drill.
- Shuffle button for the throwing order in setup.
- Own announcer clips for 21, 26 and 33.
- "Who Starts" choice: Bull Off, Coin Toss (2 players), Random or In Order.
  Also fixes scoring input not moving with players after a bull off.
- With "In Order", players can be dragged into order (check on device that
  dragging does not scroll the screen).
- Number pad jumps back to Single after every dart.
- Undo button on the game over screen (also takes the saved result back).
- Setup keeps the players of the last game when switching game mode.
- Delete a single match from its detail screen; lifetime stats are rebuilt.
- Announcer volume slider in Settings.
- Setup: "Next" key jumps to the next name, scrolling hides the keyboard.
- Checkout advice only shows routes that fit in the darts left this turn.
- Favourite double per player; checkout advice ends on it when it can.
- Visit total: switch to typing what is left on the board instead.
- Scorecard during 301/501 (tap the scores, or from the gear menu).
- "New record for ..." on the game over screen.
- Match list shows every match, per day, with a filter per player.
- Match detail shows leg headers.
- Photo crop: Cancel and Done moved to the bottom; a zoomed photo no longer
  covers them.
- Coin toss: the players pick heads or tails before the flip.
- Killer: everyone starts with no lives and collects them on their own number;
  full lives makes a Killer. A hit takes 1, 2 or 3; being hit down to 0, or
  while on 0, is out. A Killer match saved by an older build cannot be continued.
- Visit total entry shows the dartboard again, next to the typed number (the
  old keypad was too tall, so the board hid itself).
- Backup and restore of players and matches (Settings), without walk-on songs.
- To add later: a recorded "game shot" call for a leg (the current clip says
  and the match").
- Change list of 14 Dec (not built, syntax check only):
  - "Darts at a double?" only when the visit could really have been at one.
  - Rematch starts a fresh game; 170 drill ends at the checkout and is saved.
  - Checkout advice rebuilt from six published charts, rated with a throwing
    model; other routes with two darts in hand, and "set up" advice when
    there is no finish. Pub routes by default, strong routes from a lifetime
    average of 65, the bull route always as a second option.
  - Legs and sets as badges on the score cards; full screen moment for a 180.
  - Game chooser in categories (Classic, Party, Practice, Tournament). The
    split is a proposal.
  - New modes: Barney Challenge, Doubles Practice, Checkout Trainer, and a
    Daily Challenge that rotates between them and Count-Up.
  - 170 and 201 start scores; head starts (Handicap) per player.
  - Stats: fewest darts per start score, 170 drill darts, Progress screen
    (weeks, doubles, Barney), side by side numbers in Rivals.
  - More than one favourite double; they only count lightly.
  - Announcer: "no score", "you require", totals in more modes, original 67.
  - Check on a device: chooser and setup scrolling, score cards with sets,
    the new screens, timing of the announcer.

## Open
- [ ] Fixed 11pt icon fonts in KillerGameView / NumberPad -> scale with Dynamic Type
- [ ] ModeCard: clipShape cuts off the card shadow
- [ ] Check large text on a real iPhone/simulator (code review done)
- [ ] Build + run unit tests on a Mac

## Done
- [x] Quit confirmation, stepper + dartboard VoiceOver labels (unbuilt)
- [x] Dartboard restyle: black/red 20, bold system numbers, larger single bull (unbuilt)
- [x] Contrast, Dynamic Type floor, Reduce Motion, 44pt top bar (unbuilt)
- [x] Voice caller, wired Settings toggles (unbuilt)
- [x] Cricket cut-throat + 701 start score + tests (unbuilt)
- [x] Replace emoji with SF Symbols (unbuilt)
