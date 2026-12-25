import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:free_inventory_management_system/services/ad_service_io.dart';

void main() {
  test('Test AdMob IDs and empty IDs are disabled in production builds', () async {
    dotenv.testLoad(fileInput: '');
    expect(AdService.resolveProductionAdUnitId(null), isEmpty);
    expect(AdService.resolveProductionAdUnitId(''), isEmpty);
    expect(
      AdService.resolveProductionAdUnitId('ca-app-pub-3940256099942544/1033173712'),
      isEmpty,
      reason: 'Google sample interstitial ID must never show in production',
    );
    expect(
      AdService.resolveProductionAdUnitId('ca-app-pub-3940256099942544/5224354917'),
      isEmpty,
      reason: 'Google sample rewarded ID must never show in production',
    );
    expect(
      AdService.resolveProductionAdUnitId('ca-app-pub-1234567890123456/9876543210'),
      'ca-app-pub-1234567890123456/9876543210',
    );

    // Should no-op cleanly without initializing MobileAds platform channels
    await AdService.instance.initialize();
    AdService.showInterstitialAd();
  });
}
