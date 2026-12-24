import 'package:flutter/material.dart';
import 'package:confetti/confetti.dart';
import 'dart:math' as math;
import '../services/auth_service.dart';
import '../l10n/l10n.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late ConfettiController _confettiController;
  final AuthService _authService = AuthService();

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 3));
    _confettiController.play();
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(context.l10n.profileTitle),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircleAvatar(
                  radius: 50,
                  backgroundColor: Color(0xFF1A1A1A),
                  child: Icon(Icons.person, size: 60, color: Color(0xFF00FF41)),
                ),
                const SizedBox(height: 24),
                Text(
                  context.l10n.profileUser,
                  style: TextStyle(color: Colors.white, fontSize: 18, letterSpacing: 2),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  decoration: BoxDecoration(
                    color: (_authService.isTrialUser ? Colors.orangeAccent : Colors.greenAccent).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _authService.isTrialUser ? Colors.orangeAccent : Colors.greenAccent, width: 1),
                  ),
                  child: Text(
                    _authService.isTrialUser ? context.l10n.profileFreeBadge : context.l10n.profileProBadge,
                    style: TextStyle(
                      color: _authService.isTrialUser ? Colors.orangeAccent : Colors.greenAccent,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(color: _authService.isTrialUser ? Colors.orangeAccent : Colors.greenAccent, blurRadius: 10)],
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00FF41),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
                  ),
                  child: Text(context.l10n.profileReturn),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              colors: const [Colors.green, Colors.blue, Colors.pink, Colors.orange, Colors.purple],
              createParticlePath: _drawStar,
            ),
          ),
        ],
      ),
    );
  }

  Path _drawStar(Size size) {
    double degToRad(double deg) => deg * (math.pi / 180.0);
    const numberOfPoints = 5;
    final halfWidth = size.width / 2;
    final externalRadius = halfWidth;
    final internalRadius = halfWidth / 2.5;
    final degreesPerStep = degToRad(360 / numberOfPoints);
    final halfDegreesPerStep = degreesPerStep / 2;
    final path = Path();
    final fullAngle = degToRad(-90);
    path.moveTo(size.width / 2, 0);

    for (double step = 0; step < numberOfPoints; step++) {
      path.lineTo(
        halfWidth + externalRadius * math.cos(step * degreesPerStep + fullAngle),
        halfWidth + externalRadius * math.sin(step * degreesPerStep + fullAngle),
      );
      path.lineTo(
        halfWidth + internalRadius * math.cos(step * degreesPerStep + halfDegreesPerStep + fullAngle),
        halfWidth + internalRadius * math.sin(step * degreesPerStep + halfDegreesPerStep + fullAngle),
      );
    }
    path.close();
    return path;
  }
}
