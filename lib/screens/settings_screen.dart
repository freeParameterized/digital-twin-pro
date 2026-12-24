import '../l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/inventory_state.dart';
import '../models/tote.dart';
import '../models/emoji_particle.dart'; // BETA LAUNCH: Persistent physics
import '../services/auth_service.dart';
import '../config/build_flags.dart';
import '../widgets/ai_account_panel.dart';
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
        title: Text(kHomeBuild ? context.l10n.settingsTitle : context.l10n.settingsTitlePro, style: const TextStyle(color: Color(0xFF00FF41), letterSpacing: 2)),
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF00FF41)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // AI connection (your own key) first. The personal build also shows
          // the optional Google account here; the store build has its own
          // profile section below.
          const AiAccountPanel(showAccount: kHomeBuild),
          _buildLanguageTile(context),
          if (user == null && !kHomeBuild)
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 20),
                  SizedBox(width: 10),
                  Text(context.l10n.settingsGuestBanner, style: TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          
          if (!kHomeBuild) ...[
          // --- PROFILE SECTION ---
          _buildSectionHeader(context.l10n.settingsOperatorProfile),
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
                      Text(user?.displayName ?? context.l10n.settingsGuestOperator, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(user?.email ?? context.l10n.settingsOfflineMode, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.settingsSignOut,
                  icon: const Icon(Icons.logout, color: Colors.redAccent),
                  onPressed: () async {
                    await authService.signOut();
                    if (context.mounted) Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
          ],
          const SizedBox(height: 30),
          
          // --- PRO MODE (AI Features) ---
          _buildSectionHeader(context.l10n.settingsProModeHeader),
          SwitchListTile(
            title: Text(context.l10n.settingsProModeTitle, style: TextStyle(color: Colors.white)),
            subtitle: Text(context.l10n.settingsProModeSub, style: TextStyle(color: Colors.white70)),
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
                  content: Text(val ? context.l10n.settingsProOn : context.l10n.settingsProOff),
                  backgroundColor: val ? const Color(0xFF00FF41) : Colors.orange,
                ),
              );
            },
          ),
          const SizedBox(height: 30),

          // --- GRID CONFIGURATION ---
          _buildSectionHeader(context.l10n.settingsFacilityGrid),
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
                        decoration: InputDecoration(labelText: context.l10n.settingsRows, labelStyle: TextStyle(color: Colors.white54)),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: TextField(
                        controller: _colsController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: context.l10n.settingsCols, labelStyle: TextStyle(color: Colors.white54)),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                _buildModernButton(
                  label: context.l10n.settingsApplyGrid,
                  icon: Icons.grid_on,
                  onPressed: () => _handleGridResize(context, state),
                ),
                const SizedBox(height: 20),
                _buildSectionHeader(context.l10n.settingsSlotLabels),
                const SizedBox(height: 8),
                _buildSettingTile(
                  title: context.l10n.settingsLettersOn,
                  subtitle: state.slotLabelLettersOn == 'columns' ? context.l10n.settingsLettersColumns : context.l10n.settingsLettersRows,
                  trailing: DropdownButton<String>(
                    value: state.slotLabelLettersOn,
                    dropdownColor: Colors.grey[900],
                    style: TextStyle(color: state.accentColor),
                    underline: const SizedBox(),
                    onChanged: (v) => state.setSlotLabelLettersOn(v!),
                    items: [
                      DropdownMenuItem(value: 'columns', child: Text(context.l10n.settingsColumnsCaps)),
                      DropdownMenuItem(value: 'rows', child: Text(context.l10n.settingsRowsCaps)),
                    ],
                  ),
                ),
                _buildSettingTile(
                  title: context.l10n.settingsStartAt,
                  subtitle: state.slotLabelStartAt == 'base' ? context.l10n.settingsStartBase : context.l10n.settingsStartTop,
                  trailing: DropdownButton<String>(
                    value: state.slotLabelStartAt,
                    dropdownColor: Colors.grey[900],
                    style: TextStyle(color: state.accentColor),
                    underline: const SizedBox(),
                    onChanged: (v) => state.setSlotLabelStartAt(v!),
                    items: [
                      DropdownMenuItem(value: 'base', child: Text(context.l10n.settingsBaseBottom)),
                      DropdownMenuItem(value: 'top', child: Text(context.l10n.settingsTopCaps)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),

          // --- THEME SYSTEM (UI Colors) ---
          _buildSectionHeader(context.l10n.settingsColorThemeHeader),
          _buildSettingTile(
            title: context.l10n.settingsColorTheme,
            subtitle: _getThemeLabel(state.colorTheme),
            trailing: DropdownButton<String>(
              value: state.colorTheme,
              dropdownColor: Colors.grey[900],
              style: TextStyle(color: state.accentColor),
              underline: const SizedBox(),
              onChanged: (v) => state.setColorTheme(v!),
              items: [
                _buildThemeMenuItem('neon', context.l10n.settingsThemeNeon, const Color(0xFF00FF41)),
                _buildThemeMenuItem('cyan', context.l10n.settingsThemeCyan, const Color(0xFF00FFFF)),
                _buildThemeMenuItem('xenon', context.l10n.settingsThemeXenon, const Color(0xFFBF40BF)),
                _buildThemeMenuItem('amber', context.l10n.settingsThemeAmber, Color(0xFFFFC107)),
                _buildThemeMenuItem('magenta', context.l10n.settingsThemeMagenta, Color(0xFFFF00FF)),
                _buildThemeMenuItem('minimalist', context.l10n.settingsThemeMinimalist, const Color(0xFF424242)),
                _buildThemeMenuItem('trust', context.l10n.settingsThemeTrust, Colors.white),
              ],
            ),
          ),
          const SizedBox(height: 15),
          
          // --- MATERIAL SYSTEM (Physical Appearance) ---
          _buildSectionHeader(context.l10n.settingsMaterialHeader),
          _buildSettingTile(
            title: context.l10n.settingsRackMaterial,
            subtitle: state.materialSystem == 'metal' ? context.l10n.settingsMaterialMetalSub : state.materialSystem == 'wood' ? context.l10n.settingsMaterialWoodSub : context.l10n.settingsMaterialPlasticSub,
            trailing: DropdownButton<String>(
              value: state.materialSystem,
              dropdownColor: Colors.grey[900],
              style: TextStyle(color: state.frameColor),
              underline: const SizedBox(),
              onChanged: (v) => state.setMaterialSystem(v!),
              items: [
                DropdownMenuItem(value: 'metal', child: Text(context.l10n.settingsMetal)),
                DropdownMenuItem(value: 'wood', child: Text(context.l10n.settingsWood)),
                DropdownMenuItem(value: 'plastic', child: Text(context.l10n.settingsPlastic)),
              ],
            ),
          ),
          const SizedBox(height: 15),
          
          // --- VISUAL SETTINGS ---
          _buildSectionHeader(context.l10n.settingsVisualHeader),
          // NAV UPDATE: Auto-Pan Toggle
          _buildSettingTile(
            title: context.l10n.settingsAutoPan,
            subtitle: context.l10n.settingsAutoPanSub,
            trailing: Switch(
              value: state.enableAutoPan,
              activeColor: state.accentColor,
              onChanged: (v) => state.toggleAutoPan(),
            ),
          ),
          // LIVING INVENTORY: Interactive Emojis Toggle
          _buildSettingTile(
            title: context.l10n.settingsEmojis,
            subtitle: context.l10n.settingsEmojisSub,
            trailing: Switch(
              value: state.showInteractiveEmojis,
              activeColor: state.accentColor,
              onChanged: (v) => state.toggleEmojiMode(v),
            ),
          ),
          // JUICED PHYSICS: Reset Physics Hook
          if (state.showInteractiveEmojis)
            _buildSettingTile(
              title: context.l10n.settingsResetEmoji,
              subtitle: context.l10n.settingsResetEmojiSub,
              trailing: IconButton(
                icon: Icon(Icons.restart_alt, color: state.accentColor),
                onPressed: () {
                  PersistentEmojiPhysics.resetPhysics();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(context.l10n.settingsEmojiReset),
                      backgroundColor: state.accentColor,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ),
          // SNACK SOUND: Audio toggle
          _buildSettingTile(
            title: context.l10n.settingsSoundFx,
            subtitle: context.l10n.settingsSoundFxSub,
            trailing: Switch(
              value: state.enableAudio,
              activeColor: state.accentColor,
              onChanged: (v) => state.toggleAudio(v),
            ),
          ),
          // ACTION VIBRATIONS: Haptic toggle
          _buildSettingTile(
            title: context.l10n.settingsVibration,
            subtitle: context.l10n.settingsVibrationSub,
            trailing: Switch(
              value: state.enableVibration,
              activeColor: state.accentColor,
              onChanged: (v) => state.toggleVibration(v),
            ),
          ),
          _buildSettingTile(
            title: context.l10n.settingsFloorTexture,
            subtitle: context.l10n.settingsFloorCurrent(_floorLabel(state.floorTexture)),
            trailing: DropdownButton<String>(
              value: state.floorTexture,
              dropdownColor: Colors.grey[900],
              style: TextStyle(color: state.accentColor),
              underline: const SizedBox(),
              onChanged: (v) => state.setFloorTexture(v!),
              items: [
                DropdownMenuItem(value: 'void', child: Text(context.l10n.settingsFloorBlackVoid)),
                DropdownMenuItem(value: 'concrete', child: Text(context.l10n.settingsFloorConcrete)),
                DropdownMenuItem(value: 'vinyl', child: Text(context.l10n.settingsFloorVinylLight)),
              ],
            ),
          ),
          _buildSettingTile(
            title: context.l10n.settingsToteShape,
            subtitle: context.l10n.settingsToteShapeSub,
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
                    SnackBar(content: Text(context.l10n.settingsStyleApplied), backgroundColor: Color(0xFF00FF41)),
                  );
                }
              },
              items: [
                DropdownMenuItem(value: 'box', child: Text(context.l10n.settingsShapeBox)),
                DropdownMenuItem(value: 'trapezoid', child: Text(context.l10n.settingsShapeTrapezoid)),
              ],
            ),
          ),
          _buildSettingTile(
            title: context.l10n.settingsBodyColor,
            subtitle: context.l10n.settingsAppliedNew,
            trailing: _buildColorPicker(state.defaultBodyColor, (c) => state.setDefaultColors(c, state.defaultLidColor)),
          ),
          _buildSettingTile(
            title: context.l10n.settingsLidColor,
            subtitle: context.l10n.settingsAppliedNew,
            trailing: _buildColorPicker(state.defaultLidColor, (c) => state.setDefaultColors(state.defaultBodyColor, c)),
          ),
          const SizedBox(height: 15),
          Center(
            child: ElevatedButton.icon(
              icon: const Icon(Icons.format_paint, color: Colors.black),
              label: Text(context.l10n.settingsApplyStyleAll, style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF00FF41),
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
              ),
              onPressed: () {
                state.applyStyleToAllTotes();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.l10n.settingsStyleAppliedBang), backgroundColor: Color(0xFF00FF41))
                );
              },
            ),
          ),
          const SizedBox(height: 15),
          // TEST RACK: fake data lives in its own project, never in the real rack
          _buildTestRackButtons(context, state),
          const SizedBox(height: 30),

          // --- QR CODE EXPORT ---
          _buildSectionHeader(context.l10n.settingsQrHeader),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              children: [
                _buildSettingTile(title: context.l10n.settingsQrAutoUpdate, subtitle: context.l10n.settingsQrAutoUpdateSub, trailing: Switch(value: state.autoUpdateQrLocationsOnMove, activeColor: state.accentColor, onChanged: state.setAutoUpdateQrLocationsOnMove)),
                _buildSettingTile(title: context.l10n.settingsQrColor, subtitle: context.l10n.settingsQrColorSub, trailing: Switch(value: state.qrExportColor, activeColor: state.accentColor, onChanged: state.setQrExportColor)),
                _buildSettingTile(title: context.l10n.settingsQrQuantity, subtitle: context.l10n.settingsQrQuantitySub, trailing: Switch(value: state.qrExportQuantity, activeColor: state.accentColor, onChanged: state.setQrExportQuantity)),
                _buildSettingTile(title: context.l10n.settingsQrItems, subtitle: context.l10n.settingsQrItemsSub, trailing: Switch(value: state.qrExportItems, activeColor: state.accentColor, onChanged: state.setQrExportItems)),
                _buildSettingTile(title: context.l10n.settingsQrDescription, subtitle: context.l10n.settingsQrDescriptionSub, trailing: Switch(value: state.qrExportDescription, activeColor: state.accentColor, onChanged: state.setQrExportDescription)),
                _buildSettingTile(title: context.l10n.settingsQrPosition, subtitle: context.l10n.settingsQrPositionSub, trailing: Switch(value: state.qrExportPosition, activeColor: state.accentColor, onChanged: state.setQrExportPosition)),
                _buildSettingTile(title: context.l10n.settingsQrWorld, subtitle: context.l10n.settingsQrWorldSub, trailing: Switch(value: state.qrExportWorldCoords, activeColor: state.accentColor, onChanged: state.setQrExportWorldCoords)),
                _buildSettingTile(title: context.l10n.settingsQrPhotoPath, subtitle: context.l10n.settingsQrPhotoPathSub, trailing: Switch(value: state.qrExportPhotoPath, activeColor: state.accentColor, onChanged: state.setQrExportPhotoPath)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _buildModernButton(
            label: context.l10n.settingsExportAllQr,
            icon: Icons.share,
            onPressed: () => _showExportAllQrDialog(context, state),
          ),
          const SizedBox(height: 10),
          _buildModernButton(
            label: context.l10n.settingsExportQrBook,
            icon: Icons.layers,
            onPressed: () => _showExportMultiPageQrBookDialog(context, state),
          ),
          const SizedBox(height: 10),
          _buildModernButton(
            label: context.l10n.settingsPrintQr,
            icon: Icons.print,
            onPressed: () => _showPrintQrDialog(context, state),
          ),
          const SizedBox(height: 30),

          // --- PROJECT MANAGEMENT ---
          _buildSectionHeader(context.l10n.settingsProjectMgmt),
          _buildProjectManagerTile(context, state),
          const SizedBox(height: 30),
          
          // --- DATA MANAGEMENT ---
          _buildSectionHeader(context.l10n.settingsDataHeader),
          _buildModernButton(
            label: context.l10n.settingsSmartExport,
            icon: Icons.ios_share,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ExportScreen())),
          ),
          const SizedBox(height: 15),
          _buildModernButton(
            label: context.l10n.settingsOpenConsole,
            icon: Icons.terminal,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ConsoleScreen())),
          ),
          const SizedBox(height: 15),
          _buildModernButton(
            label: context.l10n.settingsTryTestData,
            icon: Icons.science,
            onPressed: () => _openTestRack(context, state),
          ),
          const SizedBox(height: 30),

          // --- DANGER ZONE ---
          _buildSectionHeader(context.l10n.settingsDanger, color: Colors.redAccent),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.redAccent.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.redAccent.withOpacity(0.2)),
            ),
            child: Column(
              children: [
                Text(context.l10n.settingsResetWarn, style: TextStyle(color: Colors.white54, fontSize: 11)),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () {},
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
                  child: Text(context.l10n.settingsResetLayout),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
          
          // --- HELP & ABOUT ---
          _buildSectionHeader(context.l10n.settingsHelpAbout),
          _buildSettingTile(
            title: context.l10n.settingsNomenclature,
            subtitle: context.l10n.settingsNomenclatureSub,
            trailing: IconButton(
              icon: Icon(Icons.school, color: state.accentColor),
              onPressed: () => _showTutorialDialog(context, state),
            ),
          ),
          _buildSettingTile(
            title: context.l10n.settingsReplayTour,
            subtitle: context.l10n.settingsReplayTourSub,
            trailing: IconButton(
              icon: Icon(Icons.replay, color: state.accentColor),
              onPressed: () async {
                await FirstRunTutorialOverlay.resetForRetest();
                state.requestShowFirstRunTutorial();
                if (context.mounted) {
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(context);
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(context.l10n.settingsReplayTourSnack),
                      backgroundColor: Color(0xFF00FF41),
                    ),
                  );
                }
              },
            ),
          ),
          _buildSettingTile(
            title: context.l10n.settingsHelp,
            subtitle: context.l10n.settingsHelpSub,
            trailing: IconButton(
              icon: Icon(Icons.help_outline, color: state.accentColor),
              onPressed: () => _showHelpDialog(context),
            ),
          ),
          _buildSettingTile(
            title: context.l10n.settingsAbout,
            subtitle: context.l10n.settingsAboutSub,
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
                  child: Text(
                    context.l10n.settingsRelease,
                    style: TextStyle(
                      color: Color(0xFF00FF41),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      letterSpacing: 3,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  context.l10n.settingsAppName,
                  style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 5),
                Text(
                  context.l10n.settingsCopyright,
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
        title: Row(
          children: [
            Icon(Icons.help_outline, color: Color(0xFF00FF41)),
            SizedBox(width: 10),
            Text(context.l10n.settingsQuickHelp, style: TextStyle(color: Colors.white)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.settingsHelpNavTitle, style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text(context.l10n.settingsHelpNavBody, style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text(context.l10n.settingsHelpCamTitle, style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text(context.l10n.settingsHelpCamBody, style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text(context.l10n.settingsHelpVoiceTitle, style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text(context.l10n.settingsHelpVoiceBody, style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text(context.l10n.settingsHelpAiTitle, style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text(context.l10n.settingsHelpAiBody, style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text(context.l10n.settingsHelpOrgTitle, style: TextStyle(color: Color(0xFFFFD700), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text(context.l10n.settingsHelpOrgBody, style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text(context.l10n.settingsHelpColorTitle, style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text(context.l10n.settingsHelpColorBody, style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 15),
              Text(context.l10n.settingsHelpStartTitle, style: TextStyle(color: Color(0xFF00FF41), fontSize: 11, fontWeight: FontWeight.bold)),
              SizedBox(height: 5),
              Text(context.l10n.settingsHelpStartBody, style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.l10n.settingsClose, style: TextStyle(color: Color(0xFF00FF41))),
          ),
        ],
      ),
    );
  }
  
  void _showExportAllQrDialog(BuildContext context, InventoryState state) {
    final totes = state.allTotes.where((t) => t.row >= 0).toList();
    if (totes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.settingsNoRackTotes)));
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text(context.l10n.settingsExportAllQr, style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.settingsExportAllBody(totes.length), style: const TextStyle(color: Colors.white70, fontSize: 12)),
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
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.settingsCancel)),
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
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.settingsExportReady)));
                }
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.settingsExportError(e.toString()))));
              }
            },
            child: Text(context.l10n.settingsExportBtn, style: TextStyle(color: Color(0xFF00FF41))),
          ),
        ],
      ),
    );
  }

  void _showExportMultiPageQrBookDialog(BuildContext context, InventoryState state) async {
    final totes = state.allTotes.where((t) => t.row >= 0).toList()..sort((a, b) => a.row != b.row ? a.row.compareTo(b.row) : a.col.compareTo(b.col));
    if (totes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.settingsNoRackTotes)));
      return;
    }
    try {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.settingsGeneratingPdf)));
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
            ? context.l10n.settingsFloorLabel(t.orphanX?.toStringAsFixed(0) ?? '?', t.orphanZ?.toStringAsFixed(0) ?? '?')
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
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.settingsNoValidQr)));
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/DigitalTwin_QR_Book.pdf');
      await file.writeAsBytes(await pdf.save());
      if (context.mounted) {
        await Share.shareXFiles([XFile(file.path)], text: 'Digital Twin QR Book');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.settingsExportedPages(pageCount))));
      }
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.settingsExportError(e.toString()))));
    }
  }

  void _showPrintQrDialog(BuildContext context, InventoryState state) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text(context.l10n.settingsPrintQr, style: TextStyle(color: Color(0xFF00FF41), fontSize: 14)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.settingsPrintSizes, style: TextStyle(color: Colors.white70, fontSize: 12)),
              SizedBox(height: 10),
              Text(context.l10n.settingsPrintHint, style: TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.settingsClose, style: TextStyle(color: Color(0xFF00FF41)))),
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
            Text(
              context.l10n.settingsAppName,
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF00FF41),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                context.l10n.settingsRelease,
                style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 2),
              ),
            ),
            const SizedBox(height: 15),
            Text(context.l10n.settingsVersion, style: TextStyle(color: Colors.white54, fontSize: 12)),
            const SizedBox(height: 20),
            const Divider(color: Colors.white24),
            const SizedBox(height: 15),
            Text(
              context.l10n.settingsAboutSystem,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 20),
            Text(
              context.l10n.settingsAboutCopyright,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
            const SizedBox(height: 10),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.l10n.settingsClose, style: TextStyle(color: Color(0xFF00FF41))),
          ),
        ],
      ),
    );
  }

  /// Settings > Language: phone default, English or Spanish. Changes the app
  /// at once and the language the AI writes new item names in.
  Widget _buildLanguageTile(BuildContext context) {
    final l = context.l10n;
    final language = context.watch<AppLanguage>();
    // Picker under the text (not in a trailing slot), so long Spanish
    // labels never squeeze the description into a narrow column.
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(l.languageSection),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.02),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.languageTitle, style: const TextStyle(color: Colors.white, fontSize: 14)),
                const SizedBox(height: 2),
                Text(l.languageSubtitle, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                DropdownButton<AppLanguageChoice>(
                  key: const ValueKey('language-picker'),
                  value: language.choice,
                  isExpanded: true,
                  dropdownColor: Colors.grey[900],
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(value: AppLanguageChoice.system, child: Text(l.languageSystem)),
                    DropdownMenuItem(value: AppLanguageChoice.en, child: Text(l.languageEnglish)),
                    DropdownMenuItem(value: AppLanguageChoice.es, child: Text(l.languageSpanish)),
                  ],
                  onChanged: (c) {
                    if (c != null) language.setChoice(c);
                  },
                ),
              ],
            ),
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
          SnackBar(content: Text(context.l10n.settingsGridResized), backgroundColor: Color(0xFF00FF41))
        );
      }
    } else {
      // Show warning dialog with Export option
      bool? confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          title: Row(
            children: [
              Icon(Icons.warning_amber, color: Colors.redAccent, size: 28),
              SizedBox(width: 10),
              Text(context.l10n.settingsDataLoss, style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.settingsShrinkWarn(endangered.length),
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 15),
              Text(context.l10n.settingsExportBefore, style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 10),
              Text(context.l10n.settingsCannotUndo, style: TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final pm = Provider.of<ProjectManager>(context, listen: false);
                await state.exportData(pm);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.l10n.settingsBackupSaved), backgroundColor: Color(0xFF00FF41))
                );
              },
              child: Text(context.l10n.settingsExportBackup, style: TextStyle(color: Color(0xFF00FF41))),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.l10n.settingsCancel, style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              child: Text(context.l10n.settingsDeleteResize, style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );

      if (confirm == true) {
        await state.setGridDimensionsSafe(r, c);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.settingsGridResizedDeleted(endangered.length)), backgroundColor: Colors.orange)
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

  /// Display label for a stored floor-texture id (the id itself stays in state).
  String _floorLabel(String id) {
    final l = context.l10n;
    switch (id) {
      case 'void':
        return l.settingsFloorVoid;
      case 'concrete':
        return l.settingsFloorConcrete;
      case 'vinyl':
        return l.settingsFloorVinyl;
    }
    return id.toUpperCase();
  }

  /// Helper to get readable theme label
  String _getThemeLabel(String theme) {
    switch (theme) {
      case 'neon': return context.l10n.settingsThemeNeon;
      case 'cyan': return context.l10n.settingsThemeCyan;
      case 'xenon': return context.l10n.settingsThemeXenon;
      case 'amber': return context.l10n.settingsThemeAmber;
      case 'magenta': return context.l10n.settingsThemeMagenta;
      case 'minimalist': return context.l10n.settingsThemeMinimalist;
      case 'trust': return context.l10n.settingsThemeTrust;
      default: return context.l10n.settingsThemeNeon;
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
              ? context.l10n.settingsTestRefilled(count)
              : context.l10n.settingsTestOpen(count))
          : context.l10n.settingsTestFail),
      backgroundColor: Colors.cyan,
      duration: const Duration(seconds: 6),
      action: count > 0
          ? SnackBarAction(
              label: context.l10n.settingsMyRack,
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
            label: Text(inTest ? context.l10n.settingsRefillTest : context.l10n.settingsOpenTest, style: label),
            style: style,
            onPressed: () => _openTestRack(context, state),
          ),
        ),
        if (inTest) ...[
          const SizedBox(height: 10),
          Center(
            child: ElevatedButton.icon(
              icon: const Icon(Icons.home, color: Colors.black),
              label: Text(context.l10n.settingsBackToMine, style: label),
              style: style,
              onPressed: () async {
                final ok = await TestRack.backToMyRack(pm, state);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(ok ? context.l10n.settingsBackOnRack : context.l10n.settingsRackReopenFail),
                  backgroundColor: Colors.cyan,
                ));
              },
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          inTest
              ? context.l10n.settingsInTest
              : context.l10n.settingsTestBlurb,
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
                          pm.hasOpenProject ? pm.projectName : context.l10n.settingsNoProjectOpen,
                          style: TextStyle(
                            color: state.textColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          pm.hasOpenProject 
                              ? context.l10n.settingsOrganizeFolders
                              : context.l10n.settingsCreateOrOpen,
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
                  label: Text(context.l10n.settingsOpenManager),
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
