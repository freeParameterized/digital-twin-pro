import 'package:flutter/material.dart';

class PhysicsEngine {
  // ISO ANGLE: approx 26.565 degrees (standard isometric 2:1 pixel ratio)
  // Vector: Move 2 pixels Left, 1 pixel Down to come "out" of the screen
  static const Offset isoVector = Offset(-2.0, 1.0); 
  
  static const double unlockThreshold = 80.0; // Pixels to pull before popping free

  /// Projects a raw drag delta onto the constrained isometric rail.
  /// Returns the point along the rail where the tote should appear.
  static Offset calculateSlidePosition(Offset start, Offset current) {
    Offset delta = current - start;
    
    // Normalize isoVector
    double mag = isoVector.distance;
    Offset unitVector = isoVector / mag;
    
    // Dot Product to find projection magnitude
    double projection = delta.dx * unitVector.dx + delta.dy * unitVector.dy;
    
    // Clamp: Can only pull OUT (positive), not push IN
    if (projection < 0) projection = 0;
    
    return start + (unitVector * projection);
  }

  /// Returns true if the user has pulled far enough to "unlock" the tote
  static bool checkUnlock(Offset start, Offset current) {
    return (start - current).distance > unlockThreshold;
  }
  
  /// Snapping Logic: Find the nearest valid grid slot
  static Point? findSnapTarget(Offset currentPos, Size gridSize, int rows, int cols) {
    // Simple grid logic - refine based on your coordinate mapper
    // This is a placeholder for the logic that maps (x,y) -> (row, col)
    return null; // Implemented in Canvas using CoordinateMapper
  }
}

class Point {
  final int row;
  final int col;
  Point(this.row, this.col);
}
