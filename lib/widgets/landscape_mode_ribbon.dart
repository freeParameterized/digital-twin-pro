import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/theory_state.dart';

class LandscapeModeRibbon extends StatefulWidget {
  const LandscapeModeRibbon({super.key});

  @override
  State<LandscapeModeRibbon> createState() => _LandscapeModeRibbonState();
}

class _LandscapeModeRibbonState extends State<LandscapeModeRibbon> {
  bool _expanded = false;
  
  String _getModeName(ScaleMode mode) {
    switch (mode) {
      case ScaleMode.major: return 'Major';
      case ScaleMode.dorian: return 'Dorian';
      case ScaleMode.phrygian: return 'Phrygian';
      case ScaleMode.lydian: return 'Lydian';
      case ScaleMode.mixolydian: return 'Mixolydian';
      case ScaleMode.aeolian: return 'Aeolian';
      case ScaleMode.locrian: return 'Locrian';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TheoryState>(
      builder: (context, state, child) {
        return AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: _expanded
                ? _buildExpandedView(context, state)
                : _buildMinimizedView(context, state),
          ),
        );
      },
    );
  }
  
  Widget _buildMinimizedView(BuildContext context, TheoryState state) {
    return SafeArea(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _expanded = true;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${state.rootNote} ${_getModeName(state.currentMode)}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Icon(
                Icons.expand_less,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildExpandedView(BuildContext context, TheoryState state) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Minimize button
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                _expanded = false;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.expand_more,
                    size: 20,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ],
              ),
            ),
          ),
          // Mode selector
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                // Root note picker
                DropdownButton<String>(
                  value: state.rootNote,
                  items: const ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']
                      .map((note) {
                    return DropdownMenuItem(
                      value: note,
                      child: Text(note),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      HapticFeedback.selectionClick();
                      state.setRootNote(newValue);
                    }
                  },
                ),
                const SizedBox(width: 16),
                // Mode buttons
                SegmentedButton<ScaleMode>(
                  segments: const [
                    ButtonSegment(value: ScaleMode.major, label: Text('Major')),
                    ButtonSegment(value: ScaleMode.dorian, label: Text('Dorian')),
                    ButtonSegment(value: ScaleMode.phrygian, label: Text('Phrygian')),
                    ButtonSegment(value: ScaleMode.lydian, label: Text('Lydian')),
                    ButtonSegment(value: ScaleMode.mixolydian, label: Text('Mixolydian')),
                    ButtonSegment(value: ScaleMode.aeolian, label: Text('Aeolian')),
                    ButtonSegment(value: ScaleMode.locrian, label: Text('Locrian')),
                  ],
                  selected: {state.currentMode},
                  onSelectionChanged: (Set<ScaleMode> newSelection) {
                    HapticFeedback.selectionClick();
                    state.setMode(newSelection.first);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

