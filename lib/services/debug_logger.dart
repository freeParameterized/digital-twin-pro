import 'package:flutter/foundation.dart';

class DebugLogger extends ChangeNotifier {
  static final DebugLogger _instance = DebugLogger._internal();
  factory DebugLogger() => _instance;
  DebugLogger._internal();

  final List<String> _logs = [];
  List<String> get logs => List.unmodifiable(_logs);

  void log(String message) {
    final timestamp = DateTime.now().toString().split('.').first.split(' ').last;
    final logEntry = "[$timestamp] $message";
    _logs.insert(0, logEntry);
    if (_logs.length > 500) _logs.removeLast();
    debugPrint(logEntry);
    notifyListeners();
  }

  void clear() {
    _logs.clear();
    notifyListeners();
  }
}
