import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'debug_logger.dart';

class AdService {
  AdService._internal();

  static final AdService instance = AdService._internal();

  InterstitialAd? _interstitialAd;
  bool _isLoading = false;
  DateTime? _lastShownAt;

  static const Duration _cooldown = Duration(minutes: 3);

  String get _adUnitId {
    final envId = dotenv.env['ADMOB_INTERSTITIAL_ID'];
    if (envId != null && envId.trim().isNotEmpty) {
      return envId.trim();
    }
    return 'ca-app-pub-3940256099942544/1033173712'; // Android test ID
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

  void showDatabaseEntryAd(VoidCallback onAdDismissed) {
    if (!_canShowAd()) {
      onAdDismissed();
      _loadInterstitial();
      return;
    }

    final ad = _interstitialAd;
    if (ad == null) {
      onAdDismissed();
      _loadInterstitial();
      return;
    }

    _interstitialAd = null;
    _lastShownAt = DateTime.now();

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _loadInterstitial();
        onAdDismissed();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        DebugLogger().log("ADMOB: Failed to show interstitial: ${error.message}");
        ad.dispose();
        _loadInterstitial();
        onAdDismissed();
      },
    );

    DebugLogger().log("ADMOB: Showing database entry interstitial");
    ad.show();
  }
}
