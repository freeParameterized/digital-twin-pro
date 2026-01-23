import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

/// Maps screen coordinates to matrix coordinates accounting for zoom and pan
class CoordinateMapper {
  /// Convert screen tap position to matrix row/col
  /// 
  /// [screenPos] - Tap position in screen coordinates
  /// [canvasSize] - Size of the canvas
  /// [transform] - Matrix4 transform from InteractiveViewer
  /// [rows] - Number of rows in the grid
  /// [cols] - Number of columns in the grid
  /// [cellWidth] - Width of each cell in logical units
  /// [cellHeight] - Height of each cell in logical units
  /// 
  /// Returns: (row, col) where row 1 = bottom, row N = top
  static Point<int>? screenToMatrix(
    Offset screenPos,
    Size canvasSize,
    Matrix4 transform,
    int rows,
    int cols,
    double cellWidth,
    double cellHeight,
  ) {
    // Invert the transform to get world coordinates
    final inverted = Matrix4.inverted(transform);
    final worldPos = inverted.transform3(Vector3(screenPos.dx, screenPos.dy, 0.0));
    
    // Calculate grid origin (center of canvas)
    final gridOriginX = canvasSize.width / 2;
    final gridOriginY = canvasSize.height / 2;
    
    // Calculate position relative to grid origin
    final relativeX = worldPos.x - gridOriginX;
    final relativeY = worldPos.y - gridOriginY;
    
    // Convert to column (left to right: 1 to cols)
    final col = math.max(1, math.min(cols, ((relativeX / cellWidth) + (cols / 2)).floor() + 1));
    
    // Convert to row (bottom to top: 1 to rows)
    // Note: Y-axis is inverted in screen coordinates (top = 0, bottom = height)
    // We want row 1 = bottom, row N = top
    final row = math.max(1, math.min(rows, rows - ((relativeY / cellHeight) - (rows / 2)).floor()));
    
    // Validate bounds
    if (row < 1 || row > rows || col < 1 || col > cols) {
      return null;
    }
    
    return Point<int>(row, col);
  }

  /// Convert matrix row/col to screen position
  /// 
  /// Returns the center position of the cell in screen coordinates
  static Offset matrixToScreen(
    int row,
    int col,
    Size canvasSize,
    Matrix4 transform,
    int rows,
    int cols,
    double cellWidth,
    double cellHeight,
  ) {
    // Calculate grid origin
    final gridOriginX = canvasSize.width / 2;
    final gridOriginY = canvasSize.height / 2;
    
    // Calculate cell center in world coordinates
    // Column: -cols/2 to +cols/2, centered at 0
    final worldX = (col - (cols / 2) - 0.5) * cellWidth;
    // Row: -rows/2 to +rows/2, but inverted (row 1 = bottom)
    final worldY = ((rows - row + 1) - (rows / 2) - 0.5) * cellHeight;
    
    // Transform to screen coordinates
    final screenPos = transform.transform3(Vector3(
      gridOriginX + worldX,
      gridOriginY + worldY,
      0.0,
    ));
    
    return Offset(screenPos.x, screenPos.y);
  }

  /// Calculate cell dimensions based on canvas size and grid
  static Size calculateCellSize(
    Size canvasSize,
    int rows,
    int cols,
    double padding,
  ) {
    final availableWidth = canvasSize.width - (padding * 2);
    final availableHeight = canvasSize.height - (padding * 2);
    
    final cellWidth = availableWidth / cols;
    final cellHeight = availableHeight / rows;
    
    return Size(cellWidth, cellHeight);
  }
}

/// Simple Point class for row/col coordinates
class Point<T> {
  final T x;
  final T y;

  Point(this.x, this.y);
  
  @override
  String toString() => 'Point($x, $y)';
}

