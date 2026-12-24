import 'package:free_inventory_management_system/compat/io.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path/path.dart' as p;
import '../models/inventory_state.dart';
import '../services/project_manager.dart';
import '../l10n/l10n.dart';

class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key});

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  bool _isExporting = false;

  @override
  Widget build(BuildContext context) {
    final state = Provider.of<InventoryState>(context);
    final pm = Provider.of<ProjectManager>(context);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(context.l10n.exportTitle, style: TextStyle(color: Color(0xFF00FF41), letterSpacing: 2)),
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF00FF41)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildInfoCard(pm),
            const SizedBox(height: 30),
            Text(context.l10n.exportOptions, style: TextStyle(color: Color(0xFF00FF41), fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            const SizedBox(height: 15),
            _buildExportTile(
              title: context.l10n.exportProjectFolder,
              subtitle: context.l10n.exportProjectFolderSub(pm.projectName),
              icon: Icons.folder_zip,
              onTap: () => _handleExport(context, state, pm, useProjectFolder: true),
            ),
            const SizedBox(height: 15),
            _buildExportTile(
              title: context.l10n.exportExternal,
              subtitle: context.l10n.exportExternalSub,
              icon: Icons.share,
              onTap: () => _handleExport(context, state, pm, useProjectFolder: false),
            ),
            if (_isExporting)
              const Padding(
                padding: EdgeInsets.only(top: 30),
                child: Center(child: CircularProgressIndicator(color: Color(0xFF00FF41))),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(ProjectManager pm) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF00FF41).withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2, color: Color(0xFF00FF41), size: 30),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pm.projectName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                    Text(pm.hasOpenProject ? pm.currentProjectDir!.path : context.l10n.exportNoProject, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExportTile({required String title, required String subtitle, required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.02),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF00FF41)),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white24),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleExport(BuildContext context, InventoryState state, ProjectManager pm, {required bool useProjectFolder}) async {
    setState(() => _isExporting = true);
    
    try {
      if (!pm.hasOpenProject) {
        await pm.autoLoadProject();
      }

      final data = state.allTotes.map((t) => t.toMap()).toList();
      final baseName = "Inventory_${pm.projectName}";

      if (useProjectFolder) {
        await pm.exportToCsv(data, baseName);
        await pm.exportToJson(data, baseName);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.exportDone), backgroundColor: Color(0xFF00FF41)),
          );
        }
      } else {
        // Share via SharePlus
        final csvPath = await pm.exportToCsv(data, "${baseName}_share");
        if (csvPath != null) {
          await Share.shareXFiles([XFile(csvPath)], text: 'Digital Twin Inventory Export');
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.exportFailed(e.toString())), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }
}
