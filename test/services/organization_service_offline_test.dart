import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:free_inventory_management_system/models/instruction_step.dart';
import 'package:free_inventory_management_system/models/inventory_state.dart';
import 'package:free_inventory_management_system/models/tote.dart';
import 'package:free_inventory_management_system/services/organization_service.dart';

void main() {
  setUpAll(() => dotenv.testLoad(fileInput: '')); // no GEMINI_API_KEY

  test('no API key: offline smart sort, never removes, slots + visuals set', () async {
    final state = InventoryState()
      ..gridRows = 4
      ..gridCols = 3;
    final totes = [
      Tote(id: 'T1000000', row: 0, col: 0, itemQuantities: {'Hammer': '1', 'Pliers': '1'}),
      Tote(id: 'T2000000', row: 1, col: 2, itemQuantities: {'Wrench set': '1'}),
      Tote(id: 'P0000000', row: 0, col: 2, itemQuantities: {'Paint gallon': '2', 'Primer': '1'}),
      Tote(id: 'E0000000', row: 2, col: 0),
    ];
    final steps = await OrganizationService().generateInstructionSteps(totes, state: state);
    expect(steps, isNotEmpty);
    expect(steps.where((s) => s.actionType == ActionType.remove), isEmpty);
    for (final s in steps) {
      expect(s.visualMetadata, isNotNull);
      expect(s.sourceRow, isNotNull);
      if (s.actionType == ActionType.merge) {
        expect(s.targetId, isNotNull);
        expect(s.hasDock, isTrue);
      } else {
        expect(s.targetRow, isNotNull);
      }
    }
    final paint = steps.firstWhere((s) => s.sourceId == 'P0000000');
    expect(paint.targetRow, 3, reason: 'heavy paint goes to the bottom shelf (row 3 of 4)');
  });
}
