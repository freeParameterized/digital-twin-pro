class AdService {
  AdService._internal();
  static final AdService _instance = AdService._internal();
  static AdService get instance => _instance;
  Future<void> initialize() async {}
  static void showInterstitialAd() {}
}
