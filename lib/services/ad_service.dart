import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'debug_logger.dart';

class AdService {
  AdService._internal();

  static final AdService _instance = AdService._internal();
  static AdService get instance => _instance;

  InterstitialAd? _interstitialAd;
  bool _isLoading = false;
  DateTime? _lastShownAt;

  // TESTING: No cooldown - show ad every database open
  static const Duration _cooldown = Duration(seconds: 0);

  String get _adUnitId {
    // PRODUCTION: Force real ads from .env
    final envId = dotenv.env['ADMOB_INTERSTITIAL_ID'];
    if (envId != null && envId.trim().isNotEmpty) {
      return envId.trim();
    }
    
    // FALLBACK: Use Test ID in Debug mode, empty in Production (to force failure)
    if (kDebugMode) {
      return 'ca-app-pub-3940256099942544/1033173712'; 
    }
    
    DebugLogger().log("ADMOB ERROR: ADMOB_INTERSTITIAL_ID missing in Production!");
    return "";
  }

  Future<void> initialize() async {
    DebugLogger().log("ADMOB: Initializing AdService...");
    await MobileAds.instance.initialize();
    _loadInterstitial();
  }

  void _loadInterstitial() {
    if (_isLoading) return;
    
    final id = _adUnitId;
    if (id.isEmpty) {
      DebugLogger().log("ADMOB: Skipping load - no ID yet");
      return;
    }

    _isLoading = true;
    DebugLogger().log("ADMOB: Loading interstitial...");

    InterstitialAd.load(
      adUnitId: id,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _isLoading = false;
          DebugLogger().log("ADMOB: Interstitial loaded");
        },
        onAdFailedToLoad: (error) {
          _interstitialAd = null;
          _isLoading = false;
          DebugLogger().log("ADMOB: Failed to load interstitial: ${error.message}");
        },
      ),
    );
  }

  bool _canShowAd() {
    if (_interstitialAd == null) return false;
    if (_lastShownAt == null) return true;
    return DateTime.now().difference(_lastShownAt!) > _cooldown;
  }

  /// Static method for easy access - shows interstitial ad
  static void showInterstitialAd() {
    _instance._showAd();
  }

  void _showAd() {
    final id = _adUnitId;
    if (id.isEmpty) {
      if (kDebugMode) {
        DebugLogger().log("ADMOB WARNING: No ID found, using test ID for debug");
        // Fallback ONLY in debug mode for development
      } else {
        throw Exception("STOP: AdMob ID missing in production!");
      }
    }

    if (!_canShowAd()) {
      DebugLogger().log("ADMOB: Cannot show ad (cooldown or not loaded)");
      if (_interstitialAd == null && !_isLoading) _loadInterstitial();
      return;
    }

    final ad = _interstitialAd;
    if (ad == null) {
      DebugLogger().log("ADMOB: No ad available");
      _loadInterstitial();
      return;
    }

    _interstitialAd = null;
    _lastShownAt = DateTime.now();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
        DebugLogger().log("ADMOB: Ad dismissed");
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        DebugLogger().log("ADMOB: Failed to show interstitial: ${error.message}");
        ad.dispose();
        _loadInterstitial();
      },
    );

    DebugLogger().log("ADMOB: Showing database entry interstitial");
    ad.show();
  }
}
