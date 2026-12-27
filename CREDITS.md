# Credits — The Living Roads

Original code, terrain, Blender hubs/traveler, procedural textures and audio:
built for this project (see BUILD_NOTES.md). Third-party assets below.

## Polyfork props (assets/polyfork/)

Downloaded 2026-12-26 from the public Polyfork catalog
(`lucas-martinic/polyfork-catalog`, `catalog.json`: 4,525 assets). Plain HTTPS
GLB downloads only; no `.mjs` programs, no npm/npx, nothing executed.

License for every mesh below: free models may be used in personal/commercial
projects with no attribution required; the mesh files are also **CC BY 4.0**
(share/re-host with credit). Seven of the eight GLBs embed the credit line in
`asset.copyright` plus `asset.extras.license = CC-BY-4.0 OR
LicenseRef-Polyfork`; `market-stall-94937d.glb` embeds no copyright field, so
its credit line below follows Polyfork's standard format and its asset page
states the same CC BY 4.0 mesh terms. This file ships with the project and the Windows build.

All eight: glTF binary v2 (`glTF` magic, declared length = file size),
real-world metres, **pivot at ground level (bbox min.y = 0.0)**, centred in
X/Z, one material, flat-shaded vertex colours (`COLOR_0`), no textures/images,
metallic 0 / roughness 0.85. Dimensions are world-space bounding boxes computed
from POSITION accessor min/max through the node hierarchy.

| File | Title / id | Credit line | Size | Dims W×H×D (m) | Tris (calc) | Nodes/meshes |
|---|---|---|---|---|---|---|
| `trail-signpost-bd29a7.glb` | Trail Signpost / `trail-signpost-bd29a7` | Trail Signpost by Polyfork (https://polyfork.dev/asset/trail-signpost-bd29a7), CC BY 4.0 | 50,952 B | 1.15×2.00×1.16 | 420 | 6/3 |
| `wooden-crate-e46521.glb` | Wooden Crate / `wooden-crate-e46521` | Wooden Crate by Polyfork (https://polyfork.dev/asset/wooden-crate-e46521), CC BY 4.0 | 36,772 B | 0.60×0.60×0.60 | 308 | 2/1 |
| `wooden-barrel-ab50ca.glb` | Wooden Barrel / `wooden-barrel-ab50ca` | Wooden Barrel by Polyfork (https://polyfork.dev/asset/wooden-barrel-ab50ca), CC BY 4.0 | 63,748 B | 0.60×0.90×0.59 | 540 | 4/2 |
| `stone-ring-campfire-8a0c6f.glb` | Stone-Ring Campfire / `stone-ring-campfire-8a0c6f` | Stone-Ring Campfire by Polyfork (https://polyfork.dev/asset/stone-ring-campfire-8a0c6f), CC BY 4.0 | 105,488 B | 1.51×0.89×1.48 | 741 | 14/7, 1 anim (`tick`, flame tongues) |
| `canvas-ridge-tent-f0df0d.glb` | Canvas Ridge Tent / `canvas-ridge-tent-f0df0d` | Canvas Ridge Tent by Polyfork (https://polyfork.dev/asset/canvas-ridge-tent-f0df0d), CC BY 4.0 | 102,976 B | 2.49×1.46×3.49 | 724 | 10/4, 1 anim (`tick`, door flaps) |
| `market-stall-94937d.glb` | Market Stall / `market-stall-94937d` | Market Stall by Polyfork (https://polyfork.dev/asset/market-stall-94937d), CC BY 4.0 | 91,924 B | 1.96×2.05×1.13 | 799 (catalog.json says 592 — stale; asset page + index count agree on 799) | 4/2, detachable `crates` node |
| `lantern-post-f47665.glb` | Lantern Post / `lantern-post-f47665` | Lantern Post by Polyfork (https://polyfork.dev/asset/lantern-post-f47665), CC BY 4.0 | 56,932 B | 0.47×2.40×0.93 | 482 | 4/2 |
| `stone-cairn-a9bf48.glb` | Stone Cairn / `stone-cairn-a9bf48` | Stone Cairn by Polyfork (https://polyfork.dev/asset/stone-cairn-a9bf48), CC BY 4.0 | 94,428 B | 1.00×1.37×1.00 | 805 | 4/2 |

Total GLB payload: 603,220 B (~0.58 MiB). Source GLB URLs are
`https://polyfork.dev/cdn/<id>.glb` for each id above (taken verbatim from
catalog.json `glb` fields). Kits: Nature & Forest (signpost, barrel, lantern
post), Cozy Farm (crate), Campground & Lake (campfire, tent), Medieval Village
(market stall), Alpine and Snow (cairn).

SHA-256:
- canvas-ridge-tent-f0df0d.glb `1397e9699dd15dd97c243f430b0de6333904fe019d2094cd9cf1fde682ae8f84`
- lantern-post-f47665.glb `959cfa52277b2fc3b7a43edddb9e50468d1d242043ecc949992c774b551f506f`
- market-stall-94937d.glb `2a9b8a125a77e430e28b6e292c589eeaca9519370d62b3861e94cda1472c28db`
- stone-cairn-a9bf48.glb `7ed5207104db9b7d947cc07f61c68f068507cc261164fc8a83ffaea4384c1569`
- stone-ring-campfire-8a0c6f.glb `e235821b0a322a5e5e6777c55a6b2bd8aaccf993274eb5f7d204fc5ceeae5ff6`
- trail-signpost-bd29a7.glb `60ae52b31cb81a6ad28169c5a2d9f73a9d6b1515956c73d95620f10516f194ff`
- wooden-barrel-ab50ca.glb `c5308391c0822d5e89653a52e2e21b86a53f748e77ee8063099422c94fff2758`
- wooden-crate-e46521.glb `a9d55c352f635a7c251c123c98c301f2681438af20cb2b8635cc9a8f85b995ac`

## Suggested placement / scale (all at scale 1.0 unless noted)

- **Trail Signpost** — at each hub exit and at road forks/cache points; boards
  are blank, so it reads as a waymarker without inventing place names/language.
  Rotate so boards point along/against the road.
- **Wooden Crate + Wooden Barrel** — resupply clusters at all three hubs;
  stack crates (0.6 m cubes stack cleanly), barrel pairs beside stalls/cabins.
  Crate is open-slatted (see contact sheet) — good for provision caches.
- **Stone-Ring Campfire** — rest station centrepiece at Northern hub (and
  optionally a mid-road camp). Has a baked `tick` flame animation; pair with
  an OmniLight3D. Flame tongues are separate nodes if you want to hide them
  and use particles instead.
- **Canvas Ridge Tent** — Northern camp / mid-road rest camp. Low (1.46 m) —
  reads as a traveler's tent next to cabins; guy ropes extend the footprint,
  keep ~0.5 m clearance. Door-flap `tick` animation included; lantern node
  inside.
- **Market Stall** — Mesoamerican Crossroads market row (1–3 copies, varied
  yaw). Detachable `crates` node (produce) can be hidden for an empty stall.
- **Lantern Post** — hub entrances and road-edge markers; hang point is
  offset in +Z (bbox z −0.47…0.47, post at back), so yaw it toward the road.
  Add OmniLight3D at the lantern head (~y 2.0).
- **Stone Cairn** — Andean highland road marker / summit objective marker.
  Snow-dusted top stones suit the high hub; at lower hubs it would look wintry.

## Style-clash warning (read before integrating)

These are clean flat-shaded low-poly props with saturated vertex colours and
**no textures**, while the existing Blender hubs use procedural PBR textures.
Side by side at close range they will read noticeably more "toy-like" than the
hubs. Mitigations: keep them as small dressing (not hero pieces), place in
shadowed/clustered spots, consider a material override tinting them slightly
desaturated/warmer, and check in a screenshot from gameplay camera distance
before committing. The market stall's red/cream striped awning is the most
saturated piece; the cairn's white snow caps are the brightest. The signpost,
barrel, crate, lantern post and tent are the safest fits.

## Method references (no assets taken)

- GeoAI Skills 0.4.1 (MIT, Muhammed Enes Duran): terrain-hydrology,
  network-accessibility-analysis, movement-trajectory, cartography-geoviz,
  mcda-suitability-analysis, geo-data-engineering — method only, see
  PROTOTYPE_NOTES.md.
- GameDev-Resources (link list): reference only, nothing downloaded.

## Polyfork v2 additions (iteration 2, 2026-12-26)

Ten more free low-poly GLBs from the public Polyfork catalog (plain HTTPS
catalog JSON + GLB only; no npm/npx, no `.mjs`). Mesh files CC BY 4.0:

- Grain Sack by Polyfork (https://polyfork.dev/asset/grain-sack-401d96), CC BY 4.0 — parcel/bundle item
- Pack Donkey by Polyfork (https://polyfork.dev/asset/pack-donkey-c69029), CC BY 4.0 — Crossroads pack animal (rigged Walk/Idle/Run)
- Forest Deer by Polyfork (https://polyfork.dev/asset/forest-deer-fe648d), CC BY 4.0 — northern forest ambient (rigged)
- Red Fox by Polyfork (https://polyfork.dev/asset/red-fox-5c3bc0), CC BY 4.0 — road-edge ambient (rigged)
- Goat by Polyfork (https://polyfork.dev/asset/goat-base), CC BY 4.0 — Andean ambient (rigged)
- Male Villager by Polyfork (https://polyfork.dev/asset/villager-40255c), CC BY 4.0 — villager/guide NPC (rigged Idle/Walk/Run)
- Merchant by Polyfork (https://polyfork.dev/asset/merchant-6f606b), CC BY 4.0 — market/guide NPC (rigged)
- Village Well by Polyfork (https://polyfork.dev/asset/village-well-f8e361), CC BY 4.0 — hub dressing
- Split-Rail Fence Run by Polyfork (https://polyfork.dev/asset/split-rail-fence-run-87da39), CC BY 4.0 — Northern fence
- Split-Log Bench by Polyfork (https://polyfork.dev/asset/split-log-bench-289780), CC BY 4.0 — viewpoints

SHA-256 (verified by scout): grain-sack `b22b989a…4437164`, pack-donkey
`617bff25…dda92d0`, forest-deer `5a6247d8…422aeb`, red-fox `d7984860…cf45641e`,
goat `38d7319b…add6`, villager `492af280…462`, merchant `ae9fe724…f076d`,
village-well `080e135a…cf8516`, fence `5fd55218…4986c0`, bench `62c8f1db…3d943da`.
Full hashes in staging scout credits. Generalized figures only; culturally
specific kits rejected per the design boundary.
- Townswoman by Polyfork (https://polyfork.dev/asset/townswoman-5aa87f), CC BY 4.0 — villager NPC (rigged)
- Older Woman with a Basket by Polyfork (https://polyfork.dev/asset/older-woman-with-a-basket-base), CC BY 4.0 — villager NPC (rigged)
