# Monetization & Soft Launch Notes

## What’s wired

| Surface | Status |
|--------|--------|
| Banner (home / settings) | **Android production** (`useProductionAds`); debug uses Google test unit IDs |
| Interstitial (post-run) | **Android production**; debug uses Google test unit IDs |
| Rewarded (coins / revive) | **Android production** wired; debug uses Google test unit IDs |
| Coin packs | IAP consumables (code ready — create products in Play Console) |
| Remove ads | IAP non-consumable (~€3.99 positioning) |
| Starter pack | Time-limited IAP (48h from first open) |
| Soft currency | Single `CoinService` → `PrefsKeys.coins` |
| Power-ups | Consumable inventory (`PowerUpService`) |
| Analytics | Firebase Analytics when `Firebase.initializeApp` succeeds |

## Production checklist (fill before store release)

1. **AdMob**
   - **Done (Android):** App ID + banner + interstitial + rewarded in `ad_config.dart` / Manifest (`useProductionAds = true`).
   - **Still TODO — iOS:**
     - iOS **App ID** → `Info.plist` `GADApplicationIdentifier` + `kProductionIosAppId`
     - iOS Banner / Interstitial / Rewarded → matching `kProductionIos*` constants
   - Empty production placeholders intentionally fall back to Google test unit IDs.
2. **IAP**
   - Create products in Play Console / App Store Connect matching `lib/utils/iap_config.dart` IDs:
     - `dino_coins_100`, `dino_coins_500`, `dino_coins_1000`
     - `dino_remove_ads`, `dino_starter_pack`
3. **Firebase Analytics**
   - **Done (Android):** `google-services.json` + `Firebase.initializeApp` + `AnalyticsService` → Firebase.
   - **Still TODO — iOS:** `GoogleService-Info.plist`.
4. **Privacy**
   - Keep `PRIVACY_POLICY.md` aligned with live Ads / IAP / Analytics.

## ASO (short)

- **Title ideas:** Dino Run Classic · Endless Dino Runner
- **Subtitle / short:** Jump, dodge, collect — beat your high score
- **Keywords:** dino, runner, endless, offline, casual, jump
- **Screenshots:** home + shop (IAP/remove-ads) + one intense run + daily challenge
- **Soft launch:** 1–2 countries, measure D1 retention, rewarded attach rate, IAP conversion, ARPDAU from Analytics events (`daily_active`, `iap_purchase`, `rewarded_complete`, `ad_impression`)

## Soft-currency economy (audit Jul 2026)

**Sources (approx. typical run)**

| Source | Formula / amount | Cap |
|--------|------------------|-----|
| Starter (once) | 60 | — |
| Infinite | `score ÷ 20` | 35 / run |
| Time Attack | +1 / obstacle (×2 with magnet) — cashed on Terminer / crash | 55 / run |
| Hardcore | +2 / obstacle | 70 / run |
| Daily challenge | `score + 8` (1 attempt/day) | 40 |
| Rewarded ad (game over) | +30 | 1 / dialog |
| Daily home claim | 40 (API ready, UI not wired) | 1 / day |

**Sinks:** skins ~350–1400 · backgrounds ~120–350 · power-up packs ~180–450 · Time Attack extend 50 coins.

**Rough earn rate:** ~15–25 coins / min active play (mode-dependent); cosmetics total ≈ 3900 → several sessions + ads before full unlock (IAP pressure OK).

**Before → after (key knobs):** starter 100→60 · rewarded 50→30 · timed/obstacle 2→1 · hardcore/obstacle 3→2 · extend cost 40→50 · shop cosmetics/power-ups +≈15–20% · run caps added.

## Soft-launch test plan

- [ ] Fresh install: starter coins once, no free coin packs
- [ ] Simulator: store unavailable message; game still playable; ads no-op if SDK fails
- [ ] Device + test AdMob: banner, interstitial after game over, rewarded coins/revive
- [ ] License testers: buy coin pack, remove-ads (ads disappear), restore purchases
- [ ] Starter pack expires after 48h UI window
- [ ] Daily challenge: one attempt/day persisted
- [ ] Infinite revive: coins credited once (Menu/Replay), not on each death
- [ ] Time Attack: coins accumulate in HUD, cash out only on Terminer / crash
