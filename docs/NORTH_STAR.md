# Vaadivaasal 3.0 — North Star Screens

Vi, 21 Dec 2026: these concepts are the NORTH STAR. While developing, build
everything — buttons to icons — to look like these. They may change in the
future only by Vi's decision. Sunrise Crimson tokens only (ART_BIBLE.md):
bone + ice cyan maximum, ancient orange + antique gold supporting, crimson /
signal red accents. Stylised animated-film skin texture, normal human ears,
no forehead marking, player runs BESIDE the bull catching the hump.

Concept images: `docs/northstar/` (same art used as placeholder backgrounds
in `revamp/art/northstar/`, real UI components over).

| # | Screen | Concept | Vi's rules |
|---|--------|---------|------------|
| 01 | Splash | 01-splash.webp | Poster, golden sunrise, title in art, tagline |
| 02 | Choose Calf | 02-choose-calf-pov.webp | ONE-TIME first login, POV in grass, exactly TWO calves run toward you, tap one, it joins you; returning players skip |
| 03 | Home | 03-home.webp | Veeran level/stars/XP/coins, bull card + ratings, Train/Arena/Sandai/Profile, daily quest |
| 04 | Training | 04-training-grounds.webp | Main arena itself is training grounds for bull AND player; Sprint/Hump Hold/Dodge/Feed |
| 05 | Arena Select | 05-arena-select.webp | Ladder Village→Town→Madurai→Alanganallur locked; Owner (crimson)/Catcher (cyan) |
| 06 | Sandai Shop | 06-sandai-shop.webp | ONE shop, buy or sell your bull like existing games; tabs, your-bull sell value, accessories |
| 07 | Bull Profile | 07-bull-profile.webp | Temperament, seed, stats, wins/escapes/stars, badges, history, accessories, Train/Arena/Sell |
| 08 | Player Profile | 08-player-profile.webp | Skills, career, badges, bulls owned, achievements |
| 09 | Settings | 09-settings.webp | Music/sound/haptics/quality/Tamil-English/theme swatches (palette changeable) |
| 10 | Gameplay | 10-gameplay-telecast.webp | Vaadivaasal straight WIDE lane, ample space, tower telecast camera, bull gate→exit, zoom ONLY on action (catch/hit) |
| 11 | Victory | 11-victory.webp | Stars, hold time, score, coins, XP, rewards, Next/Train/Home |
| 12 | Pause | 12-pause.webp | Summary, Resume/Restart/Training/Settings/Quit to revamp Home |

## Navigation law
No route may reach old `screens/` or old `home.tscn`. Back/Home always land
on revamp home. Arena launches the existing arena scene; pause/result return
to revamp home/victory. `GameState` redirects every legacy path into the
revamp router.
