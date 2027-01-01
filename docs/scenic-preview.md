# Scenic endless road preview

The initial realism pass is the base. This changes route generation and the
matching scenery only; the latest HUD, vehicle model, garage, controls,
ledger, traffic and collision code are not changed by this commit.

- A deterministic cubic B-spline still drives road/terrain vertices, the car,
  traffic and camera. The original start knots are intentionally retained for
  reliable launch and existing collision tests. Subsequent incommensurate
  long waves add sweeping bends, sustained climbs and descents, not accumulated
  random offsets or infinitely growing world coordinates. All three routes
  have distinct amplitudes/periods. The road remains forward-moving in z;
  these are driveable sweeping bends, not reverse-heading hairpins.
- A recurring planned landscape sequence alternates woods, open hillsides,
  rocky cuttings and mountain landmarks instead of repeating identical forests.
  Terrain heights at both ends of each template are compatible; roadside
  vegetation is placed on the same sampled terrain height.
- Alpine and Winter have a true bridge beginning 216 m from the start, and
  subsequent recurring crossings. The 68 m deck is continuous with the road;
  a transverse valley has a riverbed ~14 m below the road, running water,
  concrete abutments/pier bents, edge girders and a steel through-arch.
  Meandering banks extend into the distant slopes with grounded rocks and
  vegetation; the water uses restrained ripples rather than bright striping.
  Its overhead crossbars are above normal vehicle geometry. The original
  guardrails and collision limits remain intact. No flat textured bridge decal.
- Japan changes from dense traditional streets to sparse rural houses,
  open roadside shoulders, irrigation channels and raised planted field rows,
  before returning to the town. The sidewalk transitions at both seams.
- Exact polynomial extrema enlarge per-slot culling bounds to match the actual
  vertex deformation. Snow/petals follow the real moving car coordinates;
  distant mountains track the broader road and altitude without clipping it.
- All new geometry is original and baked into the existing scenery/terrain
  surfaces. The existing texture/material assets and licenses are unchanged.
  Water uses a narrow dedicated vertex-colour material ID and cheap procedural
  normal ripples, not a new scene node or screen-space rendering pass.

## Measured local verification

`Godot 4.8` headless, original unchanged six suites: drive, routes, garage,
audio, crash and PBR — PASS. The unchanged 20 km run reached 20,000.6 m in
402.4 simulated s, 0 edge frames, 0 hits, 91 lane changes, max lane deviation
0.94 m. The existing 193 live node count and ten-sector pool stayed bounded.
The original 2 km route tests also passed without weakening their assertions.

`qa/scenic_test.gd` verifies 2,000 sectors per route for deterministic templates,
C2 spline joins, exact deformed bounds, terrain seams, water, bridge piers/arch,
scene graph budget and real touch-driven traversal. Measured generated-profile
ranges (excluding the preserved start):

| Route | Lateral span | Height span | Maximum grade | Maximum tangent | Max template vertices |
| --- | ---: | ---: | ---: | ---: | ---: |
| Alpine | 137.93 m | 30.56 m | 6.63% | 0.257 | 237,909 |
| Winter | 130.22 m | 35.50 m | 7.40% | 0.257 | 130,880 |
| Japan | 58.71 m | 18.88 m | 4.20% | 0.154 | 210,188 |

The bridge has actual riverbed, water, support and arch vertices in each
relevant terrain/furniture batch, and its approach at both ends matches the
ordinary terrain seam. The original specialized test drove Alpine 1,182.2 m, Winter 294.2 m and
Japan 397.4 m through the new features without a hit. The final focused test
selected the most visible bend by deviation from the road tangent, at 895 m,
and drove through to 942.1 m without a hit. The proven spline profile was
retained; sharper trial profiles that caused edge contacts were rejected.

Run the test with real graphical output using:

```
godot --path project --script ../qa/scenic_test.gd -- --capture
```

Images appear in `build/scenic-visual-final/`. Add `--focus` after `--capture`
for only the bridge and curve images. The external bridge and curve-overview cameras are QA-only views of the same
live scene; other captures use the ordinary gameplay camera.
The cloud uses OpenGL Compatibility on software Mesa. The focused graphical
run reported two texture cleanup warnings at renderer shutdown, after all
captures and SCENIC_TEST_OK; no script or shader compilation error occurred.
Android/Vulkan and
physical POCO X6 Pro FPS/thermal validation remain an independent gate.
