# AIConcept · iOS

A native SwiftUI app for buying, selling, keeping and auctioning Malaysian car plates. It is one app with three roles: **Customer**, **Agent** and **Admin**.

## Requirements
- Xcode 16 or later
- iOS 17 or later (iPhone and iPad)
- No third-party dependencies: SwiftUI, Observation, Charts, PhotosUI and Core Image only

Open `AIConcept.xcodeproj` and run it. To install on a real device, pick your Team under Signing & Capabilities.

## Demo accounts
| Role | Username | Password |
|---|---|---|
| Customer | `customer` | `customer` |
| Agent | `agent` | `agent` |
| Admin | `admin` | `admin` |

The sign-in screen also has one-tap buttons for each role. You can browse as a guest without signing in. Bidding and Records need an account.

## Five tabs × three roles
| Tab | Customer | Agent | Admin |
|---|---|---|---|
| Home | Hero banner, Sell/Keep/Buy/Agent shortcuts, live auctions, featured plates | Agent ID card, commission stats, client shortcuts, recent leads | KPIs, 7-day application chart, quick actions, review queue |
| Market | Search, digit/prefix/price/status filters, sorting, "I want this plate" | Same, plus share to client (with agent ID) | Same, plus add, edit, change status and delete plates |
| Bidding | Live, upcoming and ended auctions with countdowns; place bids | Same | Create auctions, end early, contact the winner |
| Records | My applications, my bids (leading/outbid/won) | Leads, commission, referrals | Applications by type and status, swipe to approve/reject, publish to market, create agent accounts |
| Me | Profile, services, language, support | Referral QR code, agent tools | User and agent management (change roles, disable accounts) |

## Design
- Light mode is white and dark mode is black. The app follows the system setting automatically (`systemBackground`, with `secondarySystemBackground` for cards).
- The accent is black/white only, so the look stays minimal. Status colours appear only on small capsule tags.
- Buttons are capsules (`.capsulePrimary`, `.capsule(.secondary)`) and circles (`.circle()`). Both live in `DesignSystem/Buttons.swift`.

## Languages
`Localizable.xcstrings` contains English, Simplified Chinese and Malay. The app follows the system language by default. You can also switch language in **Me → Language**, which takes effect immediately.

## Structure
```
AIConcept/
  App/            entry point (with demo launch arguments)
  Core/           models, AppStore (data and business logic), sample data, language, config
  DesignSystem/   buttons, cards, plate view and other shared components
  Features/       Main, Auth, Home, Market, Auction, Records, Forms, Me
```

## Data
`AppStore` currently runs on in-memory sample data (`SampleData.swift`), and changes are lost when the app restarts. To connect a backend, replace the bodies of the `AppStore` methods with API calls. The views do not need to change.

Before release, change these values in `Core/AppConfig.swift`: the WhatsApp number, the support email and the brand name.

## CI
`.github/workflows/carplate-ios.yml` builds on macOS. It then uses `scripts/screenshots.sh` to capture every tab for each role in the simulator (light, dark, Chinese and Malay), and uploads the screenshots as an artifact.

Launch arguments: `-demoUser admin|agent|customer`, `-demoTab home|market|bidding|records|me`, `-demoForm sell|keep|buy|agent`, `-appLanguage en|zh-Hans|ms`.
