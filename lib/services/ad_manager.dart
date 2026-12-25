import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config/env_loader.dart';
import 'ad_service_io.dart';

class AdManager {
  RewardedAd? _rewardedAd;

  String get _adUnitId =>
      AdService.resolveProductionAdUnitId(readSecret('ADMOB_REWARDED_ID'));

  void loadAd() {
    final id = _adUnitId;
    if (id.isEmpty) return;
    RewardedAd.load(
      adUnitId: id,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewardedAd = ad,
        onAdFailedToLoad: (error) => debugPrint('Ad failed: $error'),
      ),
    );
  }

  void showAd(Function onReward) {
    if (_rewardedAd != null) {
      _rewardedAd!.show(onUserEarnedReward: (ad, reward) {
        onReward();
        loadAd();
      });
      _rewardedAd = null;
    }
  }
}
