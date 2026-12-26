# Two-Car Crash Test Plan

Test level: **Collision Debris Test**  
Vehicles: two Gavril D15 pickups (`pickup`, configuration `d15_4wd_A`)  
Primary purpose: produce repeatable two-vehicle impacts for inspecting collision debris, part separation, fluid leaks, scrape marks, and post-impact vehicle positions.

## Current automated harness behavior

The level stages two trucks but keeps them parked until **Start crash** is pressed. When the start state begins, the harness applies an instant velocity of **90 km/h** with `applyClusterVelocityScaleAdd(-1, 0, ...)`, then applies full throttle:

- **Frontal driver-side**: both trucks receive opposing 90 km/h velocity vectors.
- **T-bone driver-side**: only the moving player truck receives 90 km/h; the target remains parked.

The trucks therefore do not drive away while they are being staged, but the crash run begins at high speed instead of waiting for normal acceleration. Exact impact speed can still vary slightly because full throttle remains active and BeamNG physics is not a fixed-speed cruise control.

## Repeatable crash tests

### 1. Frontal driver-side impact — automated

**Setup:** Select **Frontal** in the Collision Test Scenarios app, then press **Start crash**.

| Item | Value |
|---|---|
| Player start | `(0.65, -35, 1)`, facing north |
| Opponent start | `(-0.65, 35, 1)`, facing south |
| Initial speed | 90 km/h each |
| Intended contact | Offset frontal, driver-side to driver-side |

**Inspect:** front-frame deformation symmetry, debris spread ahead of each truck, coolant/oil release after engine damage, glass fragments, and whether either truck rotates into a secondary side impact.

### 2. T-bone driver-side impact — automated

**Setup:** Select **T-bone**, then press **Start crash**.

| Item | Value |
|---|---|
| Player start | `(0, -35, 1)`, facing north |
| Target position | `(0.8, 0, 1)`, facing west across the player's path |
| Initial speed | Player 90 km/h; target parked |
| Intended contact | Player front clip into the target's driver side near the cab |

**Inspect:** intrusion into the target cab, target rotation/lateral displacement, debris directionality, broken glass distribution on the struck side, and post-impact fluid pooling under the target.

### 3. Centered head-on impact — manual variation

Use the frontal test positions but remove the lateral offset so both centerlines are `x = 0`.

| Item | Value |
|---|---|
| Player start | `(0, -35, 1)`, facing north |
| Opponent start | `(0, 35, 1)`, facing south |
| Initial speed | 90 km/h each |
| Intended contact | Centered bumper-to-bumper |

**Inspect:** compare against Test 1. Expect more straight-line crush, less post-impact rotation, and a tighter central debris field. This is the baseline for symmetric structural deformation.

### 4. Rear-end impact into a stationary truck — manual variation

Align both trucks north on the same centerline.

| Item | Value |
|---|---|
| Player start | `(0, -35, 1)`, facing north |
| Target position | `(0, 0, 1)`, facing north and parked |
| Initial speed | Player 90 km/h; target parked |
| Intended contact | Player front into target rear |

**Inspect:** rear-frame crush, bed/tailgate debris, forward displacement of the target, underride or override behavior, and whether the target develops fluid leaks after being pushed.

### 5. Offset rear-end impact — manual variation

Use the same rear-end geometry as Test 4, but move the player approximately `0.7 m` to the driver's side of the target centerline.

| Item | Value |
|---|---|
| Player start | `(0.7, -35, 1)`, facing north |
| Target position | `(0, 0, 1)`, facing north and parked |
| Initial speed | Player 90 km/h; target parked |
| Intended contact | Player driver-side front corner into target passenger-side rear corner |

**Inspect:** asymmetric crush, target yaw, corner debris concentration, and whether one rear wheel or suspension corner sheds more fragments than the other.

### 6. High-speed side swipe — manual variation

Place the trucks parallel in adjacent lanes, both facing north.

| Item | Value |
|---|---|
| Player start | `(0.8, -35, 1)`, facing north |
| Opponent start | `(-0.8, -20, 1)`, facing north |
| Initial speed | Both near 90 km/h, with the rear truck slightly faster if manual control allows |
| Intended contact | Side-to-side glancing impact as the rear truck catches up |

**Inspect:** long scrape traces, mirror/glass debris, side-panel detachment, and whether the scrape evidence remains aligned with the direction of travel instead of appearing as a round impact splatter.

### 7. Rollover follow-up impact — manual variation

First roll the player truck using the one-sided roll ramp near `(-71.2, 25)`. After it comes to rest, use the second truck as a low-speed follow-up impactor.

| Item | Value |
|---|---|
| Rollover vehicle | One D15, rolled with the narrow ramp |
| Follow-up vehicle | Second D15, manually driven into the wreck |
| Initial speed | Manual; begin around 30–50 km/h for the follow-up hit |
| Intended contact | Secondary impact against roof, side, or exposed underside |

**Inspect:** roof-scrape continuity, fresh debris generated by the second hit, fluid spread after the vehicle is already inverted, and whether roof/contact evidence changes when the wreck is moved.

## Suggested test record

For each run, record:

1. Test number and any position/speed deviation.
2. Approximate impact speed shown by the game.
3. Impact orientation and first contact point.
4. Final resting positions and headings.
5. Large debris locations relative to the vehicles.
6. Fluid type, first visible leak time, and final pool shape.
7. Scrape/glass/debris artifacts that look physically wrong.

Repeat each test at least twice. BeamNG soft-body outcomes are intentionally variable, so single-run differences are not automatically defects.
