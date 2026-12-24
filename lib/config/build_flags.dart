/// Build-time switch between the two editions of the app.
///
/// Store edition (the default): sign-in screen with a guest option, ads, and
/// three photos per bin.
///
/// Personal edition (`--dart-define=DTP_HOME=true`, with `-PdtpHome=true` for
/// its own Android app id): starts as a guest, never shows ads, keeps twelve
/// photos per bin and reopens the last session.
///
/// Both editions read bin photos with the person's own AI key (Claude, Gemini
/// or Grok), added in Settings > AI and kept in the device's secure storage.
const bool kHomeBuild = bool.fromEnvironment('DTP_HOME', defaultValue: false);

/// Name shown in the app bar and launcher for this edition.
const String kEditionName = kHomeBuild ? 'Digital Twin Home' : 'Digital Twin Pro';

/// Photos kept per bin in the photo ring. Every photo is a file in the
/// project's photos/ folder, so this is a UI limit, not a storage one.
const int kMaxPhotosPerTote = kHomeBuild ? 12 : 3;
