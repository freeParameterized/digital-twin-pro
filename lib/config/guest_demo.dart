import '../services/auth_service.dart';
import '../services/ai/ai_settings.dart';
import 'build_flags.dart';
import '../l10n/l10n.dart';

/// Copy and rules for guests and for the public web demo.
class GuestDemo {
  static const supportEmail = 'pal@cadpal.net';

  /// A person's own key (Settings > AI) always unlocks AI. Without one, the
  /// store edition keeps its original rule: a signed-in account plus a key
  /// that was compiled into the build.
  static bool aiBlockedFor(AuthService auth) {
    final ai = AiSettings.instance;
    if (kHomeBuild) return !ai.isReady;
    if (ai.usesOwnKey) return false;
    return auth.isGuestSession || !ai.isReady;
  }

  // Getters (not const): the text follows the app language.
  static String get aiBlocked => kHomeBuild ? l10nNow.guestAiBlockedHome : l10nNow.guestAiBlockedPublic;

  static String get tipTitle => l10nNow.guestTipTitle;

  static String get tipBody => l10nNow.guestTipBody;

  static String get moreBody => l10nNow.guestTipMoreBody;
}
