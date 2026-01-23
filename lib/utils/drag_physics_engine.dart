import 'package:flutter/material.dart';

enum DragState { idle, slidingOut, carrying, inserting }

class DragController extends ChangeNotifier {
  DragState state = DragState.idle;
  Offset currentPos = Offset.zero;
  Offset startPos = Offset.zero;
  String? draggingToteId;
  double slideProgress = 0.0; // 0.0 to 1.0
  
  // Slide Vector for Iso Mode: Offset(-1, 0.5)
  static const Offset slideVector = Offset(-1.0, 0.5);
  static const double slideThreshold = 50.0;

  void startDrag(String toteId, Offset pos) {
    state = DragState.slidingOut;
    draggingToteId = toteId;
    startPos = pos;
    currentPos = pos;
    slideProgress = 0.0;
    notifyListeners();
  }

  void updateDrag(Offset pos, bool isIsoView) {
    currentPos = pos;
    if (state == DragState.slidingOut && isIsoView) {
      final delta = pos - startPos;
      // Project delta onto slideVector
      // Project v onto u: (v.u / u.u) * u
      final dotProduct = delta.dx * slideVector.dx + delta.dy * slideVector.dy;
      final vectorMagSq = slideVector.dx * slideVector.dx + slideVector.dy * slideVector.dy;
      final projectionScalar = dotProduct / vectorMagSq;
      
      slideProgress = (projectionScalar / slideThreshold).clamp(0.0, 1.0);
      
      if (slideProgress >= 1.0) {
        state = DragState.carrying;
      }
    } else if (state == DragState.slidingOut && !isIsoView) {
      // Front view immediately becomes carrying or has a simpler threshold
      final delta = (pos - startPos).distance;
      if (delta > 20.0) {
        state = DragState.carrying;
      }
    }
    notifyListeners();
  }

  void endDrag() {
    state = DragState.inserting;
    // Animation for sliding in would happen here before going idle
    notifyListeners();
    
    // For now, reset to idle
    state = DragState.idle;
    draggingToteId = null;
    slideProgress = 0.0;
    notifyListeners();
  }
}
