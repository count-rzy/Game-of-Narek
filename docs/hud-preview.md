# HUD preview — realism pass

A compact motorsport instrument treatment using Godot's existing CanvasItem
renderer. This is a HUD-only change, based on `f73ad76` on the realism branch.
Garage, world geometry, rendering settings, economy, audio, driving and crash
behaviour are not changed.

- Chamfered, translucent status strips and small steering/pedal plates leave
  more of the road visible, while preserving the original 1280×720 hit targets.
- Pressed faces ease inward and use a colour rail/accent. The easing state has
  no influence on input, physics or wallet. Pause/focus changes clear presses.
- A 36-mark tachometer follows `Motion.revs`, the simulator's actual normalized
  value, with speed from `Motion.speed` and gear from `Motion.gear`. Since the
  drivetrain does not model crank RPM, the text honestly shows a percent.
- The startup instruction sits beside the controls rather than across the car.
  Dark translucent faces improve contrast on snow. Russian labels remain.
- Pause/finish/repair actions retain their original nominal positions; the
  result/pause panel can scale inward to accommodate smaller safe areas.
- Instrument numerals use an unmodified Barlow Condensed Bold font under OFL
  1.1 (full license and attribution in `project/ui/fonts/` and ASSETS.md).

## Verification

Existing Godot 4.8 suites (drive, routes, garage, audio, crash, PBR) and the
new HUD suite have passed in the cloud. The latter uses the real entry scene,
real simulation and input events: nominal hit rectangles, safe-area insets,
multitouch, press/release, actual gear and revs, braking, pause/resume, result,
return to garage and fresh instrumentation across routes. It is now also
included in the existing Android CI gate.

To reproduce the screenshots on a graphical display:

```
godot --path project --script ../qa/hud_test.gd -- --capture
```

Captured frames land in `build/hud-visual-final/`. No profile is written. These
are rendered game frames, not a design mock-up. Cloud graphical review uses
OpenGL Compatibility on software Mesa; Android/Vulkan and physical POCO
performance still require a separate run of the new HUD build.
