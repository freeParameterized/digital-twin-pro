import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Client Firebase config. Restrict this key by HTTP referrer in Google Cloud.
/// Do not put Gemini keys here.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.windows:
        return windows;
      default:
        return android;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyB88nZ6DCo4_sE-OPNkPPc4YiuqyGEt9jc',
    appId: '1:286541417376:web:f0ac8fa77cd500d71af2c5',
    messagingSenderId: '286541417376',
    projectId: 'gen-lang-client-0078430285',
    authDomain: 'gen-lang-client-0078430285.firebaseapp.com',
    storageBucket: 'gen-lang-client-0078430285.firebasestorage.app',
    measurementId: 'G-XXVXSGSJV9',
  );
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAwDnIM_aU4boFEpJjHos6MGVMRsv3BpvA',
    appId: '1:286541417376:android:04f71333e0900fda1af2c5',
    messagingSenderId: '286541417376',
    projectId: 'gen-lang-client-0078430285',
    storageBucket: 'gen-lang-client-0078430285.firebasestorage.app',
  );

  static const FirebaseOptions windows = android;
}
