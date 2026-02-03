# Digital Twin Pro - Render Pipeline Documentation

## Version: 1.0.1+2 (CAD PAL Signed Release)
## Date: 2026-02-03

---

## Executive Summary

This document provides an extensive technical analysis of the rendering pipeline used in Digital Twin Pro, specifically addressing the Painter's Algorithm implementation, known visual issues, and recommended fixes.

---

## Table of Contents

1. [Architecture Overview](#architecture-overview)
2. [Current Painter's Algorithm Implementation](#current-painters-algorithm-implementation)
3. [Known Visual Issues](#known-visual-issues)
4. [Mathematical Analysis of the Centroid Paradox](#mathematical-analysis-of-the-centroid-paradox)
5. [Draw Order Specification](#draw-order-specification)
6. [Animation Frame Rendering](#animation-frame-rendering)
7. [Recommended Three-Pass Solution](#recommended-three-pass-solution)
8. [File References](#file-references)

---

## Architecture Overview

### Core Rendering Files

| File | Purpose |
|------|---------|
| `lib/engine/scene_renderer.dart` | Main CustomPainter for 3D scene |
| `lib/engine/projection_3d.dart` | 3D-to-2D projection utilities |
| `lib/engine/comet_trail_painter.dart` | Animation trails for swaps |
| `lib/engine/labels_overlay_painter.dart` | Tote labels (A1, B2, etc.) |
| `lib/widgets/digital_twin_canvas.dart` | Widget orchestration |

### Rendering Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                     SceneRenderer.paint()                        │
├─────────────────────────────────────────────────────────────────┤
│  1. Draw Floor (Runway + Base)                                   │
│  2. Draw Shadows (All objects projected to floor)                │
│  3. Build Unified Draw Queue (lumber + totes)                    │
│  4. Z-Sort Queue (Full 3D center transformation)                 │
│  5. Draw Queue (Back to Front)                                   │
│  6. Draw Ghost Boxes (Parking highlights)                        │
│  7. Draw Active Tote (Always on top during drag)                 │
└─────────────────────────────────────────────────────────────────┘
```

---

## Current Painter's Algorithm Implementation

### Location: `lib/engine/scene_renderer.dart` (Lines 53-78)

The current implementation uses a **Unified Painter's Algorithm** with full 3D center-based Z-sorting:

```dart
// PINPOINTED FIX: 2026-01-25 UNIFIED PAINTER'S ALGORITHM
// Strategy: Unified queue with full 3D center Z-sort

List<Box3D> drawQueue = [...lumber];
for (var tote in totes) {
  if (activeTote != null && tote.id == activeTote!.id) continue;
  if (tote.isGhost == true) continue; 
  drawQueue.add(tote);
}

// Z-Sort using 2026-01-25 stable logic: Full 3D center transformation
drawQueue.sort((a, b) {
  Vector3 ca = viewMat.transformed3(a.position + a.size / 2);
  Vector3 cb = viewMat.transformed3(b.position + b.size / 2);
  
  // Primary Sort: Depth (Z). Farthest (Positive Z) draws first.
  int cmp = cb.z.compareTo(ca.z); 
  if (cmp != 0) return cmp;
  
  // Secondary Sort: Height (Y). Smaller Y (Higher on screen) draws first.
  return ca.y.compareTo(cb.y);
});

for (var box in drawQueue) {
  _drawCube(canvas, box, viewMat, center);
}
```

### Sorting Logic Explanation

1. **Primary Sort (Z-Depth)**: Objects with larger Z values (farther from camera in view space) are drawn first
2. **Secondary Sort (Y-Height)**: When Z values are equal, objects with smaller Y (higher on screen) draw first
3. **Active Tote Override**: The currently dragged tote is excluded from the queue and drawn last (always on top)

---

## Known Visual Issues

### Issue: Left-Front Column Rendering Artifact

**Description**: In the provided screenshots, the left-front vertical post of the rack structure occasionally renders incorrectly relative to the totes. Specifically:

- The horizontal rack beams appear to "cut through" certain totes
- Z-fighting occurs where a beam passes through the middle of a tote
- This affects approximately 3 specific totes in the bottom-left region
- The issue is intermittent and depends on the exact camera angle

**Visual Evidence**: The rear rack structure is drawn OVER the front faces of specific totes, while all other elements render correctly.

### Root Cause Analysis

The issue stems from the **Centroid Paradox**: When comparing a tall/long rack beam against a small tote, the algorithm uses a single center point for depth calculation. This creates a mathematical failure when:

1. A beam spans multiple rows of totes vertically
2. The beam's center point falls at the same depth as certain tote centers
3. The secondary Y-sort cannot resolve the layering correctly because the beam's Y-range encompasses multiple totes

---

## Mathematical Analysis of the Centroid Paradox

### Current Depth Calculation

The depth `D` is calculated using the transformed center of each object:

```
D_object = viewMat.transformed3(position + size/2).z
```

For a **Rack Beam** spanning `Y ∈ [Y_bottom, Y_top]`:
- The center is at `Y_center = (Y_bottom + Y_top) / 2`
- This single value represents the entire beam

For **Totes** at different heights:
- `Tote_1` (top row): center at `Y_1`
- `Tote_2` (bottom row): center at `Y_2`
- Both should be "in front" of the rear beam

### The Paradox

When `D_beam ≈ D_tote` (approximately equal depths):

```
Logical Requirement: Tote_1 AND Tote_2 should both render in front of rear beam
Actual Behavior:     Beam "cuts through" because its single D cannot account 
                     for its full vertical extent
```

### Mathematical Formula

The depth comparison currently uses:

```
Order = cb.z.compareTo(ca.z)  // Primary
        OR ca.y.compareTo(cb.y)  // Secondary (tie-breaker)
```

This fails when a single object (beam) spans multiple depth planes that should contain different layering relationships.

---

## Draw Order Specification

### Current Draw Order for Box Faces

Location: `lib/engine/scene_renderer.dart` (Lines 384-386)

```dart
// PLATINUM FIX: DRAW ORDER
// Draw Back/Top/Sides FIRST, then Front LAST so photo is never covered
List<int> drawOrder = [4, 1, 3, 2, 5, 0]; // Back, Bottom, Left, Right, Top, FRONT
```

### Face Indices

| Index | Face | Description |
|-------|------|-------------|
| 0 | Front | Contains photo texture |
| 1 | Bottom | Hidden in normal mode |
| 2 | Right | Visible in ISO view |
| 3 | Left | Side face |
| 4 | Back | Hidden in normal mode |
| 5 | Top | Visible lid attachment |

### X-Ray Mode Behavior

When `box.isXrayMode = true`:
- Back (4) and Bottom (1) faces are shown
- All faces rendered with 40% opacity
- Emoji particles become visible inside the tote

---

## Animation Frame Rendering

### Drag Animation (Active Tote)

When a tote is being dragged:

1. **Exclusion**: Active tote is excluded from the main draw queue
2. **Ragdoll Physics**: Applied via rotation around the handle pivot point
3. **Final Draw**: Active tote drawn LAST (always on top)

```dart
if (activeTote != null) {
  _drawCube(canvas, activeTote!, viewMat, center, isDangling: true);
}
```

### Ghost Box Rendering

Ghost boxes (snap targets) are rendered in two phases:

1. **Parking Ghosts**: Rendered after the main queue
2. **Active Ghost**: Single snap target rendered separately

```dart
// Ghost boxes (parking highlights)
for (var box in totes) {
  if (box.isGhost == true) _drawCube(canvas, box, viewMat, center);
}

// ACTIVE GHOST: Draw the single active snap target
if (ghostBox != null) {
  _drawCube(canvas, ghostBox!, viewMat, center);
}
```

### Comet Trail Animation

The swap animation uses `CometTrailPainter` with:

- **History Buffer**: List of positions (newest first, oldest last)
- **Tapering Stroke**: 100% width at head, 10% at tail
- **Gradient Opacity**: 100% at head, 0% at tail
- **Bezier Smoothing**: Quadratic curves between history points

---

## Recommended Three-Pass Solution

### Proposed Architecture

To resolve the Centroid Paradox, implement a **Three-Pass Render Pipeline**:

```
┌─────────────────────────────────────────────────────────────────┐
│                    THREE-PASS RENDER PIPELINE                    │
├─────────────────────────────────────────────────────────────────┤
│  PASS 1 (Background Layer)                                       │
│  ├─ Rear Vertical Posts (Z_back > threshold)                     │
│  └─ Rear Horizontal Beams                                        │
├─────────────────────────────────────────────────────────────────┤
│  PASS 2 (Middle Layer - Dynamic)                                 │
│  ├─ All Totes (Z-sorted using current algorithm)                 │
│  ├─ Floor Orphans                                                │
│  └─ Particles/Effects                                            │
├─────────────────────────────────────────────────────────────────┤
│  PASS 3 (Foreground Layer)                                       │
│  ├─ Front Vertical Posts (Z_front < threshold)                   │
│  ├─ Front Horizontal Beams                                       │
│  └─ Active Dragged Tote                                          │
└─────────────────────────────────────────────────────────────────┘
```

### Implementation Strategy

1. **Classify Lumber**: Split rack components into `layerBack` and `layerFront` based on Z position
2. **Threshold Calculation**: Use `Z_threshold = rackDepth / 2` (center of rack)
3. **Explicit Layer Constants**: Replace calculated depth with logical layer assignment for rack beams

### Pseudocode

```dart
void paint(Canvas canvas, Size size) {
  // ... Floor and Shadows ...
  
  // PASS 1: Background (rear rack)
  List<Box3D> layerBack = lumber.where((b) => b.position.z > Z_threshold).toList();
  zSort(layerBack);
  for (var box in layerBack) _drawCube(canvas, box, viewMat, center);
  
  // PASS 2: Middle (totes)
  List<Box3D> layerMiddle = [...totes];
  zSort(layerMiddle);
  for (var box in layerMiddle) _drawCube(canvas, box, viewMat, center);
  
  // PASS 3: Foreground (front rack + active)
  List<Box3D> layerFront = lumber.where((b) => b.position.z <= Z_threshold).toList();
  zSort(layerFront);
  for (var box in layerFront) _drawCube(canvas, box, viewMat, center);
  
  if (activeTote != null) _drawCube(canvas, activeTote!, viewMat, center, isDangling: true);
}
```

### Risk Assessment

**CAUTION**: Implementing this change requires careful testing to avoid:
- Breaking the existing stable rendering for 95% of scenarios
- Introducing new edge cases at the layer boundaries
- Affecting floor tote rendering (currently working correctly)

---

## File References

### Primary Files

- `lib/engine/scene_renderer.dart` - Main render logic
- `lib/engine/projection_3d.dart` - 3D projection math
- `lib/widgets/digital_twin_canvas.dart` - Widget integration

### Animation Files

- `lib/engine/comet_trail_painter.dart` - Swap trail effects
- `lib/engine/labels_overlay_painter.dart` - Text overlays
- `lib/engine/photon_reward_system.dart` - Reward particles

### State Management

- `lib/models/inventory_state.dart` - Tote state management
- `lib/models/tote.dart` - Tote data model

---

## Conclusion

The current Painter's Algorithm implementation (2026-01-25 stable version) provides correct rendering for the majority of use cases. The identified left-front column issue is a known limitation of single-point depth sorting when applied to objects with vastly different spatial extents.

The recommended Three-Pass solution would resolve this issue by explicitly decoupling the rack structure from the tote rendering, but should be implemented with careful incremental testing to preserve the existing stable behavior.

---

*Documentation generated by CAD PAL Engineering Team*
*Digital Twin Pro v1.0.1+2*
