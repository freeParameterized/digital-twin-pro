import 'package:free_inventory_management_system/compat/io.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';
import '../services/project_manager.dart';
import '../models/inventory_state.dart';

/// PROJECT MANAGEMENT SCREEN
/// 
/// Provides UI for:
/// - New Project (Save As)
/// - Open Project
/// - Import Data (CSV)
/// - View project info and recent projects
class ProjectScreen extends StatefulWidget {
  const ProjectScreen({super.key});

  @override
  State<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends State<ProjectScreen> {
  final TextEditingController _projectNameController = TextEditingController();
  bool _isLoading = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    // Load recent projects on init
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pm = Provider.of<ProjectManager>(context, listen: false);
      pm.loadRecentProjects();
    });
  }

  @override
  void dispose() {
    _projectNameController.dispose();
    super.dispose();
  }

  void _showStatus(String message, {bool isError = false}) {
    setState(() {
      _statusMessage = message;
      _isError = isError;
    });
    
    // Auto-clear after 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _statusMessage = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final pm = Provider.of<ProjectManager>(context);
    final state = Provider.of<InventoryState>(context);
    
    return Scaffold(
      backgroundColor: state.bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'PROJECT MANAGER',
          style: TextStyle(
            color: state.accentColor,
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: state.accentColor),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (pm.hasOpenProject && pm.isDirty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'UNSAVED',
                    style: TextStyle(color: Colors.orange, fontSize: 12),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: state.accentColor),
                  const SizedBox(height: 16),
                  Text('Processing...', style: TextStyle(color: state.textColor)),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // STATUS MESSAGE
                  if (_statusMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: _isError 
                            ? Colors.red.withOpacity(0.2)
                            : state.accentColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _isError ? Colors.red : state.accentColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isError ? Icons.error_outline : Icons.check_circle_outline,
                            color: _isError ? Colors.red : state.accentColor,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _statusMessage!,
                              style: TextStyle(color: state.textColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  
                  // CURRENT PROJECT INFO
                  if (pm.hasOpenProject) ...[
                    _buildCurrentProjectCard(pm, state),
                    const SizedBox(height: 24),
                  ],
                  
                  // ACTION BUTTONS
                  _buildSectionHeader('ACTIONS', state),
                  const SizedBox(height: 12),
                  
                  _buildActionButtons(pm, state),
                  
                  const SizedBox(height: 32),
                  
                  // DATA FILES (if project open)
                  if (pm.hasOpenProject) ...[
                    _buildSectionHeader('PROJECT DATA', state),
                    const SizedBox(height: 12),
                    _buildDataFilesList(pm, state),
                    const SizedBox(height: 32),
                  ],
                  
                  // RECENT PROJECTS
                  _buildSectionHeader('RECENT PROJECTS', state),
                  const SizedBox(height: 12),
                  _buildRecentProjectsList(pm, state),
                ],
              ),
            ),
    );
  }

  Widget _buildSectionHeader(String title, InventoryState state) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: state.accentColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: TextStyle(
            color: state.textColor.withOpacity(0.7),
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildCurrentProjectCard(ProjectManager pm, InventoryState state) {
    final meta = pm.projectMetadata;
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: state.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: state.accentColor.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: state.accentColor.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: state.accentColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.folder_open, color: state.accentColor, size: 32),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pm.projectName,
                      style: TextStyle(
                        color: state.textColor,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pm.currentProjectDir!.path,
                      style: TextStyle(
                        color: state.textColor.withOpacity(0.5),
                        fontSize: 11,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.copy, size: 20),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: pm.currentProjectDir!.path));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Path copied: ${pm.currentProjectDir!.path}', maxLines: 2)),
                  );
                },
                tooltip: 'Copy path',
              ),
              IconButton(
                icon: const Icon(Icons.folder_open, size: 20),
                onPressed: () async {
                  final dir = p.dirname(pm.currentProjectDir!.path);
                  final uri = Uri.file(dir);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                tooltip: 'Open in file manager',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: state.textColor.withOpacity(0.1)),
          const SizedBox(height: 12),
          
          // Metadata rows
          _buildMetaRow('Created', _formatDate(meta['created']), state),
          _buildMetaRow('Last Modified', _formatDate(meta['lastModified']), state),
          if (meta['toteCount'] != null)
            _buildMetaRow('Totes', '${meta['toteCount']}', state),
          if (meta['description']?.isNotEmpty ?? false)
            _buildMetaRow('Description', meta['description'], state),
          
          const SizedBox(height: 16),
          
          // Save button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                setState(() => _isLoading = true);
                pm.syncMetadataFromState(state.getUiStateForConfig());
                final allPhotos = state.getAllPhotosForExport();
                final success = allPhotos.isNotEmpty
                    ? await pm.saveFullProject(allPhotos)
                    : await pm.saveProject();
                setState(() => _isLoading = false);
                _showStatus(
                  success ? 'Project saved successfully' : 'Failed to save project',
                  isError: !success,
                );
              },
              icon: const Icon(Icons.save),
              label: const Text('SAVE PROJECT'),
              style: ElevatedButton.styleFrom(
                backgroundColor: state.accentColor,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaRow(String label, String? value, InventoryState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                color: state.textColor.withOpacity(0.5),
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value ?? '-',
              style: TextStyle(color: state.textColor, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(ProjectManager pm, InventoryState state) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        // NEW PROJECT
        _buildActionButton(
          icon: Icons.create_new_folder,
          label: 'NEW PROJECT',
          color: state.accentColor,
          onPressed: () => _showNewProjectDialog(pm, state),
        ),
        
        // OPEN PROJECT
        _buildActionButton(
          icon: Icons.folder_open,
          label: 'OPEN PROJECT',
          color: Colors.blue,
          onPressed: () => _openProject(pm, state),
        ),
        
        // IMPORT CSV (only if project open)
        if (pm.hasOpenProject)
          _buildActionButton(
            icon: Icons.upload_file,
            label: 'IMPORT CSV',
            color: Colors.orange,
            onPressed: () => _importCsv(pm),
          ),
        
        // CLOSE PROJECT (only if project open)
        if (pm.hasOpenProject)
          _buildActionButton(
            icon: Icons.close,
            label: 'CLOSE PROJECT',
            color: Colors.red.shade400,
            onPressed: () => _closeProject(pm, state),
          ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 160,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: color.withOpacity(0.15),
          foregroundColor: color,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: color.withOpacity(0.3)),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDataFilesList(ProjectManager pm, InventoryState state) {
    return FutureBuilder<List<File>>(
      future: pm.listDataFiles(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: state.cardColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.folder_off, color: state.textColor.withOpacity(0.3), size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'No data files yet',
                    style: TextStyle(color: state.textColor.withOpacity(0.5)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Import a CSV to get started',
                    style: TextStyle(color: state.textColor.withOpacity(0.3), fontSize: 12),
                  ),
                ],
              ),
            ),
          );
        }
        
        return Container(
          decoration: BoxDecoration(
            color: state.cardColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: snapshot.data!.length,
            separatorBuilder: (_, __) => Divider(
              height: 1,
              color: state.textColor.withOpacity(0.1),
            ),
            itemBuilder: (context, index) {
              final file = snapshot.data![index];
              final fileName = p.basename(file.path);
              
              return ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.table_chart, color: Colors.green, size: 24),
                ),
                title: Text(
                  fileName,
                  style: TextStyle(color: state.textColor, fontSize: 14),
                ),
                subtitle: FutureBuilder<FileStat>(
                  future: file.stat(),
                  builder: (_, statSnap) {
                    if (!statSnap.hasData) return const SizedBox.shrink();
                    return Text(
                      '${_formatFileSize(statSnap.data!.size)} • ${_formatDate(statSnap.data!.modified.toIso8601String())}',
                      style: TextStyle(color: state.textColor.withOpacity(0.5), fontSize: 11),
                    );
                  },
                ),
                trailing: IconButton(
                  icon: Icon(Icons.visibility, color: state.accentColor),
                  onPressed: () => _previewCsv(pm, file, state),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildRecentProjectsList(ProjectManager pm, InventoryState state) {
    if (pm.recentProjects.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: state.cardColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.history, color: state.textColor.withOpacity(0.3), size: 48),
              const SizedBox(height: 12),
              Text(
                'No recent projects',
                style: TextStyle(color: state.textColor.withOpacity(0.5)),
              ),
            ],
          ),
        ),
      );
    }
    
    return Container(
      decoration: BoxDecoration(
        color: state.cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: pm.recentProjects.length,
        separatorBuilder: (_, __) => Divider(
          height: 1,
          color: state.textColor.withOpacity(0.1),
        ),
        itemBuilder: (context, index) {
          final projectPath = pm.recentProjects[index];
          final projectName = p.basename(projectPath);
          final isCurrentProject = pm.currentProjectDir?.path == projectPath;
          
          return ListTile(
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isCurrentProject 
                    ? state.accentColor.withOpacity(0.2)
                    : state.textColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isCurrentProject ? Icons.folder_open : Icons.folder,
                color: isCurrentProject ? state.accentColor : state.textColor.withOpacity(0.5),
                size: 24,
              ),
            ),
            title: Text(
              projectName,
              style: TextStyle(
                color: state.textColor,
                fontSize: 14,
                fontWeight: isCurrentProject ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            subtitle: Text(
              p.dirname(projectPath),
              style: TextStyle(color: state.textColor.withOpacity(0.5), fontSize: 11),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: isCurrentProject
                ? Chip(
                    label: const Text('OPEN', style: TextStyle(fontSize: 10)),
                    backgroundColor: state.accentColor.withOpacity(0.2),
                    side: BorderSide.none,
                    padding: EdgeInsets.zero,
                  )
                : IconButton(
                    icon: const Icon(Icons.arrow_forward_ios, size: 16),
                    color: state.textColor.withOpacity(0.3),
                    onPressed: () => _openProjectPath(pm, projectPath, state),
                  ),
            onTap: isCurrentProject ? null : () => _openProjectPath(pm, projectPath, state),
          );
        },
      ),
    );
  }

  // ===========================================================================
  // ACTIONS
  // ===========================================================================

  void _showNewProjectDialog(ProjectManager pm, InventoryState state) {
    _projectNameController.clear();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: state.cardColor,
        title: Text('New Project', style: TextStyle(color: state.textColor)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _projectNameController,
              style: TextStyle(color: state.textColor),
              decoration: InputDecoration(
                labelText: 'Project Name',
                labelStyle: TextStyle(color: state.textColor.withOpacity(0.5)),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: state.textColor.withOpacity(0.3)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: state.accentColor),
                ),
              ),
              autofocus: true,
              onSubmitted: (_) => _createNewProject(pm, state, ctx),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('CANCEL', style: TextStyle(color: state.textColor.withOpacity(0.5))),
          ),
          ElevatedButton(
            onPressed: () => _createNewProject(pm, state, ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: state.accentColor,
              foregroundColor: Colors.black,
            ),
            child: const Text('CREATE'),
          ),
        ],
      ),
    );
  }

  Future<void> _createNewProject(ProjectManager pm, InventoryState state, BuildContext dialogContext) async {
    final name = _projectNameController.text.trim();
    if (name.isEmpty) {
      _showStatus('Please enter a project name', isError: true);
      return;
    }
    
    Navigator.pop(dialogContext);
    setState(() => _isLoading = true);
    
    final success = await pm.saveAs(name);
    
    if (success && pm.currentProjectDir != null) {
      await state.loadFromProject(pm.currentProjectDir!.path, pm.projectMetadata);
    }
    setState(() => _isLoading = false);
    _showStatus(
      success 
          ? 'Project "$name" created successfully'
          : 'Failed to create project',
      isError: !success,
    );
  }

  Future<void> _openProject(ProjectManager pm, InventoryState state) async {
    setState(() => _isLoading = true);
    
    final success = await pm.openWithPicker();
    
    if (success && pm.currentProjectDir != null) {
      await state.loadFromProject(pm.currentProjectDir!.path, pm.projectMetadata);
      if (mounted) _showStatus('Project "${pm.projectName}" opened');
    } else if (!success) {
      if (mounted) _showStatus('Failed to open project or cancelled', isError: true);
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _openProjectPath(ProjectManager pm, String path, InventoryState state) async {
    setState(() => _isLoading = true);
    
    final success = await pm.openProject(path);
    
    if (success) {
      await state.loadFromProject(path, pm.projectMetadata);
      if (mounted) _showStatus('Project "${pm.projectName}" opened');
    } else {
      if (mounted) _showStatus('Failed to open project', isError: true);
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _importCsv(ProjectManager pm) async {
    setState(() => _isLoading = true);
    
    final importedPath = await pm.importCsvWithPicker();
    
    setState(() => _isLoading = false);
    
    if (importedPath != null) {
      _showStatus('CSV imported: ${p.basename(importedPath)}');
    } else {
      _showStatus('Import cancelled or failed', isError: true);
    }
  }

  Future<void> _closeProject(ProjectManager pm, InventoryState state) async {
    if (pm.isDirty) {
      final shouldSave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: state.cardColor,
          title: const Text('Unsaved Changes'),
          content: const Text('Save changes before closing?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('DISCARD'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('SAVE'),
            ),
          ],
        ),
      );
      if (shouldSave == true) pm.syncMetadataFromState(state.getUiStateForConfig());
      await pm.closeProject(save: shouldSave ?? false);
    } else {
      await pm.closeProject(save: false);
    }
    await state.initialize();
    if (mounted) _showStatus('Project closed');
  }

  Future<void> _previewCsv(ProjectManager pm, File file, InventoryState state) async {
    setState(() => _isLoading = true);
    
    final data = await pm.parseCsv(file.path);
    
    setState(() => _isLoading = false);
    
    if (!mounted) return;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: state.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.3,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.table_chart, color: Colors.green),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      p.basename(file.path),
                      style: TextStyle(color: state.textColor, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(
                    '${data.length} rows',
                    style: TextStyle(color: state.textColor.withOpacity(0.5)),
                  ),
                ],
              ),
            ),
            Divider(color: state.textColor.withOpacity(0.1)),
            Expanded(
              child: data.isEmpty
                  ? Center(child: Text('No data', style: TextStyle(color: state.textColor)))
                  : ListView.builder(
                      controller: scrollController,
                      itemCount: data.length,
                      itemBuilder: (_, index) {
                        final row = data[index];
                        return ListTile(
                          dense: true,
                          title: Text(
                            row.entries.take(3).map((e) => '${e.key}: ${e.value}').join(' • '),
                            style: TextStyle(color: state.textColor, fontSize: 12),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // HELPERS
  // ===========================================================================

  String _formatDate(String? isoDate) {
    if (isoDate == null) return '-';
    try {
      final dt = DateTime.parse(isoDate);
      return '${dt.month}/${dt.day}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return isoDate;
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
