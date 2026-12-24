import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:free_inventory_management_system/compat/local_image.dart';
import 'dart:math' as math;
import 'package:free_inventory_management_system/compat/io.dart';
import '../l10n/l10n.dart';

/// CYLINDRICAL FILM CANISTER
/// 
/// A bubbling canister view for box photos using ListWheelScrollView.
/// Features:
/// - Cylindrical perspective with curved Transform matrices
/// - Two rows of two (4 slots) flat/focused, others curve into canister
/// - Transparent-to-black gradient at top/bottom edges
/// - "Comet Tracer" (Yellow Aura) highlights selected photo
class CylindricalAlbumWheel extends StatefulWidget {
  final List<String> imagePaths; // Local file paths
  final Function(String) onImageSelected;
  final VoidCallback onAddPhoto;
  final Color accentColor;

  const CylindricalAlbumWheel({
    Key? key,
    required this.imagePaths,
    required this.onImageSelected,
    required this.onAddPhoto,
    this.accentColor = const Color(0xFF00FF41),
  }) : super(key: key);

  @override
  State<CylindricalAlbumWheel> createState() => _CylindricalAlbumWheelState();
}

class _CylindricalAlbumWheelState extends State<CylindricalAlbumWheel> {
  late FixedExtentScrollController _controller;
  int _centeredIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller = FixedExtentScrollController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 420,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.92),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: widget.accentColor.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: widget.accentColor.withOpacity(0.1),
            blurRadius: 20,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          _buildHeader(),
          
          // The Wheel
          Expanded(
            child: Stack(
              children: [
                // 1. The ListWheelScrollView
                ListWheelScrollView.useDelegate(
                  controller: _controller,
                  itemExtent: 200,
                  perspective: 0.003, // The "Cylindrical" curvature
                  diameterRatio: 1.6,
                  physics: const FixedExtentScrollPhysics(),
                  onSelectedItemChanged: (index) {
                    setState(() => _centeredIndex = index);
                  },
                  childDelegate: ListWheelChildBuilderDelegate(
                    childCount: widget.imagePaths.length + 1, // +1 for "Add New"
                    builder: (context, index) {
                      if (index == widget.imagePaths.length) {
                        return _buildAddButton();
                      }
                      return _buildPhotoCard(widget.imagePaths[index], index == _centeredIndex);
                    },
                  ),
                ),

                // 2. Top Gradient Fade (The "Nothingness" Wrap)
                Positioned(
                  top: 0, left: 0, right: 0, height: 70,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.black, Colors.black.withOpacity(0.0)],
                        ),
                      ),
                    ),
                  ),
                ),
                
                // 3. Bottom Gradient Fade
                Positioned(
                  bottom: 0, left: 0, right: 0, height: 70,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [Colors.black, Colors.black.withOpacity(0.0)],
                        ),
                      ),
                    ),
                  ),
                ),

                // 4. Selection Indicator (Comet Aura)
                IgnorePointer(
                  child: Center(
                    child: Container(
                      height: 200,
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFFFD700).withOpacity(0.4),
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFFD700).withOpacity(0.15),
                            blurRadius: 25,
                            spreadRadius: 3,
                          ),
                        ],
                      ),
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
  
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: widget.accentColor.withOpacity(0.2)),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.camera_alt, color: widget.accentColor, size: 24),
            onPressed: widget.onAddPhoto,
            tooltip: context.l10n.wheelAddPhotoTooltip,
          ),
          Icon(Icons.movie_filter, color: widget.accentColor, size: 24),
          const SizedBox(width: 12),
          Text(
            context.l10n.wheelTitle,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Text(
            context.l10n.wheelReels(widget.imagePaths.length),
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoCard(String imagePath, bool isCentered) {
    final exists = kIsWeb ? imagePath.isNotEmpty : File(imagePath).existsSync();
    
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: isCentered ? [
          BoxShadow(
            color: const Color(0xFFFFD700).withOpacity(0.35),
            blurRadius: 25,
            spreadRadius: 4,
          )
        ] : [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 10,
            spreadRadius: 2,
          )
        ],
        border: isCentered 
          ? Border.all(color: const Color(0xFFFFD700), width: 2.5)
          : Border.all(color: Colors.white24, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Image
            exists 
              ? localFileImage(imagePath, fit: BoxFit.cover)
              : Container(
                  color: Colors.grey[900],
                  child: const Center(
                    child: Icon(Icons.broken_image, color: Colors.white24, size: 48),
                  ),
                ),
            
            // Selection overlay
            if (isCentered)
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => widget.onImageSelected(imagePath),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.4),
                          ],
                        ),
                      ),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: widget.accentColor.withOpacity(0.9),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.fullscreen,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            
            // Index badge
            Positioned(
              top: 8, left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '#${widget.imagePaths.indexOf(imagePath) + 1}',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddButton() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: widget.accentColor.withOpacity(0.4),
          width: 2,
          style: BorderStyle.solid,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onAddPhoto,
          borderRadius: BorderRadius.circular(14),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: widget.accentColor.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add_a_photo,
                    color: widget.accentColor,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.wheelAddReel,
                  style: TextStyle(
                    color: widget.accentColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Show the cylindrical album wheel as a modal bottom sheet
void showCylindricalAlbumWheel(
  BuildContext context, {
  required List<String> imagePaths,
  required Function(String) onImageSelected,
  required VoidCallback onAddPhoto,
  Color accentColor = const Color(0xFF00FF41),
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => CylindricalAlbumWheel(
      imagePaths: imagePaths,
      onImageSelected: (path) {
        Navigator.pop(ctx);
        onImageSelected(path);
      },
      onAddPhoto: () {
        Navigator.pop(ctx);
        onAddPhoto();
      },
      accentColor: accentColor,
    ),
  );
}
