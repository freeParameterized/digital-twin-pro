import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Required for Clipboard
import 'package:provider/provider.dart';
import '../services/debug_logger.dart';
import '../l10n/l10n.dart';

/// CONSOLE GATE: Only "debug" commands are valid
/// All other inputs do nothing
class ConsoleScreen extends StatefulWidget {
  const ConsoleScreen({super.key});

  @override
  State<ConsoleScreen> createState() => _ConsoleScreenState();
}

class _ConsoleScreenState extends State<ConsoleScreen> {
  final TextEditingController _commandController = TextEditingController();
  String? _commandResult;
  bool _commandInvalid = false;
  
  void _executeCommand(String cmd) {
    final trimmed = cmd.trim().toLowerCase();
    
    // CONSOLE GATE: Only "debug" or "Debug" commands are valid
    if (trimmed == 'debug') {
      setState(() {
        _commandInvalid = false;
        _commandResult = context.l10n.consoleDebugOn;
      });
      DebugLogger().log("DEBUG: Console debug mode activated");
    } else if (trimmed == 'clear') {
      DebugLogger().clear();
      setState(() {
        _commandInvalid = false;
        _commandResult = context.l10n.consoleLogsCleared;
      });
    } else if (trimmed == 'help') {
      setState(() {
        _commandInvalid = false;
        _commandResult = context.l10n.consoleHelpText;
      });
    } else if (trimmed.isNotEmpty) {
      // GATE: Invalid command - do nothing, show hint
      setState(() {
        _commandInvalid = true;
        _commandResult = context.l10n.consoleInvalid;
      });
    }
    
    _commandController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(context.l10n.consoleTitle, style: TextStyle(color: Color(0xFF00FF41), letterSpacing: 2)),
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF00FF41)),
        actions: [
          // COPY TO CLIPBOARD
          IconButton(
            icon: const Icon(Icons.copy, color: Colors.white),
            tooltip: context.l10n.consoleCopyTooltip,
            onPressed: () {
              String allLogs = DebugLogger().logs.join("\n");
              Clipboard.setData(ClipboardData(text: allLogs));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(context.l10n.consoleCopied),
                  backgroundColor: Color(0xFF00FF41),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_sweep, color: Colors.redAccent),
            tooltip: context.l10n.consoleClearTooltip,
            onPressed: () => DebugLogger().clear(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Command Input
          Container(
            padding: const EdgeInsets.all(15),
            color: const Color(0xFF0A0A0A),
            child: Row(
              children: [
                const Text("> ", style: TextStyle(color: Color(0xFF00FF41), fontSize: 14, fontFamily: 'monospace')),
                Expanded(
                  child: TextField(
                    controller: _commandController,
                    style: const TextStyle(color: Color(0xFF00FF41), fontFamily: 'monospace', fontSize: 12),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: context.l10n.consoleHint,
                      hintStyle: TextStyle(color: Colors.white24, fontSize: 11),
                    ),
                    onSubmitted: _executeCommand,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Color(0xFF00FF41), size: 18),
                  onPressed: () => _executeCommand(_commandController.text),
                ),
              ],
            ),
          ),
          
          // Command Result
          if (_commandResult != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
              color: const Color(0xFF1A1A0A),
              child: Text(
                _commandResult!,
                style: TextStyle(
                  color: _commandInvalid ? Colors.redAccent : Colors.yellow,
                  fontFamily: 'monospace',
                  fontSize: 11,
                ),
              ),
            ),
          
          // Logs
          Expanded(
            child: Consumer<DebugLogger>(
              builder: (context, logger, _) {
                if (logger.logs.isEmpty) {
                  return Center(
                    child: Text(context.l10n.consoleNoLogs, style: TextStyle(color: Colors.white24, fontSize: 10, letterSpacing: 2)),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(15),
                  itemCount: logger.logs.length,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      logger.logs[i],
                      style: const TextStyle(
                        color: Color(0xFF00FF41),
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
  
  @override
  void dispose() {
    _commandController.dispose();
    super.dispose();
  }
}
