# Vaadivaasal 3.0 — Art Bible

**Status: BINDING. This document is the single visual truth for Vaadivaasal 3.0.**
Created 21 Dec 2026 from Vi's decisions. Every human and every AI working on this
project must read this file before touching art, UI, lighting, materials, or
presentation code.

## The Rule

- The art bible is law. Nothing moves away from it.
- Every fix and every new feature must stay inside this bible.
- If a change would deviate from this bible, STOP, remind Vi first, and get
  Vi's explicit approval before changing anything.
- This bible changes only by Vi's decision, recorded here with the date and
  what changed (see Changelog at the bottom).
- When in doubt, ask Vi. Do not silently improvise a new style.

## The Game in One Breath

Vaadivaasal is Jallikattu during Pongal in Tamil Nadu. The player chooses a
calf, trains it, and enters local Jallikattu arenas — either entering their own
bull, or playing as the catcher against other bulls. Tournaments, badges,
stars and levels mark the journey. The Sandai (market) is where bulls are
bought and sold and accessories are bought for bull and player. Every bull is
unique: a seed generates its temperament, experience, wins, stamina and
personality. The soul of the game: *my bull, trained by me, escaped everyone
today.*

## Colour Palette — Navy-Teal Dawn (working palette)

| Token | Hex | Role |
|---|---|---|
| Navy | `#01204E` | Deep base: night sky, arena shadow, UI surfaces |
| Teal | `#028391` | Dawn fog, mid-shadow, secondary surfaces |
| Cream | `#F6DCAC` | Dust, sky glow, primary text on dark |
| Peach | `#FAA968` | Dawn light, warm mid-tones, skin/hide warmth |
| Orange-Red | `#F85525` | Signal accent: towel, garland, flags, catch moment, danger |

Mood: fresh dawn over Madurai. Dark navy-teal world, cream dust and peach sky,
orange-red accents burning against the cool dark. Minimal colours, high
contrast, saturated accents. This is the elder brother of kuralkalam's Candy
Pongal Pop — same Pongal family, more heroic.

### Palette MUST stay changeable

- All colours live as **theme tokens in one palette resource**. UI, lighting,
  fog, materials and accents read from the tokens.
- **Never hardcode a colour** in a scene, shader, material or script. If a
  colour is needed, add a token.
- Switching palette must be a one-file change. A player-selectable theme is a
  future possibility this rule protects.

### Alternate theme — Crimson Noir (documented, not active)

Black `#050505`, Blood Black `#1A0505`, Dark Crimson `#8B0000`,
Signal Red `#E10600`, Hot Kumkum `#FF3D00`, Marigold `#FF9100`,
Molten Gold `#FFC400`, Neon Paddy `#00E676`, Electric Grape `#7C4DFF`,
Bone `#F5EFE0`. Batman-Arkham direction: near-monochrome darkness, red/gold
accents, neon paddy for success, electric grape reserved for legendary.
Kept as a documented alternate; activating it is Vi's decision.

## Character Style — Bull and Player

Stylised 3D animated-film look for both bull and player:

- **Skin/hide texture:** smooth matte skin, soft subsurface scattering glow,
  clean simplified forms. No photorealistic pores, wrinkles or gritty detail.
  (Texture of the skin, not the colour of the skin.)
- **Eyes:** large, expressive; blink and look-at are part of the style.
- **Forms:** chunky, readable silhouettes at gameplay distance and speed.
- **Player (Veeran):** curly black hair, cream shirt, white shorts,
  orange-red towel streaming. Heroic, not cute-kid (that is kuralkalam).
- **Bull (Kangayam):** dark smooth hide with soft sheen, large curved horns,
  marigold/kumkum garland, painted horn accents in palette signal colours.
  Each seeded bull differs visibly: coat, markings, horn shape, build,
  garland — personality you can see.
- **Rig:** keep the existing 62-bone Kangayam rig. External animations are
  retargeted onto it, never a replacement rig.
- **Animation:** hybrid Bull Engine — intelligence decides intent, movement
  controller owns momentum/balance, clips for complex actions, procedural
  gait, secondary motion (ears, tail, breathing, dewlap), physics correction
  (hoof IK, weight transfer, grip). Organic, never boxy or robotic.

## Lighting and Mood

- Dark, minimal, high-contrast, saturated. Dawn arena: deep navy-teal
  environment, peach-cream dawn glow, dust fog in the light.
- Strong rim light on bull and player so silhouettes read instantly.
- Desaturated environment; saturated colour only on accents: garlands,
  painted horns, towel, flags, UI highlights, catch moment.
- Dust is a character: bone/cream dust clouds backlit at dawn.
- Temple gopuram, palms, bamboo barricades, crowd banners as dark shapes
  against the dawn — Tamil Nadu, always.

## UI

- Minimal. Cream/bone text on navy; orange-red for action and danger;
  gold for rewards, badges and Sandai prices.
- Gold-only zari embroidery accents (Kanchipuram silk) for premium surfaces:
  badges, bull profile cards, Sandai. No red in the zari.
- Spacious layouts, everything has its place, no congestion. Tamil first,
  English supporting.
- Bull profile card is a hero surface: seed personality, temperament,
  stamina, wins, stars — the bull as a character, not a stat block.

## Performance Budget

- Target: Vi's 8 GB M3 MacBook and mid-range phones. Lightweight always.
- Stylised smooth materials over heavy realistic textures; this style is
  chosen partly because it is fast.
- No asset, shader or effect that breaks the frame budget ships, however
  pretty. Verify on device, not only headless.

## Asset Rules

- Verify licence and animation compatibility before importing any external
  asset into production. Record licence, author, URL and date.
- Reference footage/images are reference only, never redistributed.

## Changelog

- 21 Dec 2026 — Art bible created by Vi's direction. Navy-Teal Dawn adopted
  as working palette (changeable via tokens); Crimson Noir documented as
  alternate. Stylised animated-film skin texture for bull and player.
