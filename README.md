<div align="center">
  <img src="assets/images/logo.png" alt="Snake & Ladder Logo" width="160" />

  <h1>🎲 Snake &amp; Ladder</h1>
  <p><strong>A feature-rich Flutter board game with AI opponent, Pass &amp; Play, Lucky Tiles, Daily Cup Shuffle Challenge, sound effects, and Google Sheets authentication.</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-Cross--Platform-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-%5E3.12.2-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/Backend-Google%20Apps%20Script-4285F4?style=for-the-badge&logo=google&logoColor=white" alt="Google Apps Script" />
  </p>
</div>

---

## ✨ Features

### 🎮 Multiple Game Modes
- **Pass & Play (2 Players):** Play locally with a friend on the same device with custom player names.
- **Play With Robot (vs AI):** Play solo against an autonomous computer opponent.
- **Daily Challenge (Cup Shuffle):** Find the Lucky Dice under three animated shuffling cups to build your daily streak, track your best streak, and grow your total score.

### 🪜 Classic Board + Lucky Tiles Twist
- **Classic 1–100 Board:** Features **6 ladders** to climb ahead and **8 snakes** to dodge—including the mythical **Titan Boss Snake** at square `98 → 40`.
- **Lucky Tiles:** Strategic special squares scattered across the board:

| Square | Tile | Effect |
| :---: | :--- | :--- |
| `12` | ⚡ **Turbo Tile** | Roll the dice again |
| `25` | 🛡️ **Shield Tile** | Blocks the next snake bite |
| `38` | 🎁 **Bonus Tile** | Jump `+3` steps forward |
| `53` | 🔄 **Reverse Tile** | Move `-3` steps backward |
| `76` | 🎲 **Lucky Dice Tile** | Adds `+1` to your next roll |

### 🔊 Sound Effects & Animations
- Immersive audio feedback using `audioplayers` for dice rolls, dice results, ladder climbs, snake hisses, and snake bites.
- Smooth animations for dice rolling, token movement, cup shuffling, and victory confetti.

### 🔐 User Authentication
- Splash screen, Sign Up, and Login flows with persistent local session management via `shared_preferences`.
- Powered by **Dio + Retrofit** connected to a **Google Apps Script** + **Google Sheets** backend (`Code.gs`).

---

## 🛠️ Tech Stack

| Category | Packages / Tools |
| :--- | :--- |
| **Framework** | Flutter & Dart (`^3.12.2`) |
| **Networking** | `dio`, `retrofit`, `json_annotation` |
| **Code Generation** | `build_runner`, `retrofit_generator`, `json_serializable` |
| **Local Storage** | `shared_preferences` |
| **Audio** | `audioplayers` |
| **Backend** | Google Apps Script (`Code.gs`) + Google Sheets |

---

## 📁 Project Structure

```text
├── assets/
│   ├── images/logo.png          # Game logo
│   └── sounds/                  # Dice, ladder, and snake audio effects
├── lib/
│   ├── main.dart                # App entry point
│   ├── splash.dart              # Splash screen
│   ├── login_screen.dart        # User login UI
│   ├── signup_screen.dart       # User registration UI
│   ├── game_mode_screen.dart    # Mode selector & rules
│   ├── game_screen.dart         # Core Snake & Ladder board & logic
│   ├── daily_challenge_screen.dart # Cup Shuffle mini-game & streaks
│   ├── models/user_model.dart   # JSON-serializable user model
│   ├── services/api_service.dart# Retrofit + Dio API client
│   └── widgets/game_background.dart
├── test/                        # Auth, Daily Challenge & widget tests
├── Code.gs                      # Google Apps Script backend
└── pubspec.yaml                 # Dependencies and assets
```

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (Dart SDK `^3.12.2`)
- Android Studio / VS Code with Flutter & Dart extensions

### Run Locally

1. **Clone the repository**
   ```bash
   git clone https://github.com/zalaparthrajsinh2005/snake_ladder.git
   cd snake_ladder
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Run the app**
   ```bash
   flutter run
   ```

4. *(Optional)* **Regenerate Retrofit / JSON models**
   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```

5. *(Optional)* **Run tests**
   ```bash
   flutter test
   ```

---

## ☁️ Backend Setup (Optional)

If you want to connect your own Google Sheet for user authentication:
1. Create a Google Sheet with a tab named `Users` (or let `Code.gs` auto-create the headers: `Name | Email | Mobile | Username | Password | CreatedAt`).
2. Open **Extensions → Apps Script**, paste the contents of [`Code.gs`](Code.gs), and deploy it as a **Web App**.
3. Update `baseUrl` in [`lib/services/api_service.dart`](lib/services/api_service.dart) with your deployed Web App URL.

---

<div align="center">
  <p>Made with ❤️ using Flutter</p>
</div>
