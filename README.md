<p align="center"><img src="docs/icon.png" width="160" alt="AllSnookers app icon"></p>

# 🎱 AllSnookers

> Chalk on the tip, a lamp over the cloth and fifteen balls waiting for the break. The café pool table, the snooker hall and the carom table, all in your hand, for iPhone and iPad.

[![Report Bug](https://img.shields.io/badge/Report-Bug-red)](https://github.com/VidiPT89/AllSnookers/issues) [![Request Feature](https://img.shields.io/badge/Request-Feature-blue)](https://github.com/VidiPT89/AllSnookers/issues)

<p align="center">
  <img src="docs/screenshots/home.png" width="230" alt="Home screen">
  <img src="docs/screenshots/match.png" width="230" alt="A match of 8-Ball">
  <img src="docs/screenshots/snooker.png" width="230" alt="A frame of snooker">
  <img src="docs/screenshots/collection.png" width="230" alt="Collection">
</p>

## ✨ Features

- ✅ Six games on one table: **8-Ball**, **9-Ball**, **10-Ball**, **Blackball**, **Snooker** and **Carom**, each with its own table, set of balls and a short rules card before the match
- ✅ 8-Ball by Portuguese café rules, with the house rules you grew up with: two shots or ball in hand after a foul, and the black in a called pocket, the opposite pocket or any pocket
- ✅ 8-Ball by the Portuguese competition rules of 2024, on an 8-foot table with every shot called, or by international rules
- ✅ 10-Ball with called shots, the push out, and the 10 that only wins when it is the last ball on the table
- ✅ Snooker with 15, 10 or 6 reds, re-spotted colours, free ball, foul and a miss, a re-spotted black and a live break counter, over 1, 3, 5 or 7 frames
- ✅ Carom in two forms: Free game and Three-cushion, to 10, 20 or 30 points
- ✅ A cue you aim by dragging around the cue ball, with fine tuning, a power bar you pull back and release, and a dial to pick where the tip strikes
- ✅ Balls that behave like balls: slide, roll, follow, draw and side spin, cushions that answer to spin, and pockets that can rattle a ball and keep it out
- ✅ Numbers and stripes that turn as the ball rolls, so you can read the spin
- ✅ An aim line that shows the ghost ball and the first stretch of both paths: long, short or off
- ✅ A rival that plays by the same rules and the same physics, in three levels: Beginner, Café Player and Champion
- ✅ Four rivals with their own temper: one who goes for everything, one who always plays safe, one who lives off the cushions and one who does it all
- ✅ Two players on the same device, each with a name, and the scoreboard turning to whoever is at the table
- ✅ Free practice: an open table, balls placed by hand and the last shot replayed
- ✅ Academy: playable lessons on aiming, thin cuts, follow, draw, side spin, banks, position and safety play, each with a five-attempt exercise scored in stars
- ✅ Challenges: 24 tables set up to clear in a handful of shots
- ✅ Table of the Day: one seeded layout per calendar day, the same on every device, with a streak of days and a card to share your result
- ✅ Tournament: knockout rounds against the rivals, with a cup at the end
- ✅ Slow-motion replay of the winning ball and of your best shots, which you can skip or turn off
- ✅ Cues, cloths and ball sets to unlock, all drawn in code; they are cosmetic and never change the shot
- ✅ A short opening presentation where the break scatters the rack, then straight into the home screen
- ✅ Language in Settings: Português (PT-PT) and English, independent of the system language
- ✅ Dark mode, Light mode and System mode, in Settings
- ✅ The gold and cloth green of the logo on every screen, with balls that drift behind the menus, light that trails fast shots, sparks on hard contacts and a table that lights up when you sit down to play
- ✅ Synthesised sound (no audio files) and haptic feedback, both optional
- ✅ VoiceOver labels, Reduce Motion support, a colour-blind mode with symbols on the balls, aiming at any ball by VoiceOver action, and layouts for iPhone and iPad
- ✅ Offline play, no accounts, no ads and no analytics

## 🛠️ Tech Stack

| Category     | Technology                                           |
| ------------ | ---------------------------------------------------- |
| Language     | Swift                                                |
| UI           | SwiftUI                                              |
| Game scene   | SpriteKit                                            |
| Architecture | Observation, with a UI-free, fixed-step rules engine |
| Physics      | Custom 2D engine at 120 steps per second             |
| Audio        | AVAudioEngine, synthesised, no audio files           |
| Haptics      | UIKit feedback generators                            |
| Storage      | UserDefaults, on device                              |
| Project      | XcodeGen                                             |
| Min. iOS     | 17.0, iPhone and iPad                                |

## 🚀 Quick Start

**Requirements:** Xcode 15 or later, iOS 17 or later.

1. Clone the repository:

   ```bash
   git clone https://github.com/VidiPT89/AllSnookers.git
   cd AllSnookers
   ```

2. Open the project:

   ```bash
   open AllSnookers.xcodeproj
   ```

3. Select the `AllSnookers` scheme and run with `⌘R`.

For a physical device, set your own team in `DEVELOPMENT_TEAM` in `project.yml` (then `xcodegen generate`) or under Signing & Capabilities.

To build without signing:

```bash
xcodebuild -project AllSnookers.xcodeproj -scheme AllSnookers \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

## 📖 Usage

From home, swipe to a game, then tap **Play**. Choose the rules, the length, the table and cloth, and your rival or a second player on the same device.

Drag around the cue ball to aim; drag further from it, or use the fine wheel, for the last few degrees. Touch the cue-ball dial to choose where the tip strikes: above centre to follow, below to draw, to the side for spin. Pull the power bar back and release to play the shot. After a foul that gives ball in hand, drag the cue ball to where you want it. When the rules ask for a call, tap the ball and then the pocket.

In 8-Ball and Blackball, clear your group and then pot the black. In 9-Ball, always hit the lowest ball first and win by potting the 9. In 10-Ball, the lowest ball also comes first, every shot is called, and the 10 comes last. In Snooker, pot a red, then a colour, and keep the break going; when the reds are gone, take the colours in order. In Carom, make your ball touch both of the others, and in Three-cushion do it off three cushions first.

Pinch to zoom and drag to look around the table; double tap to reset the view. **Pause** shows the rules of the game and lets you resume, save and leave, restart or concede. **Academy** teaches one technique per lesson and explains every attempt. **Challenges** are tables to clear in a few shots. **Table of the Day** is one seeded layout for the calendar day; when you finish, **Share** sends a card with your result wherever you choose. **Tournament** takes you through the rivals to the cup. **Collection** shows every cue, cloth and ball set you have opened; tap one to play with it. **Records** keeps matches, wins and losses per game, your best snooker break, table clearances and the daily streak on the device. **Settings** is where you choose Português (PT-PT) or English, and Dark, Light or System appearance, plus sound, haptics, the aim line, aim sensitivity, the side of the power bar, cloth speed, slow-motion replays, the colour-blind mode, the 8-Ball house rules and a button to erase your progress.

## 🧪 Testing

The engine, rules, rival, storage and text catalogue are tested on macOS, without a simulator:

```bash
./scripts/test.sh
```

The checks cover collisions, slide and roll, follow and draw, cushions, pockets, that the same shot always gives the same result, groups and the end of the game in 8-Ball under every house rule and in competition, the options after a weak break, the white that has to cross the line after a foul on the break, order of play and three fouls in 9-Ball, called shots and the last ball in 10-Ball, the free shot in Blackball, scoring, re-spotting, free ball and a tied frame in Snooker, counting in both forms of Carom, the rival at each level, the daily table for a given date, old saves, and that every user-facing string exists in both languages.

The same checks and a build for iOS run on GitHub with every push.

In Xcode, `⌘U` runs those same tests plus interface tests on the simulator: the opening presentation, choosing a game, starting, pausing and leaving a match, the question before a saved match is replaced, a real drag and release on the table, switching language and appearance, player names, erasing progress, the collection and records on a fresh install, an academy lesson, and landscape on iPad.

## 📚 Rules

For reference, the published rules of each game: [Portuguese pool](https://www.fpbilhar.pt/), [international pool and blackball](https://wpapool.com/rules/) and [snooker](https://www.wpbsa.com/rules/). The app leaves out what only a referee can judge, such as intent or a foot on the floor, and does not call stalemates or declared safeties. AllSnookers is an independent project, with no link to these organisations.

## 📄 License

Distributed under the MIT License. See [LICENSE](LICENSE) for details.

## 👨‍💻 Author

**David Arsénio Martins**

🌐 Website: [ividi.dev](https://ividi.dev/)
🐙 GitHub: [@VidiPT89](https://github.com/VidiPT89/)

## 🤝 Contributing

Issues and feature requests are welcome on the [issues page](https://github.com/VidiPT89/AllSnookers/issues).

---

<p align="center">Developed by <a href="https://ividi.dev/">David Arsénio Martins</a></p>
<p align="center">If you like this project, consider giving it a ⭐</p>
