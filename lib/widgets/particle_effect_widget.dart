import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/theory_state.dart';

class ParticleEffectWidget extends StatefulWidget {
  const ParticleEffectWidget({super.key});

  @override
  State<ParticleEffectWidget> createState() => _ParticleEffectWidgetState();
}

class _ParticleEffectWidgetState extends State<ParticleEffectWidget>
    with TickerProviderStateMixin {
  final Map<String, AnimationController> _controllers = {};
  final Map<String, List<Particle>> _particleGroups = {};
  final Random _random = Random();

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _createParticlesForNote(String note, Offset position) {
    // Create new animation controller for this note
    final controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    
    _controllers[note] = controller;
    
    // Create particles
    final particles = <Particle>[];
    for (int i = 0; i < 18; i++) {
      particles.add(Particle(
        position: position,
        velocity: Offset(
          (_random.nextDouble() - 0.5) * 3, // Random horizontal drift
          _random.nextDouble() * 4 + 3, // Downward velocity
        ),
        size: _random.nextDouble() * 5 + 2,
        opacity: 0.7 + _random.nextDouble() * 0.3,
        rotation: _random.nextDouble() * 2 * pi,
      ));
    }
    
    _particleGroups[note] = particles;
    controller.forward().then((_) {
      _cleanupNote(note);
    });
  }

  void _cleanupNote(String note) {
    _controllers[note]?.dispose();
    _controllers.remove(note);
    _particleGroups.remove(note);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<TheoryState>(
      builder: (context, state, child) {
        // Check for newly released notes and create particles
        for (final note in state.activeNotes) {
          if (note.isReleased && 
              !_controllers.containsKey(note.note) &&
              note.releaseTime != null) {
            // Small delay before particles start
            Future.delayed(const Duration(milliseconds: 50), () {
              if (mounted) {
                _createParticlesForNote(note.note, note.position);
              }
            });
          }
        }
        
        // Clean up particles for notes that are fully faded
        final activeNoteNames = state.activeNotes
            .where((n) => !n.isReleased || 
                DateTime.now().difference(n.releaseTime!).inMilliseconds < 2000)
            .map((n) => n.note)
            .toSet();
        
        final notesToRemove = _controllers.keys
            .where((note) => !activeNoteNames.contains(note))
            .toList();
        for (final note in notesToRemove) {
          _cleanupNote(note);
        }

        if (_particleGroups.isEmpty) {
          return const SizedBox.shrink();
        }

        return IgnorePointer(
          child: Stack(
            children: _particleGroups.entries.map((entry) {
              final note = entry.key;
              final particles = entry.value;
              final controller = _controllers[note];
              
              if (controller == null) return const SizedBox.shrink();
              
              return AnimatedBuilder(
                animation: controller,
                builder: (context, child) {
                  return CustomPaint(
                    painter: ParticlePainter(
                      particles,
                      controller.value,
                    ),
                    size: Size.infinite,
                  );
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

class Particle {
  Offset position;
  Offset velocity;
  double size;
  double opacity;
  double rotation;

  Particle({
    required this.position,
    required this.velocity,
    required this.size,
    required this.opacity,
    required this.rotation,
  });
}

class ParticlePainter extends CustomPainter {
  final List<Particle> particles;
  final double progress;

  ParticlePainter(this.particles, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    for (final particle in particles) {
      // Calculate current position with gravity
      final gravity = 0.5; // Gravity effect
      final currentPosition = Offset(
        particle.position.dx + (particle.velocity.dx * progress * 60),
        particle.position.dy + 
            (particle.velocity.dy * progress * 60) + 
            (gravity * progress * progress * 500), // Gravity acceleration
      );

      // Fade out over time
      final currentOpacity = particle.opacity * (1 - progress);
      final currentSize = particle.size * (1 - progress * 0.3);

      if (currentOpacity <= 0 || currentSize <= 0) continue;

      final paint = Paint()
        ..color = Colors.blue.withValues(alpha: currentOpacity)
        ..style = PaintingStyle.fill;

      // Save canvas state for rotation
      canvas.save();
      canvas.translate(currentPosition.dx, currentPosition.dy);
      canvas.rotate(particle.rotation + (progress * 0.5)); // Slight rotation

      // Draw note-head shaped particle (ellipse)
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: currentSize,
          height: currentSize * 0.7,
        ),
        paint,
      );

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
