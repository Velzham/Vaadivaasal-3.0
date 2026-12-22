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

## Colour Palette — Sunrise Crimson (working palette, Vi 21 Dec 2026)

Complementary **Crimson x Cyan** plus ancient orange and gold. **Bright
golden sunrise, not dark.** A big golden sun, luminous bone/ice-cyan world,
crimson only as accent. Proportions are law:

- **Maximum:** Bone `#F5EFE0` + Ice Cyan `#18FFFF` / Cyan `#00E5FF`
  (sky, dust, surfaces, glow).
- **Supporting:** Ancient Orange `#D2691E` + Antique Gold `#D4AF37`
  (towel, banners, garland, title, zari, rewards).
- **Accents only, ~10-20%:** Signal Red `#E10600` + Dark Crimson `#8B0000`
  (flags, title accents, catch moment, danger, primary action).
- Ink for text on bone: Blood Black `#1A0505`.

Mood: Pongal sunrise over Madurai — attractive, joyful, heroic. Never a
dark/black image by default. This replaces Navy-Teal Dawn as the working
palette (Vi's explicit decision, 21 Dec 2026); see Changelog.

### Palette MUST stay changeable

- All colours live as **theme tokens in one palette resource**. UI, lighting,
  fog, materials and accents read from the tokens.
- **Never hardcode a colour** in a scene, shader, material or script. If a
  colour is needed, add a token.
- Switching palette must be a one-file change. A player-selectable theme is a
  future possibility this rule protects.

### Alternate themes (documented, not active)

Navy-Teal Dawn (former working palette): Navy `#01204E`, Teal `#028391`,
Cream `#F6DCAC`, Peach `#FAA968`, Orange-Red `#F85525`.

Crimson Noir:

Black `#050505`, Blood Black `#1A0505`, Dark Crimson `#8B0000`,
Signal Red `#E10600`, Hot Kumkum `#FF3D00`, Marigold `#FF9100`,
Molten Gold `#FFC400`, Neon Paddy `#00E676`, Electric Grape `#7C4DFF`,
Bone `#F5EFE0`. Batman-Arkham direction: near-monochrome darkness, red/gold
accents, neon paddy for success, electric grape reserved for legendary.
Kept as documented alternates in Settings; Sunrise Crimson is the default.

## Character Style — Bull and Player

Stylised 3D animated-film look for both bull and player:

- **Skin/hide texture:** painterly 3D animated-film texture (Vi reference
  21 Dec 2026, docs/northstar/texture-reference.jpg): soft brush-stroke
  gradients, warm subsurface skin, peach/rose cheek and painted shadow
  shading, smooth matte forms, stylised painted shadow/highlight bands.
  No photorealistic pores, wrinkles or gritty detail, and no blotchy/camo
  speckle. This is a texture STYLE for both bull and player; character
  design is in the entries below (no forehead marking, normal ears; bull dark Kangayam with
  garland/bells). (Texture of the skin, not the colour of the skin.)
- **Eyes:** large, expressive; blink and look-at are part of the style.
- **Forms:** chunky, readable silhouettes at gameplay distance and speed.
- **Player (Veeran):** approved by Vi on 22 Dec 2026, supersedes the
  moustache / zebra bandana / black kit look. Athletic young Tamil player.
  Dark curly hair with upturned tips. Red headband that slopes from the
  forehead to the back of the head, with a knot and two red scarf tails that
  swing. White vest. Red shorts with white side and hem stripes. Dark bead
  bracelet on the right wrist. Barefoot. No moustache. Thick dark brows and
  brown eyes: focused and brave, not angry and not blank. Heroic, not
  cute-kid (that is kuralkalam). The white vest and the red headband are the
  signals that make the player readable at arena-camera distance. Model:
  `rigs/player_v3_rig.glb`; references: `art/veeran_v2/refs/`. **Normal human ears. No forehead marking / tilak.** In key
  art and gameplay he **runs beside the bull catching the hump (or horn)** —
  he does not ride the bull (Vi, 21 Dec 2026). Skin texture stays stylised
  animated-film (smooth matte, soft subsurface, expressive eyes), never
  photoreal.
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

- **Bright golden sunrise.** Big golden sun behind the gopuram, bone/ice-cyan
  sky and glowing dust, ancient-orange and gold festival colour, crimson/red
  accents at ~10-20%. High contrast and saturated, but luminous — never dark.
- Strong warm rim light on bull and player so silhouettes read instantly.
- Dust is a character: bone/cream dust clouds backlit by the sunrise.
- Temple gopuram, palms, bamboo barricades, crowd banners in sunrise light —
  Tamil Nadu, always.
- Splash placeholder key art (21 Dec 2026, `revamp/art/key_art_sunrise.webp`):
  player running beside the bull catching the hump, no forehead marking,
  normal ears. Placeholder composition is approved; final art must match it.

## UI

- Minimal and bright. Blood-black ink text on bone; ice-cyan surfaces;
  signal red / dark crimson for primary action and danger (accent only);
  antique gold for rewards, badges and Sandai prices; ancient orange for
  supporting highlights.
- Gold-only zari embroidery accents (Kanchipuram silk) for premium surfaces:
  badges, bull profile cards, Sandai. No red in the zari.
- Spacious layouts, everything has its place, no congestion. Tamil first,
  English supporting.
- Bull profile card is a hero surface: seed personality, temperament,
  stamina, wins, stars — the bull as a character, not a stat block.
- **Flow (Vi, 21 Dec 2026):** Choose Calf is a ONE-TIME first-login
  cutscene — splash, then a POV grazing field: you stand in the grass,
  exactly two calves run toward you, you choose one and it joins you.
  Returning players go splash -> main screen directly with their bull and
  ratings; the choose-calf screen never appears again (dev reset in
  Settings only). Future: small rigged calves exactly like the concept.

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

## Standard asset pipeline (Vi-approved, 21 Dec 2026)

All new 3D character/creature assets (player, bull, calves, future
breeds) are built this way unless Vi decides otherwise:

```
Reference image (original design, single front figure)
  -> TRELLIS.2              generate the textured 3D mesh
  -> Mesh2Motion + Blender  rig, skin, correct anatomy, animate
  -> Godot 4 .glb           game-ready animated asset
```

- Reference is ONE single front character/creature, never a
  turnaround sheet (sheets generate multiple figures).
- Free generation route proven 21 Dec 2026: 3D Valley TRELLIS.2,
  no sign-up/payment, GLB download, licence recorded in
  `docs/ASSET_LICENCES.md`. Meshy/Tripo free-tier download is
  paywalled - do not plan on free export from them.
- Bull assets rig onto the existing 62-bone Kangayam rig / hybrid
  Bull Engine; player onto the 65-bone rig. Generated meshes never
  replace production rigs; actions are retargeted and verified as
  real baked clips.
- Decimate raw AI mesh to game weight; correct anatomy and rig
  weights (shoulders, feet/toes, eyes, headband/hair are known
  defect spots); texture <2K in the painterly animated-film style
  above, no speckle/blotch.
- Licence recorded before production import (Asset Rules below).
- Quality judged from close-ups against the reference, piece by
  piece with Vi's verdict - arena-distance readability is not AAA.
- Full procedure + lessons: Velzham Toolkit
  `packages/rig-texture/README.md` "Standard asset pipeline"
  (see `docs/TOOLKIT.md`).

## Changelog

- 21 Dec 2026 — Art bible created by Vi's direction. Navy-Teal Dawn adopted
  as working palette (changeable via tokens); Crimson Noir documented as
  alternate. Stylised animated-film skin texture for bull and player.
- 21 Dec 2026 — Vi's player reference photo supersedes the earlier player
  look: muscular adult, moustache, zebra bandana, black tank + black shorts,
  barefoot, dust, necklace, wrist band (see Character Style; reference at
  `docs/northstar/player-reference.jpg`). Bull style unchanged. Stylised
  reskin + rig audit implemented same day (`revamp/skin/character_skin.gd`,
  `docs/RIG_AUDIT.md`).
- 21 Dec 2026 — Vi changed the working palette to Sunrise Crimson
  (complementary Crimson x Cyan + ancient orange + gold, bright golden
  sunrise, bone/ice-cyan maximum, crimson ~10-20% accent). Navy-Teal Dawn
  demoted to alternate. Player: runs beside bull catching hump, no forehead
  marking, normal ears. Choose Calf is a one-time POV first-login cutscene
  with exactly two calves running toward the player.
- 21 Dec 2026 — Vi supplied painterly texture reference (docs/northstar/texture-reference.jpg): soft brush-stroke gradients, warm subsurface, peach/rose shading, painted shadow/highlight bands for bull and player skin/hide. Character designs unchanged. Implemented in art/paint_painterly_textures.py + painterly terminator in revamp/skin/stylised_skin.gdshader.
- 21 Dec 2026 — Vi approved the standard asset pipeline: reference
  image -> TRELLIS.2 mesh -> Mesh2Motion + Blender rig/skin/correct
  anatomy/animate -> Godot 4 .glb (see "Standard asset pipeline"
  section). Proven free on Veeran same day; Kangayam bull next,
  rigged onto the existing 62-bone rig.
- 22 Dec 2026 — Vi approved the new player as the default: curly hair, red headband with scarf tails, white vest, red shorts with white stripes, bead bracelet, no moustache. It is one MPFB (CC0) body with own-made clothes, hair and paint. No TRELLIS mesh or texture is used for the player.
