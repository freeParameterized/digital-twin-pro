import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/l10n.dart';

/// APP RATING: "Perfect Interval" Popup System
/// 
/// TRIGGERS:
/// - After 15 successful bin-swaps OR 5 material changes
/// - Once per session only
/// 
/// GATING:
/// - 4+ Stars: Redirect to Google Play with thank you note
/// - <4 Stars: Prompt for text comments FIRST, then redirect
class ReviewService {
  static bool _hasPromptedThisSession = false;
  static const int triggerThreshold = 15;
  
  /// Check if we should show rating dialog
  static bool shouldPrompt(int operationCount) {
    return !_hasPromptedThisSession && operationCount >= triggerThreshold;
  }
  
  /// Show the rating dialog
  static void showRatingDialog(BuildContext context) {
    if (_hasPromptedThisSession) return;
    _hasPromptedThisSession = true;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _RatingDialog(),
    );
  }
  
  /// Reset for testing (call on logout)
  static void resetSession() {
    _hasPromptedThisSession = false;
  }
}

class _RatingDialog extends StatefulWidget {
  @override
  State<_RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<_RatingDialog> {
  int _selectedRating = 0;
  bool _showFeedbackInput = false;
  final TextEditingController _feedbackController = TextEditingController();
  
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFF00FF41), width: 1),
      ),
      title: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xFF00FF41).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.star_rate, color: Color(0xFF00FF41), size: 40),
          ),
          const SizedBox(height: 15),
          Text(
            context.l10n.reviewTitle,
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.l10n.reviewSubtitle,
            style: TextStyle(color: Colors.white70, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          
          // Star Rating
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              final starIndex = index + 1;
              return GestureDetector(
                onTap: () => setState(() => _selectedRating = starIndex),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    starIndex <= _selectedRating ? Icons.star : Icons.star_border,
                    color: starIndex <= _selectedRating 
                        ? const Color(0xFFFFD700) 
                        : Colors.white38,
                    size: 36,
                  ),
                ),
              );
            }),
          ),
          
          const SizedBox(height: 15),
          
          // Rating Label
          if (_selectedRating > 0)
            Text(
              _getRatingLabel(context.l10n, _selectedRating),
              style: TextStyle(
                color: _selectedRating >= 4 ? const Color(0xFF00FF41) : Colors.orange,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          
          // Feedback Input (for low ratings)
          if (_showFeedbackInput) ...[
            const SizedBox(height: 15),
            TextField(
              controller: _feedbackController,
              maxLines: 3,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: context.l10n.reviewHint,
                hintStyle: const TextStyle(color: Colors.white38),
                filled: true,
                fillColor: Colors.black26,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Colors.white24),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF00FF41)),
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.reviewLater, style: TextStyle(color: Colors.white54)),
        ),
        if (_selectedRating > 0)
          ElevatedButton(
            onPressed: _submitRating,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00FF41),
              foregroundColor: Colors.black,
            ),
            child: Text(_showFeedbackInput ? context.l10n.reviewSubmit : context.l10n.reviewRateNow),
          ),
      ],
    );
  }
  
  String _getRatingLabel(AppLocalizations l, int rating) {
    switch (rating) {
      case 1: return l.reviewRating1;
      case 2: return l.reviewRating2;
      case 3: return l.reviewRating3;
      case 4: return l.reviewRating4;
      case 5: return l.reviewRating5;
      default: return "";
    }
  }
  
  void _submitRating() {
    if (_selectedRating >= 4) {
      // High rating: Go directly to store
      Navigator.pop(context);
      _launchStore(context.l10n.reviewThanksHigh);
    } else {
      // Low rating: Show feedback input first
      if (!_showFeedbackInput) {
        setState(() => _showFeedbackInput = true);
      } else {
        // Submit feedback, then redirect
        _submitFeedback(_feedbackController.text);
        Navigator.pop(context);
        _launchStore(context.l10n.reviewThanksLow);
      }
    }
  }
  
  void _submitFeedback(String feedback) {
    // TODO: Send feedback to backend or analytics
    debugPrint("USER FEEDBACK: $feedback");
  }
  
  Future<void> _launchStore(String message) async {
    // Show thank you message
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFF00FF41),
          duration: const Duration(seconds: 3),
        ),
      );
    }
    
    // Try to open Google Play Store
    final Uri playStoreUri = Uri.parse(
      'https://play.google.com/store/apps/details?id=com.digitaltwin.inventory'
    );
    
    try {
      if (await canLaunchUrl(playStoreUri)) {
        await launchUrl(playStoreUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint("Could not launch store: $e");
    }
  }
  
  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }
}
