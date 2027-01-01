# v0.7.5 visual preview, pass 2

The visual preview was approved for release as 0.7.5. Save format, collisions,
economy and driving parameters are unchanged. Publication is gated by the
protected main-branch Android workflow and the exact `[release v0.7.5]` marker.

## Actual geometry changes

- Original compound-surface classic fastback body with shaped waist, hood crown,
  rolled sills, sculpted wheel arches, curved roof and swept rear pillars.
- Bowed front/rear glass over a real hollow cabin: seats, headrests, dashboard,
  steering wheel, gauges, door liners and centre tunnel. Chrome/rubber surrounds,
  inset handles, mirrors and parked wipers are geometry, not painted decals.
- Twin recessed round headlights and a different, prismatic rectangular rear
  light assembly. Brake light control, restoration, paint, rims, aero and
  suspension still use the existing equipment system.
- Corrosion is concentrated at sills and wheel arches rather than large dark
  stripes across the entire paint surface. The clean/restored modes remain.
- Alpine/winter near-field conifers have radial bough geometry and a new original
  512px needle texture. Distant trees retain the cheaper existing atlas.
- Chalets have individual foundation courses, wood courses, dormers, shelters,
  roof rafters, eaves, shutters and broken-up snow caps.
- Japanese roofs have curved segmented slopes, raised tile runs and tile ends;
  siding and foundation courses have physical relief.
- Eight existing CC0 PBR materials and their attribution remain in ASSETS.md.
  No downloaded car model or manufacturer identity is used.

## Bounds and rendering costs

The wheel centres remain x=+/-0.861, y=0.348, z=+/-1.39. No collision or gameplay
bounds were enlarged. The player car has 82,956 submitted vertices / 41,478
triangles across nine mesh surfaces, including all four wheels and trim. The
main painted shell has 18,848 vertices in one surface. These are geometry
counts, not FPS measurements.

Maximum vertices in one cached route template: Alpine 168,960; Winter 124,376;
Japan 201,644. These are not totals for the entire visible world. Existing
streaming, culling and batched surfaces remain. Near-field trees are bounded
below 1,800 vertices each, and their texture uses mipmaps/alpha coverage.

## Verification

Local Godot 4.8 headless suites passed after the final geometry change:
`drive_test`, `routes_test`, `garage_test`, `audio_test`, `crash_test`, `pbr_test`.
No script/shader errors appeared in those logs or the graphical capture log.
The PBR suite additionally asserts curved glass, original wheel hardpoints,
finite body bounds, a body vertex budget and bounded branch geometry.

`godot --path project --script ../qa/visual_v075.gd` captures the real game scene
on a graphical display. Front/rear images use a closer QA camera; route images
use the gameplay view. It does not modify the player's saved profile. The final
local images were captured using GL Compatibility on software Mesa, not on a
physical Android phone. They are not generated mockups or retouched images.

The existing Android CI builds the actual APK and exercises launch, garage,
driving, equipment persistence, all routes and the isolated crash sequence.
Check the Actions run for this commit for its result and Android-checks images.
A POCO X6 Pro hardware performance/thermal test is still required; 60 FPS is a
target, not a verified claim. The release job publishes only after the full Android gate passes.
