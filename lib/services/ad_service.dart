import 'package:flutter/material.dart';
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
    // PRODUCTION: Force real ads from .env - NO TEST ID FALLBACK
    final envId = dotenv.env['ADMOB_INTERSTITIAL_ID'];
    if (envId == null || envId.trim().isEmpty) {
      DebugLogger().log("ADMOB ERROR: ADMOB_INTERSTITIAL_ID not found in .env!");
      throw Exception("AdMob ID not configured in .env");
    }
    return envId.trim();
  }

  Future<void> initialize() async {
    await MobileAds.instance.initialize();
    _loadInterstitial();
  }

  void _loadInterstitial() {
    if (_isLoading) return;
    _isLoading = true;

    InterstitialAd.load(
      adUnitId: _adUnitId,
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
    if (!_canShowAd()) {
      DebugLogger().log("ADMOB: Cannot show ad (cooldown or not loaded)");
      _loadInterstitial();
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
