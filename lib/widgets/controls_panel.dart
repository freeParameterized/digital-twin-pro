import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/theory_state.dart';
import '../utils/music_utils.dart';
import '../services/audio_service.dart';

class ControlsPanel extends StatefulWidget {
  const ControlsPanel({super.key});

  @override
  State<ControlsPanel> createState() => _ControlsPanelState();
}

class _ControlsPanelState extends State<ControlsPanel> {
  final AudioService _audioService = AudioService();
  Timer? _metronomeTimer;
  Timer? _durationUpdateTimer;

  @override
  void initState() {
    super.initState();
    // Update detected duration every 50ms for real-time feedback
    _durationUpdateTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (mounted) {
        final state = Provider.of<TheoryState>(context, listen: false);
        state.updateDetectedDuration();
      }
    });
  }

  @override
  void dispose() {
    _metronomeTimer?.cancel();
    _durationUpdateTimer?.cancel();
    super.dispose();
  }

  void _startMetronome(double bpm) {
    _metronomeTimer?.cancel();
    final interval = Duration(milliseconds: (60000 / bpm).round());
    
    _metronomeTimer = Timer.periodic(interval, (timer) {
      _audioService.playMetronomeClick();
    });
  }

  void _stopMetronome() {
    _metronomeTimer?.cancel();
    _metronomeTimer = null;
  }
  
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
        // Handle metronome
        if (state.metronomeEnabled) {
          _startMetronome(state.detectedBPM);
        } else {
          _stopMetronome();
        }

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
            child: state.controlsMinimized
                ? _buildMinimizedView(context, state)
                : _buildExpandedView(context, state),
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
          state.toggleControlsMinimized();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Scale/Mode + Root
              Row(
                children: [
                  Text(
                    '${state.rootNote} ${_getModeName(state.currentMode)}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              // BPM
              Row(
                children: [
                  Text(
                    '${state.detectedBPM.toStringAsFixed(0)} BPM',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    state.controlsMinimized ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                  ),
                ],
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
              state.toggleControlsMinimized();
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
          // Full controls
          SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // BPM Display and Controls
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'BPM',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        // Metronome toggle
                        Row(
                          children: [
                            Switch(
                              value: state.metronomeEnabled,
                              onChanged: (value) {
                                HapticFeedback.selectionClick();
                                state.toggleMetronome();
                              },
                            ),
                            const Text('Metronome'),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // BPM value with controls
                    Row(
                      children: [
                        // Decrease button
                        IconButton(
                          icon: const Icon(Icons.remove),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            state.setBPM((state.detectedBPM - 1).clamp(30.0, 300.0));
                          },
                        ),
                        // BPM display and manual entry
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _showBPMDialog(context, state),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                border: Border.all(color: Theme.of(context).colorScheme.primary),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                state.detectedBPM.toStringAsFixed(0),
                                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                        // Increase button
                        IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            state.setBPM((state.detectedBPM + 1).clamp(30.0, 300.0));
                          },
                        ),
                      ],
                    ),
                    // BPM Slider
                    Slider(
                      value: state.detectedBPM,
                      min: 30,
                      max: 300,
                      divisions: 270,
                      label: state.detectedBPM.toStringAsFixed(0),
                      onChanged: (value) {
                        HapticFeedback.selectionClick();
                        state.setBPM(value);
                      },
                    ),
                    // Tap to set BPM button
                    ElevatedButton.icon(
                      icon: const Icon(Icons.touch_app),
                      label: const Text('Tap to Set BPM'),
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        _startTapToSetBPM(context, state);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                
                // Scale/Mode selector - horizontally scrollable
                Text(
                  'Scale/Mode',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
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
                const SizedBox(height: 16),
                
                // Root note picker
                Row(
                  children: [
                    Text(
                      'Root Note: ',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    DropdownButton<String>(
                      value: state.rootNote,
                      items: MusicUtils.chromaticNotes.map((note) {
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
                  ],
                ),
                const SizedBox(height: 16),
                
                // Time signature
                Row(
                  children: [
                    Text(
                      'Time Signature: ',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    DropdownButton<int>(
                      value: state.beatsPerMeasure,
                      items: [2, 3, 4, 6, 9, 12].map((beats) {
                        return DropdownMenuItem(
                          value: beats,
                          child: Text('$beats/4'),
                        );
                      }).toList(),
                      onChanged: (int? newValue) {
                        if (newValue != null) {
                          HapticFeedback.selectionClick();
                          state.setTimeSignature(newValue, 4);
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                
                // Rhythm selector (for display reference)
                Text(
                  'Note Duration (Display)',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    _buildDurationButton(context, state, NoteDuration.whole, '𝅝'),
                    _buildDurationButton(context, state, NoteDuration.half, '𝅗'),
                    _buildDurationButton(context, state, NoteDuration.quarter, '♩'),
                    _buildDurationButton(context, state, NoteDuration.eighth, '♪'),
                    _buildDurationButton(context, state, NoteDuration.sixteenth, '♬'),
                  ],
                ),
                if (state.currentTriplet != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Triplet detected!',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showBPMDialog(BuildContext context, TheoryState state) {
    final controller = TextEditingController(
      text: state.detectedBPM.toStringAsFixed(0),
    );
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set BPM'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'BPM (30-300)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final bpm = double.tryParse(controller.text);
              if (bpm != null && bpm >= 30 && bpm <= 300) {
                state.setBPM(bpm);
                Navigator.pop(context);
              }
            },
            child: const Text('Set'),
          ),
        ],
      ),
    );
  }
  
  void _startTapToSetBPM(BuildContext context, TheoryState state) {
    // Tap-to-set BPM uses the existing BPM detection from note taps
    // Users can tap notes on the fretboard to set BPM automatically
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Tap notes on the fretboard to automatically detect BPM'),
        duration: Duration(seconds: 2),
      ),
    );
  }
  
  Widget _buildDurationButton(
    BuildContext context,
    TheoryState state,
    NoteDuration duration,
    String symbol,
  ) {
    final isSelected = state.selectedDuration == duration;
    final isDetected = state.detectedDuration == duration;
    
    // Visual feedback: detected duration lights up
    Color buttonColor;
    Color textColor;
    
    if (isDetected) {
      // Light up when detected (bright highlight)
      buttonColor = Colors.yellow.withValues(alpha: 0.8);
      textColor = Colors.black;
    } else if (isSelected) {
      // Selected but not currently detected
      buttonColor = Theme.of(context).colorScheme.primaryContainer;
      textColor = Theme.of(context).colorScheme.primary;
    } else {
      // Default
      buttonColor = Colors.transparent;
      textColor = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);
    }
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      child: IconButton(
        icon: Text(
          symbol,
          style: TextStyle(
            fontSize: 24,
            color: textColor,
            fontWeight: isDetected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        onPressed: () {
          HapticFeedback.selectionClick();
          state.setDuration(duration);
        },
        style: IconButton.styleFrom(
          backgroundColor: buttonColor,
        ),
      ),
    );
  }
}
