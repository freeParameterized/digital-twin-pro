// End-to-end (offscreen) test of the AI organizer merge in the real overlay:
// Apply -> vortex/smash/collapse -> bobbing hover -> grab + drag + dock (or
// AI auto-place) -> data applied -> totes handed back -> real undo.
// Also: Skip mid-vortex writes nothing.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart' as v;

import 'package:free_inventory_management_system/engine/organizer_vfx/hover_motion.dart';
import 'package:free_inventory_management_system/engine/organizer_vfx/merge_session.dart';
import 'package:free_inventory_management_system/engine/projection_3d.dart';
import 'package:free_inventory_management_system/engine/scene_builder.dart';
import 'package:free_inventory_management_system/models/instruction_step.dart';
import 'package:free_inventory_management_system/models/inventory_state.dart';
import 'package:free_inventory_management_system/models/tote.dart';
import 'package:free_inventory_management_system/widgets/ai_organizer_overlay.dart';

const zoom = 0.11;
const screen = Size(800, 600);
final center = Offset(screen.width / 2 - 140, 60.0);
final view = Projection3D.getFrontMatrix();

InventoryState makeState() {
  final s = InventoryState()
    ..gridRows = 5
    ..gridCols = 5
    ..enableAudio = false
    ..enableVibration = false
    ..autoUpdateQrLocationsOnMove = false;
  s.allTotes
    ..clear()
    ..addAll([
      Tote(id: 'DONOR000', row: 0, col: 1, itemQuantities: {'Hammer': '1', 'Pliers': '2'}, emojis: '🔨'),
      Tote(id: 'SURVIV00', row: 2, col: 3, itemQuantities: {'Wrench': '3'}),
      Tote(id: 'OTHER000', row: 4, col: 0, itemQuantities: {'Hats': '4'}),
    ]);
  return s;
}

InstructionStep mergeStep() => InstructionStep(
      id: 'ai_step_0',
      actionType: ActionType.merge,
      sourceId: 'DONOR000',
      targetId: 'SURVIV00',
      sourceLabel: 'B5',
      targetLabel: 'D3',
      description: 'Tools together',
      sourceRow: 0,
      sourceCol: 1,
      targetRow: 2,
      targetCol: 3,
      dockRow: 4,
      dockCol: 2,
      weightClass: WeightClass.heavy,
      visualMetadata: VisualMetadata(
        launchPoint: RackDimensions.slotPosition(0, 1),
        landingPoint: RackDimensions.slotPosition(2, 3),
        landingAngle: 45,
        lidOffsetX: 0,
        lidOffsetZ: 0,
        lidFaceUp: true,
        randomSeed: 5,
      ),
    );

class Harness {
  final InventoryState state = makeState();
  Set<String> hidden = {};
  final applied = <InstructionStep>[];
  final undone = <InstructionStep>[];
  final Map<String, List<Tote>> snaps = {};

  Widget build() => MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: screen),
          child: Scaffold(
            body: AiOrganizerOverlay(
              steps: [mergeStep()],
              inventoryState: state,
              viewMatrix: view,
              zoom: zoom,
              screenCenter: center,
              onComplete: (_) {},
              onCancel: () {},
              onHiddenTotesChanged: (ids) => hidden = ids,
              onExecuteStep: (step, meta) async {
                // Mirrors the canvas' apply for a merge.
                snaps[step.id] = [for (final t in state.allTotes) InventoryState.snapshotTote(t)];
                final donor = state.allTotes.firstWhere((t) => t.id == step.sourceId);
                final survivor = state.allTotes.firstWhere((t) => t.id == step.targetId);
                final merged = await state.mergeTotes(survivor, donor);
                if (merged != null && step.hasDock) await state.moveTote(merged, step.dockRow!, step.dockCol!);
                applied.add(step);
              },
              onUndoStep: (step) async {
                undone.add(step);
                final s = snaps.remove(step.id);
                if (s != null) await state.restoreTotes(s);
              },
            ),
          ),
        ),
      );

  Tote? tote(String id) {
    for (final t in state.allTotes) {
      if (t.id == id) return t;
    }
    return null;
  }
}

Future<void> pumpFor(WidgetTester tester, double seconds) async {
  final n = (seconds * 60).round();
  for (int i = 0; i < n; i++) {
    await tester.pump(const Duration(microseconds: 16667));
  }
}

Offset project(v.Vector3 w) => Projection3D.project(w, view, zoom, center);

void main() {
  // No database here: widget tests run on a fake clock, so real I/O would
  // never finish. Saves fail fast and are logged (see _persistInBackground).
  testWidgets('merge: grab, drag to another slot, dock, then undo', (tester) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = Harness();
    await tester.pumpWidget(h.build());

    await tester.tap(find.text('APPLY'));
    await pumpFor(tester, 0.5);
    expect(h.hidden, {'DONOR000', 'SURVIV00'}); // proxies replace the real totes
    expect(find.text('Merging...'), findsOneWidget);
    expect(find.text('PLACE NOW'), findsOneWidget);

    await pumpFor(tester, 3.0); // vortex, smash, collapse, into the hover
    expect(find.textContaining('Grab it to place'), findsOneWidget);
    expect(find.text('LET AI PLACE'), findsOneWidget);
    expect(h.applied, isEmpty, reason: 'nothing is written before the dock');

    // Grab the hovering tote near its mooring point and drag it onto (1,4).
    final mooring = mooringFor(MergeSession.slotCenter(4, 2), RackDimensions.toteSize());
    final start = project(mooring);
    final end = project(MergeSession.slotCenter(1, 4));
    final gesture = await tester.startGesture(start);
    await pumpFor(tester, 0.05);
    for (int i = 1; i <= 12; i++) {
      await gesture.moveTo(Offset.lerp(start, end, i / 12)!);
      await pumpFor(tester, 0.03);
    }
    expect(find.text('Release to dock here'), findsOneWidget);
    await gesture.up();
    await pumpFor(tester, 1.0); // dock flight + apply

    expect(h.applied, hasLength(1));
    expect(h.applied.single.dockRow, 1);
    expect(h.applied.single.dockCol, 4);
    expect(h.tote('DONOR000'), isNull, reason: 'old tote destroyed');
    final s = h.tote('SURVIV00')!;
    expect((s.row, s.col), (1, 4));
    expect(s.itemQuantities.keys, containsAll(['Wrench', 'Hammer', 'Pliers']));
    expect(h.hidden, isEmpty, reason: 'real totes handed back');

    // The completion card offers UNDO for the final step; it really
    // restores both totes.
    expect(find.text('CLOSE'), findsOneWidget);
    await tester.tap(find.text('UNDO').last);
    await pumpFor(tester, 0.2);
    expect(h.undone, hasLength(1));
    expect(h.tote('DONOR000'), isNotNull);
    expect((h.tote('DONOR000')!.row, h.tote('DONOR000')!.col), (0, 1));
    expect((h.tote('SURVIV00')!.row, h.tote('SURVIV00')!.col), (2, 3));
    expect(h.tote('SURVIV00')!.itemQuantities.keys, ['Wrench']);
    await pumpFor(tester, 0.5);
  });

  testWidgets('merge: no interaction, AI places it in the recommended slot', (tester) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = Harness();
    await tester.pumpWidget(h.build());
    await tester.tap(find.text('APPLY'));
    await pumpFor(tester, 3.0 + 3.5);
    expect(h.applied, isEmpty, reason: 'still waiting inside the 4 s countdown');
    await pumpFor(tester, 1.4);
    expect(h.applied, hasLength(1));
    final s = h.tote('SURVIV00')!;
    expect((s.row, s.col), (4, 2), reason: 'heavy merged tote docks on the bottom shelf');
    expect(h.hidden, isEmpty);
  });

  testWidgets('merge: Skip mid-vortex writes nothing and gives the totes back', (tester) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = Harness();
    await tester.pumpWidget(h.build());
    await tester.tap(find.text('APPLY'));
    await pumpFor(tester, 1.0);
    await tester.tap(find.text('SKIP'));
    await pumpFor(tester, 0.3);
    expect(h.applied, isEmpty);
    expect(h.tote('DONOR000'), isNotNull);
    expect((h.tote('SURVIV00')!.row, h.tote('SURVIV00')!.col), (2, 3));
    expect(h.hidden, isEmpty);
  });
}
