// Spanish smoke tests for the screens/widgets that can be pumped without a
// database or Firebase. Phone-sized (412x915); asserts Spanish text shows and
// nothing overflows.
//
// Not pumped here (need Firebase, a database or platform plugins):
// AiAccountPanel (FirebaseAuth.instance), ProfileScreen (AuthService),
// SettingsScreen, ProjectScreen, ExportScreen (ProjectManager), InventorySheet
// (AuthService + speech), VocalQuantitiesDialog (speech plugin), ArViewScreen.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:free_inventory_management_system/engine/projection_3d.dart';
import 'package:free_inventory_management_system/engine/scene_builder.dart';
import 'package:free_inventory_management_system/l10n/l10n.dart';
import 'package:free_inventory_management_system/models/instruction_step.dart';
import 'package:free_inventory_management_system/models/tote.dart';
import 'package:free_inventory_management_system/widgets/ai_organizer_overlay.dart';
import 'package:free_inventory_management_system/models/inventory_state.dart';
import 'package:free_inventory_management_system/screens/console_screen.dart';
import 'package:free_inventory_management_system/services/debug_logger.dart';
import 'package:free_inventory_management_system/services/review_service.dart';
import 'package:free_inventory_management_system/widgets/first_run_tutorial_overlay.dart';
import 'package:free_inventory_management_system/widgets/guest_mode_tip.dart';
import 'package:free_inventory_management_system/widgets/tutorial_dialog.dart';
import 'package:free_inventory_management_system/widgets/vocal_quantities_dialog.dart';

Widget app(Widget home) => MaterialApp(
      locale: const Locale('es'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 915);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('console screen in Spanish', (tester) async {
    phone(tester);
    DebugLogger().clear();
    await tester.pumpWidget(app(ChangeNotifierProvider.value(value: DebugLogger(), child: const ConsoleScreen())));
    await tester.pump();
    expect(find.text('CONSOLA DEL SISTEMA'), findsOneWidget);
    expect(find.text('NO HAY REGISTROS DEL SISTEMA'), findsOneWidget);
    expect(find.text('Escribe un comando (debug, clear, help)...'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'nonsense');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.textContaining('COMANDO NO VÁLIDO'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guest tip in Spanish', (tester) async {
    phone(tester);
    Widget tip(bool expanded, bool more) => app(Scaffold(
          body: Stack(children: [
            GuestModeTip(
              expanded: expanded,
              showMore: more,
              onBulbTap: () {},
              onFillTestData: () {},
              onMore: () {},
              onDismiss: () {},
            ),
          ]),
        ));
    await tester.pumpWidget(tip(true, true));
    await tester.pump();
    expect(find.text('Demo para invitados'), findsOneWidget);
    expect(find.text('Llenar con datos de prueba'), findsOneWidget);
    expect(find.text('Menos'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(tip(false, false));
    await tester.pump();
    expect(find.text('Toca'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tutorial dialog in Spanish, both pages', (tester) async {
    phone(tester);
    final state = InventoryState();
    await tester.pumpWidget(app(Builder(
      builder: (c) => Scaffold(body: TextButton(onPressed: () => TutorialDialog.show(c, state), child: const Text('open'))),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('NOTACIÓN DE SUBÍNDICES'), findsOneWidget);
    expect(find.text('SIGUIENTE'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('SIGUIENTE'));
    await tester.pumpAndSettle();
    expect(find.text('CONSEJOS Y TRUCOS PRO'), findsOneWidget);
    expect(find.text('ORGANIZADOR CON IA'), findsOneWidget);
    expect(find.text('TERMINAR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first-run walkthrough overlay in Spanish', (tester) async {
    phone(tester);
    final state = InventoryState();
    await tester.pumpWidget(app(Scaffold(
      body: FirstRunTutorialOverlay(state: state, child: const SizedBox.expand()),
    )));
    await tester.pump();
    expect(find.text('RECORRIDO DE FUNCIONES'), findsOneWidget);
    expect(find.text('Paso 1 de 5'), findsOneWidget);
    expect(find.text('Agregar inventario'), findsOneWidget);
    expect(find.text('No volver a mostrar'), findsOneWidget);
    expect(find.text('SIGUIENTE'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('SIGUIENTE'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Paso 2 de 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rating dialog in Spanish', (tester) async {
    phone(tester);
    ReviewService.resetSession();
    await tester.pumpWidget(app(Builder(
      builder: (c) => Scaffold(body: TextButton(onPressed: () => ReviewService.showRatingDialog(c), child: const Text('open'))),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('¿Te gusta Digital Twin?'), findsOneWidget);
    expect(find.text('DESPUÉS'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.star_border).first);
    await tester.pump();
    expect(find.text('😔 Podemos mejorar'), findsOneWidget);
    expect(find.text('CALIFICAR'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI organizer merge in Spanish (phone size)', (tester) async {
    phone(tester);
    final state = InventoryState()
      ..gridRows = 5
      ..gridCols = 5
      ..enableAudio = false
      ..enableVibration = false
      ..autoUpdateQrLocationsOnMove = false;
    state.allTotes
      ..clear()
      ..addAll([
        Tote(id: 'DONOR000', row: 0, col: 1, itemQuantities: {'Hammer': '1'}, emojis: '🔨', category: 'Tools'),
        Tote(id: 'SURVIV00', row: 2, col: 3, itemQuantities: {'Wrench': '3'}, category: 'Tools'),
      ]);
    final step = InstructionStep(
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
    await tester.pumpWidget(app(Scaffold(
      body: AiOrganizerOverlay(
        steps: [step],
        inventoryState: state,
        viewMatrix: Projection3D.getFrontMatrix(),
        zoom: 0.07,
        screenCenter: const Offset(206, 80),
        onComplete: (_) {},
        onCancel: () {},
        onHiddenTotesChanged: (_) {},
        onExecuteStep: (s, m) async {},
        onUndoStep: (s) async {},
      ),
    )));
    await tester.pump();
    expect(find.text('ORGANIZADOR CON IA'), findsOneWidget);
    expect(find.text('Modo de vista previa'), findsOneWidget);
    expect(find.text('APLICAR'), findsOneWidget);
    expect(find.text('OMITIR'), findsOneWidget);
    expect(find.text('COMBINAR'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('APLICAR'));
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
    expect(find.text('Combinando...'), findsOneWidget);
    expect(find.text('COLOCAR YA'), findsOneWidget);
    for (int i = 0; i < 180; i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
    expect(find.text('QUE LA IA LA COLOQUE'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('spoken quantities', () {
    test('English keeps its rule', () {
      expect(spokenQuantity('about 5 screws', spanish: false), '~5');
      expect(spokenQuantity('exactly 12', spanish: false), '12');
      expect(spokenQuantity('a few', spanish: false), isNull);
      expect(spokenQuantity('cinco', spanish: false), isNull);
    });
    test('Spanish digits, words and approximate markers', () {
      expect(spokenQuantity('unos 5 tornillos', spanish: true), '~5');
      expect(spokenQuantity('como 10 clavos', spanish: true), '~10');
      expect(spokenQuantity('aproximadamente veinte', spanish: true), '~20');
      expect(spokenQuantity('treinta y cinco', spanish: true), '35');
      expect(spokenQuantity('dos martillos', spanish: true), '2');
      expect(spokenQuantity('más o menos quince', spanish: true), '~15');
      expect(spokenQuantity('ciento veinte', spanish: true), '120');
      expect(spokenQuantity('una', spanish: true), '1');
      expect(spokenQuantity('muchos', spanish: true), isNull);
      expect(parseSpanishNumberWords('veintitrés'), 23);
    });
  });
}
