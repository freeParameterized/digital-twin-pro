import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/inventory_state.dart';
import '../models/tote.dart';
import '../models/emoji_particle.dart'; // BETA LAUNCH: Persistent physics
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/project_manager.dart';
import '../services/test_rack.dart';
import '../screens/console_screen.dart';
import '../screens/project_screen.dart';
import '../screens/export_screen.dart';
import '../services/debug_logger.dart';
import '../widgets/tutorial_dialog.dart';
import '../widgets/first_run_tutorial_overlay.dart';
import '../widgets/qr_generator_widget.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:free_inventory_management_system/compat/io.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _rowsController = TextEditingController();
  final TextEditingController _colsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final state = Provider.of<InventoryState>(context, listen: false);
    _rowsController.text = state.gridRows.toString();
    _colsController.text = state.gridCols.toString();
  }

  @override
  void dispose() {
    _rowsController.dispose();
    _colsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<InventoryState>(context);
    final authService = Provider.of<AuthService>(context, listen: false);
    final user = authService.currentUser;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("PRO SETTINGS", style: TextStyle(color: Color(0xFF00FF41), letterSpacing: 2)),
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF00FF41)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (user == null)
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.withOpacity(0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 20),
                  SizedBox(width: 10),
                  Text("GUEST MODE: Sync Disabled", style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          
          // --- PROFILE SECTION ---
          _buildSectionHeader("OPERATOR PROFILE"),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: const Color(0xFF00FF41),
                  backgroundImage: user?.photoURL != null ? NetworkImage(user!.photoURL!) : null,
                  child: user?.photoURL == null ? const Icon(Icons.person, color: Colors.black, size: 30) : null,
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.displayName ?? "GUEST OPERATOR", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(user?.email ?? "Offline Mode / Limited Sync", style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: "Sign out",
                  icon: const Icon(Icons.logout, color: Colors.redAccent),
                  onPressed: () async {
                    await authService.signOut();
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          
          // --- PRO MODE (AI Features) ---
          _buildSectionHeader("PRO MODE"),
          SwitchListTile(
            title: const Text("Pro Mode (AI Features)", style: TextStyle(color: Colors.white)),
            subtitle: const Text("Disable to save API calls (Offline Mode)", style: TextStyle(color: Colors.white70)),
            value: state.isProMode,
            activeColor: const Color(0xFF00FF41),
            contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
            tileColor: Colors.white.withOpacity(0.05),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.white10),
            ),
            onChanged: (val) {
              state.toggleProMode(val);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(val ? "Pro Mode ON: AI features enabled" : "Pro Mode OFF: Offline mode (AI skipped)"),
                  backgroundColor: val ? const Color(0xFF00FF41) : Colors.orange,
                ),
              );
            },
          ),
          const SizedBox(height: 30),

          // --- GRID CONFIGURATION ---
          _buildSectionHeader("FACILITY GRID"),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _rowsController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: "Rows", labelStyle: TextStyle(color: Colors.white54)),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: TextField(
                        controller: _colsController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: "Cols", labelStyle: TextStyle(color: Colors.white54)),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                _buildModernButton(
                  label: "APPLY GRID RESIZE",
                  icon: Icons.grid_on,
                  onPressed: () => _handleGridResize(context, state),
                ),
                const SizedBox(height: 20),
                _buildSectionHeader("SLOT LABELS (A1, B2...)"),
                const SizedBox(height: 8),
                _buildSettingTile(
                  title: "Letters on",
                  subtitle: state.slotLabelLettersOn == 'columns' ? "Columns (A,B,C left→right)" : "Rows (A,B,C bottom→top)",
                  trailing: DropdownButton<String>(
                    value: state.slotLabelLettersOn,
                    dropdownColor: Colors.grey[900],
                    style: TextStyle(color: state.accentColor),
                    underline: const SizedBox(),
                    onChanged: (v) => state.setSlotLabelLettersOn(v!),
                    items: const [
                      DropdownMenuItem(value: 'columns', child: Text("COLUMNS")),
                      DropdownMenuItem(value: 'rows', child: Text("ROWS")),
                    ],
                  ),
                ),
                _buildSettingTile(
                  title: "Start at",
                  subtitle: state.slotLabelStartAt == 'base' ? "Base (bottom = 1/A)" : "Top (top = 1/A)",
                  trailing: DropdownButton<String>(
                    value: state.slotLabelStartAt,
                    dropdownColor: Colors.grey[900],
                    style: TextStyle(color: state.accentColor),
                    underline: const SizedBox(),
                    onChanged: (v) => state.setSlotLabelStartAt(v!),
                    items: const [
                      DropdownMenuItem(value: 'base', child: Text("BASE (BOTTOM)")),
                      DropdownMenuItem(value: 'top', child: Text("TOP")),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),

          // --- THEME SYSTEM (UI Colors) ---
          _buildSectionHeader("COLOR THEME (UI)"),
          _buildSettingTile(
            title: "Color Theme",
            subtitle: _getThemeLabel(state.colorTheme),
            trailing: DropdownButton<String>(
              value: state.colorTheme,
              dropdownColor: Colors.grey[900],
              style: TextStyle(color: state.accentColor),
              underline: const SizedBox(),
              onChanged: (v) => state.setColorTheme(v!),
              items: [
                _buildThemeMenuItem('neon', 'NEON', const Color(0xFF00FF41)),
                _buildThemeMenuItem('cyan', 'CYAN', const Color(0xFF00FFFF)),
                _buildThemeMenuItem('xenon', 'XENON', const Color(0xFFBF40BF)),
                _buildThemeMenuItem('amber', 'AMBER', Color(0xFFFFC107)),
                _buildThemeMenuItem('magenta', 'MAGENTA', Color(0xFFFF00FF)),
                _buildThemeMenuItem('minimalist', 'MINIMALIST', const Color(0xFF424242)),
                _buildThemeMenuItem('trust', 'TRUST', Colors.white),
              ],
            ),
          ),
          const SizedBox(height: 15),
          
          // --- MATERIAL SYSTEM (Physical Appearance) ---
          _buildSectionHeader("MATERIAL SYSTEM (3D)"),
          _buildSettingTile(
            title: "Rack Material",
            subtitle: state.materialSystem == 'metal' ? "METAL (Steel Frame)" : state.materialSystem == 'wood' ? "WOOD (Natural Frame)" : "PLASTIC (Tubular)",
            trailing: DropdownButton<String>(
              value: state.materialSystem,
              dropdownColor: Colors.grey[900],
              style: TextStyle(color: state.frameColor),
              underline: const SizedBox(),
              onChanged: (v) => state.setMaterialSystem(v!),
              items: const [
                DropdownMenuItem(value: 'metal', child: Text("METAL")),
                DropdownMenuItem(value: 'wood', child: Text("WOOD")),
                DropdownMenuItem(value: 'plastic', child: Text("PLASTIC")),
              ],
            ),
          ),
          const SizedBox(height: 15),
          
          // --- VISUAL SETTINGS ---
          _buildSectionHeader("VISUAL CONFIGURATION"),
          // NAV UPDATE: Auto-Pan Toggle
          _buildSettingTile(
            title: "Auto-Pan Camera",
            subtitle: "Camera follows Next/Prev selection",
            trailing: Switch(
              value: state.enableAutoPan,
              activeColor: state.accentColor,
              onChanged: (v) => state.toggleAutoPan(),
            ),
          ),
          // LIVING INVENTORY: Interactive Emojis Toggle
          _buildSettingTile(
            title: "Interactive Emojis",
            subtitle: "Juiced physics: bouncy hops, frictionless slide",
            trailing: Switch(
              value: state.showInteractiveEmojis,
              activeColor: state.accentColor,
              onChanged: (v) => state.toggleEmojiMode(v),
            ),
          ),
          // JUICED PHYSICS: Reset Physics Hook
          if (state.showInteractiveEmojis)
            _buildSettingTile(
              title: "Reset Emoji Physics",
              subtitle: "Drop all emojis back to starting positions",
              trailing: IconButton(
                icon: Icon(Icons.restart_alt, color: state.accentColor),
                onPressed: () {
                  PersistentEmojiPhysics.resetPhysics();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text("Physics reset - emojis will drop!"),
                      backgroundColor: state.accentColor,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ),
          // SNACK SOUND: Audio toggle
          _buildSettingTile(
            title: "Sound Effects",
            subtitle: "Satisfying 'snack' sound on actions",
            trailing: Switch(
              value: state.enableAudio,
              activeColor: state.accentColor,
              onChanged: (v) => state.toggleAudio(v),
            ),
          ),
          // ACTION VIBRATIONS: Haptic toggle
          _buildSettingTile(
            title: "Action Vibrations",
            subtitle: "Tactile feedback on selection and movement",
            trailing: Switch(
              value: state.enableVibration,
              activeColor: state.accentColor,
              onChanged: (v) => state.toggleVibration(v),
            ),
          ),
          _buildSettingTile(
            title: "Floor Texture",
            subtitle: "Current: " + state.floorTexture.toUpperCase(),
            trailing: DropdownButton<String>(
              value: state.floorTexture,
              dropdownColor: Colors.grey[900],
              style: TextStyle(color: state.accentColor),
              underline: const SizedBox(),
              onChanged: (v) => state.setFloorTexture(v!),
              items: const [
                DropdownMenuItem(value: 'void', child: Text("BLACK VOID")),
                DropdownMenuItem(value: 'concrete', child: Text("CONCRETE")),
                DropdownMenuItem(value: 'vinyl', child: Text("VINYL (LIGHT)")),
              ],
            ),
          ),
          _buildSettingTile(
            title: "Tote Shape",
            subtitle: "Box = solid wall, Trapezoid = nesting bins",
            trailing: DropdownButton<String>(
              value: state.defaultStyle,
              dropdownColor: Colors.grey[900],
              style: const TextStyle(color: Color(0xFF00FF41)),
              underline: const SizedBox(),
              onChanged: (v) {
                if (v != null) {
                  state.setGlobalStyle(v);
                  state.applyStyleToAllTotes();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Style applied to all totes"), backgroundColor: Color(0xFF00FF41)),
                  );
                }
              },
              items: const [
                DropdownMenuItem(value: 'box', child: Text("SOLID BOX")),
                DropdownMenuItem(value: 'trapezoid', child: Text("TRAPEZOID BIN")),
              ],
            ),
          ),
          _buildSettingTile(
            title: "Default Body Color",
            subtitle: "Applied to new totes",
            trailing: _buildColorPicker(state.defaultBodyColor, (c) => state.setDefaultColors(c, state.defaultLidColor)),
          ),
          _buildSettingTile(
            title: "Default Lid Color",
            subtitle: "Applied to new totes",
            trailing: _buildColorPicker(state.defaultLidColor, (c) => state.setDefaultColors(state.defaultBodyColor, c)),
          ),
          const SizedBox(height: 15),
          Center(
            child: ElevatedButton.icon(
              icon: const Icon(Icons.format_paint, color: Colors.black),
              label: const Text("APPLY STYLE TO ALL TOTES", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00FF41),
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
              ),
              onPressed: () {
                state.applyStyleToAllTotes();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Style applied to all totes!"), backgroundColor: Color(0xFF00FF41))
                );
              },
            ),
          ),
          const SizedBox(height: 15),
          // TEST RACK: fake data lives in its own project, never in the real rack
          _buildTestRackButtons(context, state),
          const SizedBox(height: 30),

          // --- QR CODE EXPORT ---
          _buildSectionHeader("QR CODE EXPORT"),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                _buildSettingTile(title: "Auto Update QR Locations on tote move", subtitle: "When on, QR position (row/col/orphan) updates to landing spot when totes move", trailing: Switch(value: state.autoUpdateQrLocationsOnMove, activeColor: state.accentColor, onChanged: state.setAutoUpdateQrLocationsOnMove)),
                _buildSettingTile(title: "Color", subtitle: "Body/lid colors", trailing: Switch(value: state.qrExportColor, activeColor: state.accentColor, onChanged: state.setQrExportColor)),
                _buildSettingTile(title: "Quantity of items", subtitle: "Item counts", trailing: Switch(value: state.qrExportQuantity, activeColor: state.accentColor, onChanged: state.setQrExportQuantity)),
                _buildSettingTile(title: "Items", subtitle: "Item names", trailing: Switch(value: state.qrExportItems, activeColor: state.accentColor, onChanged: state.setQrExportItems)),
                _buildSettingTile(title: "Description", subtitle: "Contents text", trailing: Switch(value: state.qrExportDescription, activeColor: state.accentColor, onChanged: state.setQrExportDescription)),
                _buildSettingTile(title: "Position on rack", subtitle: "Row/col", trailing: Switch(value: state.qrExportPosition, activeColor: state.accentColor, onChanged: state.setQrExportPosition)),
                _buildSettingTile(title: "World coordinates", subtitle: "orphanX/orphanZ (off by default)", trailing: Switch(value: state.qrExportWorldCoords, activeColor: state.accentColor, onChanged: state.setQrExportWorldCoords)),
                _buildSettingTile(title: "Link to front photo filepath (EXPERIMENTAL)", subtitle: "Saved project filepath will show on QR scan; cloud QR photo links coming soon", trailing: Switch(value: state.qrExportPhotoPath, activeColor: state.accentColor, onChanged: state.setQrExportPhotoPath)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _buildModernButton(
            label: "EXPORT ALL QR CODES",
            icon: Icons.share,
            onPressed: () => _showExportAllQrDialog(context, state),
          ),
          const SizedBox(height: 10),
          _buildModernButton(
            label: "EXPORT MULTI-PAGE QR BOOK",
            icon: Icons.layers,
            onPressed: () => _showExportMultiPageQrBookDialog(context, state),
          ),
          const SizedBox(height: 10),
          _buildModernButton(
            label: "PRINT QR CODES",
            icon: Icons.print,
            onPressed: () => _showPrintQrDialog(context, state),
          ),
          const SizedBox(height: 30),

          // --- PROJECT MANAGEMENT ---
          _buildSectionHeader("PROJECT MANAGEMENT"),
          _buildProjectManagerTile(context, state),
          const SizedBox(height: 30),
          
          // --- DATA MANAGEMENT ---
          _buildSectionHeader("DATA & LOGISTICS"),
          _buildModernButton(
            label: "SMART EXPORT (CSV + JSON)",
            icon: Icons.ios_share,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ExportScreen())),
          ),
          const SizedBox(height: 15),
          _buildModernButton(
            label: "OPEN SYSTEM CONSOLE",
            icon: Icons.terminal,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ConsoleScreen())),
          ),
          const SizedBox(height: 15),
          _buildModernButton(
            label: "TRY WITH TEST DATA (TEST RACK)",
            icon: Icons.science,
            onPressed: () => _openTestRack(context, state),
          ),
          const SizedBox(height: 30),

          // --- DANGER ZONE ---
          _buildSectionHeader("DANGER ZONE", color: Colors.redAccent),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.redAccent.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.redAccent.withOpacity(0.2)),
            ),
            child: Column(
              children: [
                const Text("Resetting facility will erase all metadata.", style: TextStyle(color: Colors.white54, fontSize: 11)),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
                  child: const Text("RESET FACILITY LAYOUT"),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          
          // --- HELP & ABOUT ---
          _buildSectionHeader("HELP & ABOUT"),
          _buildSettingTile(
            title: "Nomenclature",
            subtitle: "Learn the subscript/superscript slot labels (Letterₙᵐ)",
            trailing: IconButton(
              icon: Icon(Icons.school, color: state.accentColor),
              onPressed: () => _showTutorialDialog(context, state),
            ),
          ),
          _buildSettingTile(
            title: "Show feature walkthrough again",
            subtitle: "Replay the first-run tutorial",
            trailing: IconButton(
              icon: Icon(Icons.replay, color: state.accentColor),
              onPressed: () async {
                await FirstRunTutorialOverlay.resetForRetest();
                state.requestShowFirstRunTutorial();
                if (context.mounted) {
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(context);
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text("Feature walkthrough will show when you return."),
                      backgroundColor: Color(0xFF00FF41),
                    ),
                  );
                }
              },
            ),
          ),
          _buildSettingTile(
            title: "Help",
            subtitle: "Quick reference guide",
            trailing: IconButton(
              icon: Icon(Icons.help_outline, color: state.accentColor),
              onPressed: () => _showHelpDialog(context),
            ),
          ),
          _buildSettingTile(
            title: "About",
            subtitle: "Release • Version 1.0.5",
            trailing: IconButton(
              icon: Icon(Icons.info_outline, color: state.accentColor),
              onPressed: () => _showAboutDialog(context),
            ),
          ),
          const SizedBox(height: 40),
          
          // --- COPYRIGHT FOOTER ---
          Center(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00FF41).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF00FF41).withOpacity(0.3)),
                  ),
                  child: const Text(
                    "RELEASE",
                    style: TextStyle(
                      color: Color(0xFF00FF41),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      letterSpacing: 3,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                const Text(
                  "Digital Twin Inventory",
                  style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 5),
                const Text(
                  "© 2026 All Rights Reserved",
                  style: TextStyle(color: Colors.white38, fontSize: 11),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  /// Tutorial dialog explaining subscript notation
  void _showTutorialDialog(BuildContext context, InventoryState state) {
    TutorialDialog.show(context, state);
  }

  /// Help dialog
  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Row(
          children: [
            Icon(Icons.help_outline, color: Color(0xFF00FF41)),
            SizedBox(width: 10),
            Text("QUICK HELP", style: TextStyle(color: Colors.white)),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("NAVIGATION", style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text("• Tap tote to select\n• Drag to move totes\n• Pinch to zoom\n• Two-finger pan to scroll", style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text("CAMERA CONTROLS", style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text("• Use ◀ ▶ ▲ ▼ arrows to browse totes\n• Select-all (above eye): tap = select all, long-press = deselect\n• History icon: deep log of tote moves\n• Eye icon toggles labels", style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text("VOICE & QR", style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text("• Mic next to description/quantity for voice input\n• Yellow ~ button toggles exact vs approximate\n• Generate QR per tote in Database; Export all in Settings", style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text("AI FEATURES", style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text("• Select a tote first, then Camera button scans contents\n• Magic wand generates organization plan\n• X-Ray mode shows item emojis", style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text("AI ORGANIZATION (EXPERIMENTAL)", style: TextStyle(color: Color(0xFFFFD700), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text("The Gemini AI organization feature is experimental and under development. Results may vary. We recommend populating totes with test data first to verify behavior.", style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text("COLOR & APPEARANCE", style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text("• In Settings → Color Theme, switch between NEON, CYAN, XENON, AMBER, MAGENTA, MINIMALIST, and TRUST to change the UI glow.\n• Material System (WOOD / METAL / PLASTIC) only changes the rack look in 3D, not the UI colors.\n• Default Body/Lid Color controls the palette new totes start with; use “Apply style to all totes” to push it across the rack.", style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text("GETTING STARTED", style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text("Use 'Open Test Rack' in Settings to try the AI organizer, merges and swap animations on fake bins. Your real rack is not changed.", style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("CLOSE", style: TextStyle(color: Color(0xFF00FF41))),
          ),
        ],
      ),
    );
  }
  
  void _showExportAllQrDialog(BuildContext context, InventoryState state) {
    final totes = state.allTotes.where((t) => t.row >= 0).toList();
    if (totes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No rack totes to export")));
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text("EXPORT ALL QR CODES", style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("${totes.length} totes. Individual files (one per tote), not PDF. Share to folder or email.", style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 15),
              DropdownButton<String>(
                value: 'jpeg',
                dropdownColor: Colors.grey[900],
                style: const TextStyle(color: Color(0xFF00FF41)),
                items: const [
                  DropdownMenuItem(value: 'jpeg', child: Text("JPEG")),
                  DropdownMenuItem(value: 'png', child: Text("PNG")),
                ],
                onChanged: (_) {},
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CANCEL")),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                final dir = await getTemporaryDirectory();
                final files = <XFile>[];
                for (final t in totes) {
                  final qrData = QRGeneratorWidget.buildQrDataForTote(t, state);
                  final qrValidationResult = QrValidator.validate(data: qrData, version: QrVersions.auto);
                  if (qrValidationResult.status == QrValidationStatus.valid) {
                    final qrCode = qrValidationResult.qrCode!;
                    final painter = QrPainter.withQr(qr: qrCode, gapless: true);
                    final picData = await painter.toImageData(200);
                    if (picData != null) {
                      final f = File('${dir.path}/qr_${state.getDisplayName(t)}.png');
                      await f.writeAsBytes(picData.buffer.asUint8List());
                      files.add(XFile(f.path));
                    }
                  }
                }
                if (files.isNotEmpty && context.mounted) {
                  await Share.shareXFiles(files, text: 'Digital Twin QR Codes');
                } else if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Export ready")));
                }
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Export error: $e")));
              }
            },
            child: const Text("EXPORT", style: TextStyle(color: Color(0xFF00FF41))),
          ),
        ],
      ),
    );
  }

  void _showExportMultiPageQrBookDialog(BuildContext context, InventoryState state) async {
    final totes = state.allTotes.where((t) => t.row >= 0).toList()..sort((a, b) => a.row != b.row ? a.row.compareTo(b.row) : a.col.compareTo(b.col));
    if (totes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No rack totes to export")));
      return;
    }
    try {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Generating PDF...")));
      final pdf = pw.Document();
      int pageCount = 0;
      for (final t in totes) {
        final qrData = QRGeneratorWidget.buildQrDataForTote(t, state);
        final qrValidationResult = QrValidator.validate(data: qrData, version: QrVersions.auto);
        if (qrValidationResult.status != QrValidationStatus.valid) continue;
        final qrCode = qrValidationResult.qrCode!;
        final painter = QrPainter.withQr(qr: qrCode, gapless: true);
        final picData = await painter.toImageData(200);
        if (picData == null) continue;
        final bytes = picData.buffer.asUint8List();
        final locationLabel = t.row < 0
            ? "Floor (${t.orphanX?.toStringAsFixed(0) ?? '?'}, ${t.orphanZ?.toStringAsFixed(0) ?? '?'})"
            : state.formatLocationDisplay(t.row, t.col);
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            build: (pw.Context ctx) {
              return pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text("${state.getDisplayName(t)} — $locationLabel", style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 20),
                  pw.Center(child: pw.Image(pw.MemoryImage(bytes), width: 180, height: 180)),
                ],
              );
            },
          ),
        );
        pageCount++;
      }
      if (pageCount == 0) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No valid QR codes")));
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/DigitalTwin_QR_Book.pdf');
      await file.writeAsBytes(await pdf.save());
      if (context.mounted) {
        await Share.shareXFiles([XFile(file.path)], text: 'Digital Twin QR Book');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Exported $pageCount pages")));
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Export error: $e")));
    }
  }

  void _showPrintQrDialog(BuildContext context, InventoryState state) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text("PRINT QR CODES", style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Label sizes: 1×1\", 2×2\", Avery 5160 (30/sheet), Other (custom)", style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 10),
              Text("Export as JPEG/PNG first, then print from your device.", style: TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CLOSE", style: TextStyle(color: Color(0xFF00FF41)))),
        ],
      ),
    );
  }

  /// About dialog with copyright
  void _showAboutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF00FF41).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.inventory_2, color: Color(0xFF00FF41), size: 50),
            ),
            const SizedBox(height: 20),
            const Text(
              "Digital Twin Inventory",
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF00FF41),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                "RELEASE",
                style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 2),
              ),
            ),
            const SizedBox(height: 15),
            const Text("Version 1.0.5", style: TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 20),
            const Divider(color: Colors.white24),
            const SizedBox(height: 15),
            const Text(
              "3D Inventory Management System\nPowered by Google Gemini AI",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 20),
            const Text(
              "© 2026 Digital Twin Inventory\nAll Rights Reserved",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
            const SizedBox(height: 10),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("CLOSE", style: TextStyle(color: Color(0xFF00FF41))),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, {Color color = const Color(0xFF00FF41)}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 5),
      child: Text(title, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 2)),
    );
  }

  Widget _buildSettingTile({required String title, required String subtitle, required Widget trailing}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 11)),
        trailing: trailing,
      ),
    );
  }

  Widget _buildModernButton({required String label, required IconData icon, required VoidCallback onPressed}) {
    return Container(
      width: double.infinity,
      height: 50,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF00FF41),
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 4,
        ),
      ),
    );
  }

  Widget _buildColorPicker(Color current, Function(Color) onSelect) {
    final colors = [const Color(0xFF212121), const Color(0xFF5D4037), Colors.blueGrey, Colors.yellow, Colors.orange, Colors.redAccent];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: colors.map((c) => GestureDetector(
        onTap: () => onSelect(c),
        child: Container(
          width: 20, height: 20,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: current == c ? const Color(0xFF00FF41) : Colors.white24, width: 2),
          ),
        ),
      )).toList(),
    );
  }

  Future<void> _handleGridResize(BuildContext context, InventoryState state) async {
    final r = int.tryParse(_rowsController.text) ?? state.gridRows;
    final c = int.tryParse(_colsController.text) ?? state.gridCols;
    
    // Check for endangered totes
    List<Tote> endangered = state.checkGridResizeDestruction(r, c);

    if (endangered.isEmpty) {
      // Safe to proceed
      await state.setGridDimensionsSafe(r, c);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Grid resized successfully!"), backgroundColor: Color(0xFF00FF41))
        );
      }
    } else {
      // Show warning dialog with Export option
      bool? confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          title: const Row(
            children: [
              Icon(Icons.warning_amber, color: Colors.redAccent, size: 28),
              SizedBox(width: 10),
              Text("DATA LOSS WARNING", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Shrinking the grid will permanently DELETE ${endangered.length} tote(s) that no longer fit.",
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 15),
              const Text("Would you like to export your data before proceeding?", style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 10),
              const Text("This action cannot be undone.", style: TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final pm = Provider.of<ProjectManager>(context, listen: false);
                await state.exportData(pm);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Backup saved to project folder!"), backgroundColor: Color(0xFF00FF41))
                );
              },
              child: const Text("EXPORT BACKUP", style: TextStyle(color: Color(0xFF00FF41))),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("CANCEL", style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: const Text("DELETE & RESIZE", style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );

      if (confirm == true) {
        await state.setGridDimensionsSafe(r, c);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Grid resized. ${endangered.length} tote(s) deleted."), backgroundColor: Colors.orange)
          );
        }
      }
    }
  }
  
  /// Helper to build theme menu items with accent color bubbles
  DropdownMenuItem<String> _buildThemeMenuItem(String value, String label, Color color) {
    return DropdownMenuItem(
      value: value,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: color.withOpacity(0.5), blurRadius: 4, spreadRadius: 1),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        ],
      ),
    );
  }

  /// Helper to get readable theme label
  String _getThemeLabel(String theme) {
    switch (theme) {
      case 'neon': return "NEON";
      case 'cyan': return "CYAN";
      case 'xenon': return "XENON";
      case 'amber': return "AMBER";
      case 'magenta': return "MAGENTA";
      case 'minimalist': return "MINIMALIST";
      case 'trust': return "TRUST";
      default: return "NEON";
    }
  }
  
  /// Project Manager tile with status indicator
  /// Opens the separate Test Rack project filled with fake bins. The real
  /// rack is saved first and never changed.
  Future<void> _openTestRack(BuildContext context, InventoryState state) async {
    final pm = Provider.of<ProjectManager>(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final wasOpen = TestRack.isOpen(pm);
    final count = await TestRack.openAndFill(pm, state);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text(count > 0
          ? (wasOpen
              ? "Test Rack refilled: $count fake bins."
              : "Test Rack open: $count fake bins. Your rack is saved and untouched.")
          : "Could not open the Test Rack."),
      backgroundColor: Colors.cyan,
      duration: const Duration(seconds: 6),
      action: count > 0
          ? SnackBarAction(
              label: "MY RACK",
              textColor: Colors.black,
              onPressed: () => TestRack.backToMyRack(pm, state),
            )
          : null,
    ));
  }

  Widget _buildTestRackButtons(BuildContext context, InventoryState state) {
    return Consumer<ProjectManager>(builder: (context, pm, _) {
      final inTest = TestRack.isOpen(pm);
      final style = ElevatedButton.styleFrom(
        backgroundColor: Colors.cyan,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
      );
      const label = TextStyle(color: Colors.black, fontWeight: FontWeight.bold);
      return Column(children: [
        Center(
          child: ElevatedButton.icon(
            icon: const Icon(Icons.science, color: Colors.black),
            label: Text(inTest ? "REFILL TEST RACK" : "OPEN TEST RACK (FAKE DATA)", style: label),
            style: style,
            onPressed: () => _openTestRack(context, state),
          ),
        ),
        if (inTest) ...[
          const SizedBox(height: 10),
          Center(
            child: ElevatedButton.icon(
              icon: const Icon(Icons.home, color: Colors.black),
              label: const Text("BACK TO MY RACK", style: label),
              style: style,
              onPressed: () async {
                final ok = await TestRack.backToMyRack(pm, state);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(ok ? "Back on your rack." : "Could not reopen your rack."),
                  backgroundColor: Colors.cyan,
                ));
              },
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          inTest
              ? "You are in the Test Rack. Nothing here touches your real bins."
              : "Fake bins in a separate project, so your real rack is never touched.",
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
      ]);
    });
  }

  Widget _buildProjectManagerTile(BuildContext context, InventoryState state) {
    return Consumer<ProjectManager>(
      builder: (context, pm, _) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: state.cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: pm.hasOpenProject 
                  ? state.accentColor.withOpacity(0.3)
                  : state.textColor.withOpacity(0.1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: pm.hasOpenProject 
                          ? state.accentColor.withOpacity(0.1)
                          : state.textColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      pm.hasOpenProject ? Icons.folder_open : Icons.folder,
                      color: pm.hasOpenProject ? state.accentColor : state.textColor.withOpacity(0.5),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pm.hasOpenProject ? pm.projectName : 'No Project Open',
                          style: TextStyle(
                            color: state.textColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          pm.hasOpenProject 
                              ? 'Organize data with folders'
                              : 'Create or open a project to manage files',
                          style: TextStyle(
                            color: state.textColor.withOpacity(0.5),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (pm.hasOpenProject && pm.isDirty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        '●',
                        style: TextStyle(color: Colors.orange, fontSize: 10),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context, 
                    MaterialPageRoute(builder: (_) => const ProjectScreen()),
                  ),
                  icon: const Icon(Icons.folder_special, size: 20),
                  label: const Text('OPEN PROJECT MANAGER'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: state.accentColor.withOpacity(0.15),
                    foregroundColor: state.accentColor,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: state.accentColor.withOpacity(0.3)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
