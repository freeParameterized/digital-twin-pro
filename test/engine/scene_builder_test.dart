import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

import 'package:free_inventory_management_system/engine/projection_3d.dart';
import 'package:free_inventory_management_system/engine/scene_builder.dart';
import 'package:free_inventory_management_system/models/tote.dart';

const double inch = 25.4;

void main() {
  const dims = RackDimensions(rows: 5, cols: 5);

  group('RackDimensions', () {
    test('matches the legacy rack formulas', () {
      expect(dims.height, closeTo(5 * 18 * inch + 10 * inch, 1e-9));
      expect(dims.depth, closeTo(32 * inch, 1e-9));
      expect(dims.width, closeTo(5 * (20 * inch + 1.5 * inch) + 1.5 * inch, 1e-9));
      expect(dims.floorY, closeTo(dims.height + 200.0, 1e-9));
    });

    test('slot position is top-front-left of the tote', () {
      final p = RackDimensions.slotPosition(2, 3);
      expect(p.x, closeTo(3 * (20 * inch + 1.5 * inch) + 1.5 * inch, 1e-9));
      expect(p.y, closeTo(2 * 18 * inch + 100 + 3.5 * inch, 1e-9));
      expect(p.z, 0);
    });

    test('tote size matches Tote.defaultSize', () {
      expect(RackDimensions.toteSize(), Tote.defaultSize);
    });
  });

  group('buildRackLumber', () {
    final lumber = buildRackLumber(dims, frameColor: const Color(0xFF111111), postColor: const Color(0xFF222222));

    test('has four posts and (cols + 1) beams per row', () {
      expect(lumber.length, 4 + 5 * (5 + 1));
      final posts = lumber.where((b) => b.size.y > b.size.z * 2).toList();
      expect(posts.length, 4);
      expect(posts.every((b) => b.color == const Color(0xFF222222)), isTrue);
      expect(lumber.skip(4).every((b) => b.color == const Color(0xFF111111)), isTrue);
    });

    test('posts sit on the four rack corners with full height', () {
      final corners = lumber.take(4).map((b) => (b.position.x, b.position.z)).toSet();
      expect(corners, {(0.0, 0.0), (dims.width, 0.0), (0.0, dims.depth), (dims.width, dims.depth)});
      expect(lumber.take(4).every((b) => b.size.y == dims.height), isTrue);
    });

    test('beams run the rack depth at each column divider', () {
      final first = lumber[4];
      expect(first.position, Vector3(0, 100, 0));
      expect(first.size, Vector3(1.5 * inch, 3.5 * inch, dims.depth));
      final lastRowFirst = lumber[4 + 4 * 6];
      expect(lastRowFirst.position.y, closeTo(4 * 18 * inch + 100, 1e-9));
    });
  });

  group('toteTargetPosition', () {
    test('rack tote lands in its slot', () {
      final t = Tote(id: 'a', row: 1, col: 2);
      expect(toteTargetPosition(t, dims), RackDimensions.slotPosition(1, 2));
    });

    test('floor tote uses orphan coordinates and sits on the floor', () {
      final t = Tote(id: 'f', row: -1, col: -1, orphanX: 300, orphanZ: -900);
      final p = toteTargetPosition(t, dims);
      expect(p.x, 300);
      expect(p.y, closeTo(dims.floorY - 15 * inch, 1e-9));
      expect(p.z, -900);
    });

    test('floor tote falls back to column X and default Z', () {
      final t = Tote(id: 'f', row: -1, col: 2);
      final p = toteTargetPosition(t, dims);
      expect(p.x, closeTo(2 * (20 * inch + 1.5 * inch) + 1.5 * inch, 1e-9));
      expect(p.z, -1000.0);
    });

    test('orphanY is height above the floor', () {
      final t = Tote(id: 'f', row: -1, col: 0, orphanX: 0, orphanY: 500, orphanZ: -1000);
      expect(toteTargetPosition(t, dims).y, closeTo(dims.floorY - 500, 1e-9));
    });
  });

  group('colour resolution', () {
    const defaultBody = Color(0xFF212121);
    const defaultLid = Color(0xFFFFEB3B);

    test('debug cyan rack tote gets the theme body colour', () {
      final t = Tote(id: 'a', row: 0, col: 0, bodyColor: const Color(0xFF00FFFF));
      expect(resolveBodyColor(t, defaultBody), defaultBody);
      final m = Tote(id: 'b', row: 0, col: 0, bodyColor: const Color(0xFF00BCD4));
      expect(resolveBodyColor(m, defaultBody), defaultBody);
    });

    test('debug cyan floor tote keeps its colour', () {
      final t = Tote(id: 'a', row: -1, col: 0, bodyColor: const Color(0xFF00FFFF));
      expect(resolveBodyColor(t, defaultBody), const Color(0xFF00FFFF));
    });

    test('ordinary colours pass through', () {
      final t = Tote(id: 'a', row: 0, col: 0, bodyColor: const Color(0xFF1565C0), lidColor: const Color(0xFFFFFFFF));
      expect(resolveBodyColor(t, defaultBody), const Color(0xFF1565C0));
      expect(resolveLidColor(t, defaultLid), const Color(0xFFFFFFFF));
    });

    test('white lid on debug cyan body gets the theme lid colour', () {
      final t = Tote(id: 'a', row: 0, col: 0, bodyColor: const Color(0xFF00FFFF), lidColor: const Color(0xFFFFFFFF));
      expect(resolveLidColor(t, defaultLid), defaultLid);
    });
  });

  group('boxes', () {
    test('buildToteBox copies tote look and marks floor totes orphaned', () {
      final t = Tote(id: 'x', row: -1, col: 0, orphanX: 10, orphanZ: -800, style: 'trapezoid', isXrayMode: true);
      final box = buildToteBox(
        t,
        toteTargetPosition(t, dims),
        bodyColor: const Color(0xFF123456),
        lidColor: const Color(0xFF654321),
        displayAlias: 'F1',
        isSelected: true,
        particles: const [],
      );
      expect(box.id, 'x');
      expect(box.isOrphaned, isTrue);
      expect(box.isSelected, isTrue);
      expect(box.isXrayMode, isTrue);
      expect(box.style, 'trapezoid');
      expect(box.displayAlias, 'F1');
      expect(box.size, RackDimensions.toteSize());
      expect(box.tapeAngles, same(t.tapeAngles));
    });

    test('applyToteAppearance updates a reused box without moving it', () {
      final t = Tote(id: 'x', row: 1, col: 1, style: 'box');
      final box = Box3D(position: Vector3(1, 2, 3), size: RackDimensions.toteSize(), color: const Color(0xFF000000), id: 'x');
      applyToteAppearance(box, t,
          bodyColor: const Color(0xFF123456),
          lidColor: const Color(0xFF654321),
          displayAlias: 'B2',
          isSelected: false,
          particles: const []);
      expect(box.position, Vector3(1, 2, 3));
      expect(box.color, const Color(0xFF123456));
      expect(box.lidColor, const Color(0xFF654321));
      expect(box.displayAlias, 'B2');
      expect(box.isOrphaned, isFalse);
    });

    test('empty slot ghost has no id and is a ghost in its slot', () {
      final g = buildEmptySlotGhost(3, 4,
          bodyColor: const Color(0x80112233), lidColor: const Color(0xFF445566), style: 'trapezoid', displayAlias: 'D5');
      expect(g.id, isNull);
      expect(g.isGhost, isTrue);
      expect(g.isOrphaned, isFalse);
      expect(g.position, RackDimensions.slotPosition(3, 4));
      expect(g.style, 'trapezoid');
    });

    test('particleDataFor copies particle positions', () {
      final t = Tote(id: 'p', row: 0, col: 0, emojis: '🔋⚡');
      t.initParticles(t.emojis);
      final data = particleDataFor(t);
      expect(data.length, t.particles.length);
      for (var i = 0; i < data.length; i++) {
        expect(data[i].char, t.particles[i].char);
        expect(data[i].pos, t.particles[i].pos);
        expect(identical(data[i].pos, t.particles[i].pos), isFalse);
      }
    });
  });
}
