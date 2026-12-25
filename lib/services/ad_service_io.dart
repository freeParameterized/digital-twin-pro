import 'package:free_inventory_management_system/compat/io.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config/env_loader.dart';
import 'debug_logger.dart';

class AdService {
  AdService._internal();

  static final AdService _instance = AdService._internal();
  static AdService get instance => _instance;

  /// Google's public sample/test AdMob publisher prefix — never serve in production.
  static const String _googleSamplePublisherPrefix = 'ca-app-pub-3940256099942544';

  InterstitialAd? _interstitialAd;
  bool _isLoading = false;
  DateTime? _lastShownAt;

  static const Duration _cooldown = Duration(minutes: 5);

  /// Resolves a configured production AdMob interstitial unit ID, or empty if disabled/test.
  static String resolveProductionAdUnitId(String? rawId) {
    final trimmed = (rawId ?? '').trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith(_googleSamplePublisherPrefix)) return '';
    return trimmed;
  }

  String get _adUnitId => resolveProductionAdUnitId(readSecret('ADMOB_INTERSTITIAL_ID'));

  Future<void> initialize() async {
    if (Platform.isWindows) {
      DebugLogger().log("ADMOB: Skipping init on Windows");
      return;
    }
    if (_adUnitId.isEmpty) {
      DebugLogger().log("ADMOB: Disabled (no production ADMOB_INTERSTITIAL_ID configured)");
      return;
    }
    DebugLogger().log("ADMOB: Initializing AdService...");
    await MobileAds.instance.initialize();
    _loadInterstitial();
  }

  void _loadInterstitial() {
    if (Platform.isWindows) return;
    if (_isLoading) return;

    final id = _adUnitId;
    if (id.isEmpty) return;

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

  /// Static method for easy access - shows interstitial ad when configured
  static void showInterstitialAd() {
    _instance._showAd();
  }

  void _showAd() {
    if (Platform.isWindows) return;
    if (_adUnitId.isEmpty) return;

    if (!_canShowAd()) {
      if (_interstitialAd == null && !_isLoading) _loadInterstitial();
      return;
    }

    final ad = _interstitialAd;
    if (ad == null) {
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
