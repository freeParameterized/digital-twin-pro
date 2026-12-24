import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es')
  ];

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// No description provided for @commonUndoCaps.
  ///
  /// In en, this message translates to:
  /// **'UNDO'**
  String get commonUndoCaps;

  /// No description provided for @commonApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get commonApply;

  /// No description provided for @commonSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get commonSkip;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// No description provided for @commonYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get commonYes;

  /// No description provided for @commonNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get commonNo;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// No description provided for @commonRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get commonRemove;

  /// No description provided for @commonClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get commonPrevious;

  /// No description provided for @commonSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get commonSearch;

  /// No description provided for @commonSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get commonSettings;

  /// No description provided for @commonOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get commonOn;

  /// No description provided for @commonOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get commonOff;

  /// No description provided for @commonError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get commonError;

  /// No description provided for @commonErrorDetail.
  ///
  /// In en, this message translates to:
  /// **'Error: {detail}'**
  String commonErrorDetail(String detail);

  /// No description provided for @languageSection.
  ///
  /// In en, this message translates to:
  /// **'LANGUAGE'**
  String get languageSection;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @languageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'App text, and the names AI gives new items'**
  String get languageSubtitle;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Phone default'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageSpanish.
  ///
  /// In en, this message translates to:
  /// **'Español'**
  String get languageSpanish;

  /// No description provided for @categoryTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get categoryTools;

  /// No description provided for @categoryHardware.
  ///
  /// In en, this message translates to:
  /// **'Hardware'**
  String get categoryHardware;

  /// No description provided for @categoryElectrical.
  ///
  /// In en, this message translates to:
  /// **'Electrical'**
  String get categoryElectrical;

  /// No description provided for @categoryCraft.
  ///
  /// In en, this message translates to:
  /// **'Craft'**
  String get categoryCraft;

  /// No description provided for @categoryOfficePaper.
  ///
  /// In en, this message translates to:
  /// **'Office & Paper'**
  String get categoryOfficePaper;

  /// No description provided for @categoryKitchen.
  ///
  /// In en, this message translates to:
  /// **'Kitchen'**
  String get categoryKitchen;

  /// No description provided for @categoryFoodPantry.
  ///
  /// In en, this message translates to:
  /// **'Food & Pantry'**
  String get categoryFoodPantry;

  /// No description provided for @categoryClothing.
  ///
  /// In en, this message translates to:
  /// **'Clothing'**
  String get categoryClothing;

  /// No description provided for @categoryLinens.
  ///
  /// In en, this message translates to:
  /// **'Linens'**
  String get categoryLinens;

  /// No description provided for @categoryHolidayDecor.
  ///
  /// In en, this message translates to:
  /// **'Holiday & Decor'**
  String get categoryHolidayDecor;

  /// No description provided for @categoryToysGames.
  ///
  /// In en, this message translates to:
  /// **'Toys & Games'**
  String get categoryToysGames;

  /// No description provided for @categorySportsOutdoor.
  ///
  /// In en, this message translates to:
  /// **'Sports & Outdoor'**
  String get categorySportsOutdoor;

  /// No description provided for @categoryGarden.
  ///
  /// In en, this message translates to:
  /// **'Garden'**
  String get categoryGarden;

  /// No description provided for @categoryCleaning.
  ///
  /// In en, this message translates to:
  /// **'Cleaning'**
  String get categoryCleaning;

  /// No description provided for @categoryAutomotive.
  ///
  /// In en, this message translates to:
  /// **'Automotive'**
  String get categoryAutomotive;

  /// No description provided for @categoryHealthPersonal.
  ///
  /// In en, this message translates to:
  /// **'Health & Personal'**
  String get categoryHealthPersonal;

  /// No description provided for @categoryPaintFinishing.
  ///
  /// In en, this message translates to:
  /// **'Paint & Finishing'**
  String get categoryPaintFinishing;

  /// No description provided for @categoryGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get categoryGeneral;

  /// No description provided for @aiUnavailable.
  ///
  /// In en, this message translates to:
  /// **'AI is off or has no key. Open Settings > AI to add your Claude, Gemini or Grok key.'**
  String get aiUnavailable;

  /// No description provided for @loginGoogleBlocked.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in cannot run inside this phone frame. Open the demo in a new tab to use a real account, or skip below.'**
  String get loginGoogleBlocked;

  /// No description provided for @loginOpenDemo.
  ///
  /// In en, this message translates to:
  /// **'Open demo to sign in'**
  String get loginOpenDemo;

  /// No description provided for @loginWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get loginWithGoogle;

  /// No description provided for @loginSkip.
  ///
  /// In en, this message translates to:
  /// **'Resume Demo / Skip Sign-In'**
  String get loginSkip;

  /// No description provided for @loginConfirmAge.
  ///
  /// In en, this message translates to:
  /// **'By clicking, you confirm you are 18+ and agree to the terms.'**
  String get loginConfirmAge;

  /// No description provided for @loginDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'DISCLAIMER'**
  String get loginDisclaimer;

  /// No description provided for @loginTerms.
  ///
  /// In en, this message translates to:
  /// **'TERMS & CONDITIONS'**
  String get loginTerms;

  /// No description provided for @aiProviderOff.
  ///
  /// In en, this message translates to:
  /// **'AI off'**
  String get aiProviderOff;

  /// No description provided for @aiPhotoUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Could not read this photo. Retake it and try again.'**
  String get aiPhotoUnreadable;

  /// No description provided for @aiStatusOff.
  ///
  /// In en, this message translates to:
  /// **'AI is off. Photos are saved without recognition.'**
  String get aiStatusOff;

  /// No description provided for @aiStatusClaudeReady.
  ///
  /// In en, this message translates to:
  /// **'Claude {model} ready (key {key})'**
  String aiStatusClaudeReady(String model, String key);

  /// No description provided for @aiStatusClaudeNoKey.
  ///
  /// In en, this message translates to:
  /// **'Claude selected, no key yet. Scan or paste one.'**
  String get aiStatusClaudeNoKey;

  /// No description provided for @aiStatusGeminiReady.
  ///
  /// In en, this message translates to:
  /// **'Gemini ready (key {key})'**
  String aiStatusGeminiReady(String key);

  /// No description provided for @aiStatusGeminiNoKey.
  ///
  /// In en, this message translates to:
  /// **'Gemini selected, no key yet.'**
  String get aiStatusGeminiNoKey;

  /// No description provided for @aiModelNoteSonnet.
  ///
  /// In en, this message translates to:
  /// **'Default. Strong vision, about half the cost of Opus.'**
  String get aiModelNoteSonnet;

  /// No description provided for @aiModelNoteOpus.
  ///
  /// In en, this message translates to:
  /// **'Best recognition on cluttered bins. Slower, costs more.'**
  String get aiModelNoteOpus;

  /// No description provided for @aiModelNoteHaiku.
  ///
  /// In en, this message translates to:
  /// **'Cheapest and fastest. Weaker on cluttered bins.'**
  String get aiModelNoteHaiku;

  /// No description provided for @claudeNoKey.
  ///
  /// In en, this message translates to:
  /// **'No Claude key on this phone. Open Settings > AI and scan your key.'**
  String get claudeNoKey;

  /// No description provided for @claudeTimeout.
  ///
  /// In en, this message translates to:
  /// **'Claude took too long to answer. The photo is saved; try again.'**
  String get claudeTimeout;

  /// No description provided for @claudeOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection to Claude. The photo is saved; scan again when online.'**
  String get claudeOffline;

  /// No description provided for @claudeFailed.
  ///
  /// In en, this message translates to:
  /// **'Claude request failed.'**
  String get claudeFailed;

  /// No description provided for @claudeNoKeyToTest.
  ///
  /// In en, this message translates to:
  /// **'No key to test.'**
  String get claudeNoKeyToTest;

  /// No description provided for @claudeNoConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection to Claude.'**
  String get claudeNoConnection;

  /// No description provided for @claudeUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Claude sent an unreadable reply.'**
  String get claudeUnreadable;

  /// No description provided for @claudeDeclined.
  ///
  /// In en, this message translates to:
  /// **'Claude declined to describe this photo. Add the items by hand or retake the photo.'**
  String get claudeDeclined;

  /// No description provided for @claudeOutOfRoom.
  ///
  /// In en, this message translates to:
  /// **'Claude ran out of room before answering. Try fewer photos at once.'**
  String get claudeOutOfRoom;

  /// No description provided for @claudeRejected.
  ///
  /// In en, this message translates to:
  /// **'Claude rejected the request'**
  String get claudeRejected;

  /// No description provided for @claudeRejectedDetail.
  ///
  /// In en, this message translates to:
  /// **'Claude rejected the request: {detail}'**
  String claudeRejectedDetail(String detail);

  /// No description provided for @claudeKeyRejected.
  ///
  /// In en, this message translates to:
  /// **'Claude key was rejected. Scan a fresh key in Settings > AI.'**
  String get claudeKeyRejected;

  /// No description provided for @claudeModelForbidden.
  ///
  /// In en, this message translates to:
  /// **'This key cannot use that model. Pick another model in Settings > AI.'**
  String get claudeModelForbidden;

  /// No description provided for @claudeModelMissing.
  ///
  /// In en, this message translates to:
  /// **'Model not available to this key. Pick another model in Settings > AI.'**
  String get claudeModelMissing;

  /// No description provided for @claudeTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Photos too large to send. Try fewer photos at once.'**
  String get claudeTooLarge;

  /// No description provided for @claudeRateLimit.
  ///
  /// In en, this message translates to:
  /// **'Claude rate limit reached. Waiting and retrying...'**
  String get claudeRateLimit;

  /// No description provided for @claudeBusy.
  ///
  /// In en, this message translates to:
  /// **'Claude is busy right now. Try again in a minute.'**
  String get claudeBusy;

  /// No description provided for @claudeErrorStatus.
  ///
  /// In en, this message translates to:
  /// **'Claude error {status}'**
  String claudeErrorStatus(int status);

  /// No description provided for @claudeErrorStatusDetail.
  ///
  /// In en, this message translates to:
  /// **'Claude error {status}: {detail}'**
  String claudeErrorStatusDetail(int status, String detail);

  /// No description provided for @pairInvalid.
  ///
  /// In en, this message translates to:
  /// **'Pairing file was not a valid key.'**
  String get pairInvalid;

  /// No description provided for @pairClaude.
  ///
  /// In en, this message translates to:
  /// **'Claude connected from your PC'**
  String get pairClaude;

  /// No description provided for @pairGemini.
  ///
  /// In en, this message translates to:
  /// **'Gemini connected from your PC'**
  String get pairGemini;

  /// No description provided for @sortAlreadyGrouped.
  ///
  /// In en, this message translates to:
  /// **'Rack is already grouped by category ({zones}).'**
  String sortAlreadyGrouped(String zones);

  /// No description provided for @sortMergeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 merge} other{{count} merges}} + '**
  String sortMergeCount(int count);

  /// No description provided for @sortSummary.
  ///
  /// In en, this message translates to:
  /// **'{merges}{moves, plural, =1{1 move} other{{moves} moves}} to group the rack. Neighbours matching: {before}% → {after}%. Zones: {zones}'**
  String sortSummary(
      String merges, int moves, int before, int after, String zones);

  /// No description provided for @sortEmptyZone.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get sortEmptyZone;

  /// No description provided for @sortMergeStep.
  ///
  /// In en, this message translates to:
  /// **'Pour {from} into {into} ({category}), then remove the empty bin'**
  String sortMergeStep(String from, String into, String category);

  /// No description provided for @sortGatherEmpty.
  ///
  /// In en, this message translates to:
  /// **'Gather empty bins together to keep free space in one place'**
  String get sortGatherEmpty;

  /// No description provided for @sortGroup.
  ///
  /// In en, this message translates to:
  /// **'Group {category} bins together'**
  String sortGroup(String category);

  /// No description provided for @sortBothInPlace.
  ///
  /// In en, this message translates to:
  /// **'both land in place'**
  String get sortBothInPlace;

  /// No description provided for @sortAlreadyOptimized.
  ///
  /// In en, this message translates to:
  /// **'Inventory is already optimized or no clear moves identified.'**
  String get sortAlreadyOptimized;

  /// No description provided for @sortSmarterLayout.
  ///
  /// In en, this message translates to:
  /// **'Smarter layout'**
  String get sortSmarterLayout;

  /// No description provided for @guestAiBlockedHome.
  ///
  /// In en, this message translates to:
  /// **'AI needs a key. Open Settings > AI and add your Claude, Gemini or Grok key.'**
  String get guestAiBlockedHome;

  /// No description provided for @guestAiBlockedPublic.
  ///
  /// In en, this message translates to:
  /// **'AI needs your own key. Open Settings > AI and add a Claude, Gemini or Grok key.'**
  String get guestAiBlockedPublic;

  /// No description provided for @guestTipTitle.
  ///
  /// In en, this message translates to:
  /// **'Guest demo'**
  String get guestTipTitle;

  /// No description provided for @guestTipBody.
  ///
  /// In en, this message translates to:
  /// **'You can still explore without signing in. Fill the rack with test totes, then drag them between slots to try moving inventory.'**
  String get guestTipBody;

  /// No description provided for @authIframeBlocked.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in cannot run inside the resume frame. Open the demo in a new tab.'**
  String get authIframeBlocked;

  /// No description provided for @authNoIdToken.
  ///
  /// In en, this message translates to:
  /// **'Google did not return an ID token. Check the Android SHA fingerprints and Web client ID.'**
  String get authNoIdToken;

  /// No description provided for @authNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in is not configured for this host. Use Resume Demo, or open the site in its own tab.'**
  String get authNotConfigured;

  /// No description provided for @authConfigError.
  ///
  /// In en, this message translates to:
  /// **'Configuration Error: Verify SHA-1 in Firebase and GOOGLE_WEB_CLIENT_ID in .env.'**
  String get authConfigError;

  /// No description provided for @authGoogleError.
  ///
  /// In en, this message translates to:
  /// **'Google Sign-In Error: {detail}'**
  String authGoogleError(String detail);

  /// No description provided for @projectPickLocation.
  ///
  /// In en, this message translates to:
  /// **'Choose location for project'**
  String get projectPickLocation;

  /// No description provided for @projectPickFolder.
  ///
  /// In en, this message translates to:
  /// **'Select project folder'**
  String get projectPickFolder;

  /// No description provided for @projectPickCsv.
  ///
  /// In en, this message translates to:
  /// **'Select CSV file to import'**
  String get projectPickCsv;

  /// No description provided for @exportShareText.
  ///
  /// In en, this message translates to:
  /// **'Inventory Export'**
  String get exportShareText;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Move History'**
  String get historyTitle;

  /// No description provided for @historySubtitle.
  ///
  /// In en, this message translates to:
  /// **'What happened before this moment?'**
  String get historySubtitle;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No moves yet.\nDrag totes to see history here.'**
  String get historyEmpty;

  /// No description provided for @historyBack.
  ///
  /// In en, this message translates to:
  /// **'Back to Inventory'**
  String get historyBack;

  /// No description provided for @historyJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get historyJustNow;

  /// No description provided for @historyMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{n}m ago'**
  String historyMinutesAgo(int n);

  /// No description provided for @historyHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{n}h ago'**
  String historyHoursAgo(int n);

  /// No description provided for @toteColorCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get toteColorCollapse;

  /// No description provided for @toteColorBatchCount.
  ///
  /// In en, this message translates to:
  /// **'{count} totes'**
  String toteColorBatchCount(int count);

  /// No description provided for @toteColorBody.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get toteColorBody;

  /// No description provided for @toteColorAppliesAll.
  ///
  /// In en, this message translates to:
  /// **'(applies to all)'**
  String get toteColorAppliesAll;

  /// No description provided for @toteColorLid.
  ///
  /// In en, this message translates to:
  /// **'Lid'**
  String get toteColorLid;

  /// No description provided for @photoErrorCapturing.
  ///
  /// In en, this message translates to:
  /// **'Error capturing photo: {error}'**
  String photoErrorCapturing(String error);

  /// No description provided for @photoErrorPicking.
  ///
  /// In en, this message translates to:
  /// **'Error picking photo: {error}'**
  String photoErrorPicking(String error);

  /// No description provided for @photoCaptureTitle.
  ///
  /// In en, this message translates to:
  /// **'Capture Tote Photo'**
  String get photoCaptureTitle;

  /// No description provided for @photoCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get photoCamera;

  /// No description provided for @photoGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get photoGallery;

  /// No description provided for @qrScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan QR Code'**
  String get qrScanTitle;

  /// No description provided for @qrScannerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Camera scanner is only available on mobile devices.\nFor Windows, please use the manual entry or QR image upload.'**
  String get qrScannerUnavailable;

  /// No description provided for @qrCameraPreview.
  ///
  /// In en, this message translates to:
  /// **'Camera preview'**
  String get qrCameraPreview;

  /// No description provided for @qrHowScanned.
  ///
  /// In en, this message translates to:
  /// **'How it looks when scanned:'**
  String get qrHowScanned;

  /// No description provided for @qrContains.
  ///
  /// In en, this message translates to:
  /// **'QR contains:'**
  String get qrContains;

  /// No description provided for @qrCopyJson.
  ///
  /// In en, this message translates to:
  /// **'Copy JSON'**
  String get qrCopyJson;

  /// No description provided for @qrCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get qrCopied;

  /// No description provided for @qrToteTitle.
  ///
  /// In en, this message translates to:
  /// **'Tote QR Code'**
  String get qrToteTitle;

  /// No description provided for @qrFloor.
  ///
  /// In en, this message translates to:
  /// **'Floor'**
  String get qrFloor;

  /// No description provided for @qrRowCol.
  ///
  /// In en, this message translates to:
  /// **'Row {row}, Col {col}'**
  String qrRowCol(int row, int col);

  /// No description provided for @qrPreviewTooltip.
  ///
  /// In en, this message translates to:
  /// **'Camera preview — how QR looks when scanned'**
  String get qrPreviewTooltip;

  /// No description provided for @qrExportPng.
  ///
  /// In en, this message translates to:
  /// **'Export PNG'**
  String get qrExportPng;

  /// No description provided for @qrShareText.
  ///
  /// In en, this message translates to:
  /// **'Tote {label} QR Code'**
  String qrShareText(String label);

  /// No description provided for @qrExportError.
  ///
  /// In en, this message translates to:
  /// **'Export error: {error}'**
  String qrExportError(String error);

  /// No description provided for @inputEnterValue.
  ///
  /// In en, this message translates to:
  /// **'Enter value...'**
  String get inputEnterValue;

  /// No description provided for @inputQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get inputQuantity;

  /// No description provided for @inputTapDismiss.
  ///
  /// In en, this message translates to:
  /// **'Tap to dismiss'**
  String get inputTapDismiss;

  /// No description provided for @inputCancelCaps.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get inputCancelCaps;

  /// No description provided for @inputConfirmCaps.
  ///
  /// In en, this message translates to:
  /// **'CONFIRM'**
  String get inputConfirmCaps;

  /// No description provided for @wheelAddPhotoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add photo (camera)'**
  String get wheelAddPhotoTooltip;

  /// No description provided for @wheelTitle.
  ///
  /// In en, this message translates to:
  /// **'Tote Film Canister'**
  String get wheelTitle;

  /// No description provided for @wheelReels.
  ///
  /// In en, this message translates to:
  /// **'{count} reels'**
  String wheelReels(int count);

  /// No description provided for @wheelAddReel.
  ///
  /// In en, this message translates to:
  /// **'Add Reel'**
  String get wheelAddReel;

  /// No description provided for @invFloor.
  ///
  /// In en, this message translates to:
  /// **'Floor'**
  String get invFloor;

  /// No description provided for @invRowCol.
  ///
  /// In en, this message translates to:
  /// **'Row {row}, Col {col}'**
  String invRowCol(String row, String col);

  /// No description provided for @invFloorCol.
  ///
  /// In en, this message translates to:
  /// **'Floor Col {alias}'**
  String invFloorCol(String alias);

  /// No description provided for @canvasMergePrompt.
  ///
  /// In en, this message translates to:
  /// **'Choose box to merge with and drag into merge...'**
  String get canvasMergePrompt;

  /// No description provided for @canvasMerged.
  ///
  /// In en, this message translates to:
  /// **'Merged {from} into {to}'**
  String canvasMerged(String from, String to);

  /// No description provided for @canvasMsgFloorCol.
  ///
  /// In en, this message translates to:
  /// **'📦 FLOOR: Col {slot}'**
  String canvasMsgFloorCol(String slot);

  /// No description provided for @canvasMsgSwap.
  ///
  /// In en, this message translates to:
  /// **'⇄ SWAP: {a} ↔ {b}'**
  String canvasMsgSwap(String a, String b);

  /// No description provided for @canvasMsgFloorParkedAt.
  ///
  /// In en, this message translates to:
  /// **'📦 FLOOR: {name} parked at Col {slot}'**
  String canvasMsgFloorParkedAt(String name, String slot);

  /// No description provided for @canvasMsgDocked.
  ///
  /// In en, this message translates to:
  /// **'DOCKED: {name}'**
  String canvasMsgDocked(String name);

  /// No description provided for @canvasMsgFloorParked.
  ///
  /// In en, this message translates to:
  /// **'📦 FLOOR: {name} parked'**
  String canvasMsgFloorParked(String name);

  /// No description provided for @canvasSwapBadge.
  ///
  /// In en, this message translates to:
  /// **'SWAP'**
  String get canvasSwapBadge;

  /// No description provided for @canvasView3dIso.
  ///
  /// In en, this message translates to:
  /// **'3D ISO'**
  String get canvasView3dIso;

  /// No description provided for @canvasViewFront2d.
  ///
  /// In en, this message translates to:
  /// **'FRONT 2D'**
  String get canvasViewFront2d;

  /// No description provided for @canvasFaceQr.
  ///
  /// In en, this message translates to:
  /// **'QR'**
  String get canvasFaceQr;

  /// No description provided for @canvasFacePhoto.
  ///
  /// In en, this message translates to:
  /// **'PHOTO'**
  String get canvasFacePhoto;

  /// No description provided for @canvasFaceHidden.
  ///
  /// In en, this message translates to:
  /// **'HIDDEN'**
  String get canvasFaceHidden;

  /// No description provided for @canvasFaceText.
  ///
  /// In en, this message translates to:
  /// **'TEXT'**
  String get canvasFaceText;

  /// No description provided for @canvasFaceTote.
  ///
  /// In en, this message translates to:
  /// **'TOTE'**
  String get canvasFaceTote;

  /// No description provided for @canvasDatabaseBtn.
  ///
  /// In en, this message translates to:
  /// **'DATABASE'**
  String get canvasDatabaseBtn;

  /// No description provided for @canvasSettingsBtn.
  ///
  /// In en, this message translates to:
  /// **'SETTINGS'**
  String get canvasSettingsBtn;

  /// No description provided for @canvasPrevRow.
  ///
  /// In en, this message translates to:
  /// **'Previous row'**
  String get canvasPrevRow;

  /// No description provided for @canvasPrevCol.
  ///
  /// In en, this message translates to:
  /// **'Previous col'**
  String get canvasPrevCol;

  /// No description provided for @canvasNextCol.
  ///
  /// In en, this message translates to:
  /// **'Next col'**
  String get canvasNextCol;

  /// No description provided for @canvasNextRow.
  ///
  /// In en, this message translates to:
  /// **'Next row'**
  String get canvasNextRow;

  /// No description provided for @canvasSelectedForQr.
  ///
  /// In en, this message translates to:
  /// **'{count} totes selected for QR/color'**
  String canvasSelectedForQr(int count);

  /// No description provided for @canvasSelectionCleared.
  ///
  /// In en, this message translates to:
  /// **'Selection cleared'**
  String get canvasSelectionCleared;

  /// No description provided for @canvasSlotsSelected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 slot selected} other{{count} slots selected}}'**
  String canvasSlotsSelected(int count);

  /// No description provided for @canvasAddAll.
  ///
  /// In en, this message translates to:
  /// **'Add All ({count})'**
  String canvasAddAll(int count);

  /// No description provided for @canvasDeselect.
  ///
  /// In en, this message translates to:
  /// **'Deselect'**
  String get canvasDeselect;

  /// No description provided for @canvasPhotoFabTooltip.
  ///
  /// In en, this message translates to:
  /// **'Photo (hold: pick from gallery)'**
  String get canvasPhotoFabTooltip;

  /// No description provided for @canvasQrBookTooltip.
  ///
  /// In en, this message translates to:
  /// **'Export multi-page QR book'**
  String get canvasQrBookTooltip;

  /// No description provided for @canvasSelectToteCamera.
  ///
  /// In en, this message translates to:
  /// **'Select a tote first to use the camera'**
  String get canvasSelectToteCamera;

  /// No description provided for @canvasGuestWandTitle.
  ///
  /// In en, this message translates to:
  /// **'AI organization wand'**
  String get canvasGuestWandTitle;

  /// No description provided for @canvasTestDataAdded.
  ///
  /// In en, this message translates to:
  /// **'Added {count} test totes. Drag a tote to another slot to move it.'**
  String canvasTestDataAdded(int count);

  /// No description provided for @canvasTestDataNone.
  ///
  /// In en, this message translates to:
  /// **'No empty slots for test data. Drag existing totes between slots.'**
  String get canvasTestDataNone;

  /// No description provided for @canvasOrganizerTitle.
  ///
  /// In en, this message translates to:
  /// **'AI ORGANIZER'**
  String get canvasOrganizerTitle;

  /// No description provided for @canvasOrganizerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Group bins by what they hold: heavy categories low, empties together, fewest moves'**
  String get canvasOrganizerSubtitle;

  /// No description provided for @canvasPreviewSort.
  ///
  /// In en, this message translates to:
  /// **'PREVIEW SORT'**
  String get canvasPreviewSort;

  /// No description provided for @canvasPreviewSortDesc.
  ///
  /// In en, this message translates to:
  /// **'Group bins by category; watch the next moves with Saturn ring trails'**
  String get canvasPreviewSortDesc;

  /// No description provided for @canvasSortAllNow.
  ///
  /// In en, this message translates to:
  /// **'SORT ALL NOW'**
  String get canvasSortAllNow;

  /// No description provided for @canvasSortAllNowDesc.
  ///
  /// In en, this message translates to:
  /// **'Apply every move at once (no bins are ever deleted)'**
  String get canvasSortAllNowDesc;

  /// No description provided for @canvasRereadCategories.
  ///
  /// In en, this message translates to:
  /// **'RE-READ CATEGORIES'**
  String get canvasRereadCategories;

  /// No description provided for @canvasRereadDescAi.
  ///
  /// In en, this message translates to:
  /// **'Ask {provider} to recategorize every bin, then preview'**
  String canvasRereadDescAi(String provider);

  /// No description provided for @canvasRereadDescOffline.
  ///
  /// In en, this message translates to:
  /// **'Recategorize every bin from its item list (offline), then preview'**
  String get canvasRereadDescOffline;

  /// No description provided for @canvasExplainLogic.
  ///
  /// In en, this message translates to:
  /// **'EXPLAIN LOGIC'**
  String get canvasExplainLogic;

  /// No description provided for @canvasExplainLogicDesc.
  ///
  /// In en, this message translates to:
  /// **'Learn how AI decides placement'**
  String get canvasExplainLogicDesc;

  /// No description provided for @canvasRereadingBusy.
  ///
  /// In en, this message translates to:
  /// **'{provider} is re-reading categories...'**
  String canvasRereadingBusy(String provider);

  /// No description provided for @canvasGroupingBusy.
  ///
  /// In en, this message translates to:
  /// **'Grouping bins by category...'**
  String get canvasGroupingBusy;

  /// No description provided for @canvasPreviewBatchNote.
  ///
  /// In en, this message translates to:
  /// **'{summary}\nShowing the first {count}; run Preview again for the next ones.'**
  String canvasPreviewBatchNote(String summary, int count);

  /// No description provided for @canvasSortFailed.
  ///
  /// In en, this message translates to:
  /// **'Sort failed: {error}'**
  String canvasSortFailed(String error);

  /// No description provided for @canvasMsgRemoved.
  ///
  /// In en, this message translates to:
  /// **'🗑️ REMOVED'**
  String get canvasMsgRemoved;

  /// No description provided for @canvasMsgMerged.
  ///
  /// In en, this message translates to:
  /// **'🌀 MERGED'**
  String get canvasMsgMerged;

  /// No description provided for @canvasMsgSwapped.
  ///
  /// In en, this message translates to:
  /// **'🔄 SWAP'**
  String get canvasMsgSwapped;

  /// No description provided for @canvasMsgMoved.
  ///
  /// In en, this message translates to:
  /// **'📦 MOVED'**
  String get canvasMsgMoved;

  /// No description provided for @canvasMsgUndone.
  ///
  /// In en, this message translates to:
  /// **'↩️ UNDONE'**
  String get canvasMsgUndone;

  /// No description provided for @canvasHowAiTitle.
  ///
  /// In en, this message translates to:
  /// **'How AI Organizes'**
  String get canvasHowAiTitle;

  /// No description provided for @canvasHowAi1Title.
  ///
  /// In en, this message translates to:
  /// **'1. Categories'**
  String get canvasHowAi1Title;

  /// No description provided for @canvasHowAi1.
  ///
  /// In en, this message translates to:
  /// **'Each bin gets one category from its photo read (Claude) or its item list (offline). Saved, so re-sorting is stable.'**
  String get canvasHowAi1;

  /// No description provided for @canvasHowAi2Title.
  ///
  /// In en, this message translates to:
  /// **'2. Zones'**
  String get canvasHowAi2Title;

  /// No description provided for @canvasHowAi2.
  ///
  /// In en, this message translates to:
  /// **'Each category gets one unbroken run of slots, snaking shelf by shelf from the bottom.'**
  String get canvasHowAi2;

  /// No description provided for @canvasHowAi3Title.
  ///
  /// In en, this message translates to:
  /// **'3. Heavy low, empties together'**
  String get canvasHowAi3Title;

  /// No description provided for @canvasHowAi3.
  ///
  /// In en, this message translates to:
  /// **'Tools, hardware and garden bins go on lower shelves; empty bins gather at the end as free space.'**
  String get canvasHowAi3;

  /// No description provided for @canvasHowAi4Title.
  ///
  /// In en, this message translates to:
  /// **'4. Fewest moves'**
  String get canvasHowAi4Title;

  /// No description provided for @canvasHowAi4.
  ///
  /// In en, this message translates to:
  /// **'Bins already in their zone stay put. Moves are swaps or moves into empty slots, best ones first. Nothing is ever deleted.'**
  String get canvasHowAi4;

  /// No description provided for @canvasGotItCaps.
  ///
  /// In en, this message translates to:
  /// **'GOT IT'**
  String get canvasGotItCaps;

  /// No description provided for @canvasMsgDeleted.
  ///
  /// In en, this message translates to:
  /// **'🗑️ DELETED'**
  String get canvasMsgDeleted;

  /// No description provided for @canvasMsgUndoShort.
  ///
  /// In en, this message translates to:
  /// **'↩️ UNDO'**
  String get canvasMsgUndoShort;

  /// No description provided for @canvasMsgToteNotFound.
  ///
  /// In en, this message translates to:
  /// **'⚠️ ERROR: Tote not found'**
  String get canvasMsgToteNotFound;

  /// No description provided for @canvasMsgFloorSlot.
  ///
  /// In en, this message translates to:
  /// **'📦 FLOOR: Slot {slot}'**
  String canvasMsgFloorSlot(String slot);

  /// No description provided for @canvasMsgFloorFull.
  ///
  /// In en, this message translates to:
  /// **'⚠️ FLOOR FULL'**
  String get canvasMsgFloorFull;

  /// No description provided for @canvasOffSnapTitle.
  ///
  /// In en, this message translates to:
  /// **'OFF-SNAP DROP'**
  String get canvasOffSnapTitle;

  /// No description provided for @canvasOffSnapBody.
  ///
  /// In en, this message translates to:
  /// **'Tote dropped outside snap zones. Choose action:'**
  String get canvasOffSnapBody;

  /// No description provided for @canvasDeleteCaps.
  ///
  /// In en, this message translates to:
  /// **'DELETE'**
  String get canvasDeleteCaps;

  /// No description provided for @canvasFloorCaps.
  ///
  /// In en, this message translates to:
  /// **'FLOOR'**
  String get canvasFloorCaps;

  /// No description provided for @canvasAddTagTitle.
  ///
  /// In en, this message translates to:
  /// **'ADD TAG'**
  String get canvasAddTagTitle;

  /// No description provided for @canvasAddTagHint.
  ///
  /// In en, this message translates to:
  /// **'Enter item tag...'**
  String get canvasAddTagHint;

  /// No description provided for @canvasCancelCaps.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get canvasCancelCaps;

  /// No description provided for @canvasAddCaps.
  ///
  /// In en, this message translates to:
  /// **'ADD'**
  String get canvasAddCaps;

  /// No description provided for @canvasSelectTotesCaret.
  ///
  /// In en, this message translates to:
  /// **'Select totes first (^ caret)'**
  String get canvasSelectTotesCaret;

  /// No description provided for @canvasGeneratingPdf.
  ///
  /// In en, this message translates to:
  /// **'Generating PDF...'**
  String get canvasGeneratingPdf;

  /// No description provided for @canvasFloorCoords.
  ///
  /// In en, this message translates to:
  /// **'Floor ({x}, {z})'**
  String canvasFloorCoords(String x, String z);

  /// No description provided for @canvasNoValidQrExport.
  ///
  /// In en, this message translates to:
  /// **'No valid QR codes to export'**
  String get canvasNoValidQrExport;

  /// No description provided for @canvasShareQrBook.
  ///
  /// In en, this message translates to:
  /// **'Digital Twin QR Book'**
  String get canvasShareQrBook;

  /// No description provided for @canvasExportedPages.
  ///
  /// In en, this message translates to:
  /// **'Exported {count} pages'**
  String canvasExportedPages(int count);

  /// No description provided for @canvasExportError.
  ///
  /// In en, this message translates to:
  /// **'Export error: {error}'**
  String canvasExportError(String error);

  /// No description provided for @canvasSelectToteFirstBang.
  ///
  /// In en, this message translates to:
  /// **'Select a tote first!'**
  String get canvasSelectToteFirstBang;

  /// No description provided for @canvasCanisterEmpty.
  ///
  /// In en, this message translates to:
  /// **'Canister is empty for {name}. Snap one!'**
  String canvasCanisterEmpty(String name);

  /// No description provided for @canvasCameraCaps.
  ///
  /// In en, this message translates to:
  /// **'CAMERA'**
  String get canvasCameraCaps;

  /// No description provided for @canvasFrontPhotoUpdated.
  ///
  /// In en, this message translates to:
  /// **'Front photo updated for {name}'**
  String canvasFrontPhotoUpdated(String name);

  /// No description provided for @canvasPhotoLimit.
  ///
  /// In en, this message translates to:
  /// **'This bin already has {max} photos. Swipe the photo ring to pick or remove one.'**
  String canvasPhotoLimit(int max);

  /// No description provided for @canvasContentsLabel.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get canvasContentsLabel;

  /// No description provided for @canvasVoiceInput.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get canvasVoiceInput;

  /// No description provided for @canvasNewItem.
  ///
  /// In en, this message translates to:
  /// **'New Item'**
  String get canvasNewItem;

  /// No description provided for @canvasNameHint.
  ///
  /// In en, this message translates to:
  /// **'Name (e.g. ~5 Bolts)'**
  String get canvasNameHint;

  /// No description provided for @canvasEditTote.
  ///
  /// In en, this message translates to:
  /// **'Edit Tote'**
  String get canvasEditTote;

  /// No description provided for @canvasLabelAlias.
  ///
  /// In en, this message translates to:
  /// **'Label/Alias'**
  String get canvasLabelAlias;

  /// No description provided for @canvasEmojisHeader.
  ///
  /// In en, this message translates to:
  /// **'EMOJIS (X-Ray Particles)'**
  String get canvasEmojisHeader;

  /// No description provided for @canvasInventoryQuantities.
  ///
  /// In en, this message translates to:
  /// **'INVENTORY QUANTITIES'**
  String get canvasInventoryQuantities;

  /// No description provided for @canvasAddItemCaps.
  ///
  /// In en, this message translates to:
  /// **'ADD ITEM'**
  String get canvasAddItemCaps;

  /// No description provided for @canvasVoiceAddItem.
  ///
  /// In en, this message translates to:
  /// **'Voice add item'**
  String get canvasVoiceAddItem;

  /// No description provided for @canvasApplyChangesCaps.
  ///
  /// In en, this message translates to:
  /// **'APPLY CHANGES'**
  String get canvasApplyChangesCaps;

  /// No description provided for @canvasToteUpdated.
  ///
  /// In en, this message translates to:
  /// **'Tote updated: {name}'**
  String canvasToteUpdated(String name);

  /// No description provided for @canvasPhotoAddedGallery.
  ///
  /// In en, this message translates to:
  /// **'📦 Photo added to gallery'**
  String get canvasPhotoAddedGallery;

  /// No description provided for @canvasPhotoSavedOffline.
  ///
  /// In en, this message translates to:
  /// **'📦 Photo saved (Offline Mode - AI skipped)'**
  String get canvasPhotoSavedOffline;

  /// No description provided for @canvasSyncError.
  ///
  /// In en, this message translates to:
  /// **'Sync Error: Tote not found in DB. Try refreshing.'**
  String get canvasSyncError;

  /// No description provided for @canvasPhotoSavedTo.
  ///
  /// In en, this message translates to:
  /// **'Photo saved to {bin}. {note}'**
  String canvasPhotoSavedTo(String bin, String note);

  /// No description provided for @canvasReadingBin.
  ///
  /// In en, this message translates to:
  /// **'{provider} is reading {bin} ({count, plural, =1{1 photo} other{{count} photos}})...'**
  String canvasReadingBin(String provider, String bin, int count);

  /// No description provided for @canvasAiReadFailed.
  ///
  /// In en, this message translates to:
  /// **'AI read failed; photo saved.'**
  String get canvasAiReadFailed;

  /// No description provided for @canvasNothingListed.
  ///
  /// In en, this message translates to:
  /// **'Nothing listed: {notes} Photo saved.'**
  String canvasNothingListed(String notes);

  /// No description provided for @canvasNoRecognise.
  ///
  /// In en, this message translates to:
  /// **'Could not recognise items. Photo saved; try an open-lid shot from above.'**
  String get canvasNoRecognise;

  /// No description provided for @canvasCameraError.
  ///
  /// In en, this message translates to:
  /// **'Camera Error: Workspace preserved. ({message})'**
  String canvasCameraError(String message);

  /// No description provided for @canvasRetryCaps.
  ///
  /// In en, this message translates to:
  /// **'RETRY'**
  String get canvasRetryCaps;

  /// No description provided for @canvasSelectToteFirst.
  ///
  /// In en, this message translates to:
  /// **'Select a tote first'**
  String get canvasSelectToteFirst;

  /// No description provided for @canvasPosition.
  ///
  /// In en, this message translates to:
  /// **'Position: {location}'**
  String canvasPosition(String location);

  /// No description provided for @canvasContentsColon.
  ///
  /// In en, this message translates to:
  /// **'Contents:'**
  String get canvasContentsColon;

  /// No description provided for @canvasInventoryCaps.
  ///
  /// In en, this message translates to:
  /// **'INVENTORY'**
  String get canvasInventoryCaps;

  /// No description provided for @canvasGridSize.
  ///
  /// In en, this message translates to:
  /// **'{rows} × {cols} Grid'**
  String canvasGridSize(int rows, int cols);

  /// No description provided for @canvasNoTotesSelected.
  ///
  /// In en, this message translates to:
  /// **'No totes selected'**
  String get canvasNoTotesSelected;

  /// No description provided for @canvasToteLoc.
  ///
  /// In en, this message translates to:
  /// **'{name}: {location}'**
  String canvasToteLoc(String name, String location);

  /// No description provided for @canvasMoreCount.
  ///
  /// In en, this message translates to:
  /// **' (+{count} more)'**
  String canvasMoreCount(int count);

  /// No description provided for @canvasSelectionLocations.
  ///
  /// In en, this message translates to:
  /// **'Selection: {locations}{more}'**
  String canvasSelectionLocations(String locations, String more);

  /// No description provided for @canvasTotesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} Totes'**
  String canvasTotesCount(int count);

  /// No description provided for @canvasShareQrPng.
  ///
  /// In en, this message translates to:
  /// **'Digital Twin QR Codes (PNG)'**
  String get canvasShareQrPng;

  /// No description provided for @canvasShareQrJpeg.
  ///
  /// In en, this message translates to:
  /// **'Digital Twin QR Codes (JPEG)'**
  String get canvasShareQrJpeg;

  /// No description provided for @canvasExportedPng.
  ///
  /// In en, this message translates to:
  /// **'Exported {count} PNG files'**
  String canvasExportedPng(int count);

  /// No description provided for @canvasExportedJpeg.
  ///
  /// In en, this message translates to:
  /// **'Exported {count} JPEG files'**
  String canvasExportedJpeg(int count);

  /// No description provided for @canvasNoValidQr.
  ///
  /// In en, this message translates to:
  /// **'No valid QR codes'**
  String get canvasNoValidQr;

  /// No description provided for @canvasCameraPreviewFor.
  ///
  /// In en, this message translates to:
  /// **'Camera preview — {name}'**
  String canvasCameraPreviewFor(String name);

  /// No description provided for @canvasFlipbookTitle.
  ///
  /// In en, this message translates to:
  /// **'QR Flipbook'**
  String get canvasFlipbookTitle;

  /// No description provided for @canvasPageOf.
  ///
  /// In en, this message translates to:
  /// **'{page} of {total} — Multi-select'**
  String canvasPageOf(int page, int total);

  /// No description provided for @consoleTitle.
  ///
  /// In en, this message translates to:
  /// **'SYSTEM CONSOLE'**
  String get consoleTitle;

  /// No description provided for @consoleDebugOn.
  ///
  /// In en, this message translates to:
  /// **'DEBUG MODE ACTIVATED - Showing system logs'**
  String get consoleDebugOn;

  /// No description provided for @consoleLogsCleared.
  ///
  /// In en, this message translates to:
  /// **'LOGS CLEARED'**
  String get consoleLogsCleared;

  /// No description provided for @consoleHelpText.
  ///
  /// In en, this message translates to:
  /// **'Available commands: debug, clear, help'**
  String get consoleHelpText;

  /// No description provided for @consoleInvalid.
  ///
  /// In en, this message translates to:
  /// **'INVALID COMMAND: Only \'debug\' commands accepted'**
  String get consoleInvalid;

  /// No description provided for @consoleCopyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy logs to clipboard'**
  String get consoleCopyTooltip;

  /// No description provided for @consoleCopied.
  ///
  /// In en, this message translates to:
  /// **'Console logs copied to clipboard'**
  String get consoleCopied;

  /// No description provided for @consoleClearTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get consoleClearTooltip;

  /// No description provided for @consoleHint.
  ///
  /// In en, this message translates to:
  /// **'Enter command (debug, clear, help)...'**
  String get consoleHint;

  /// No description provided for @consoleNoLogs.
  ///
  /// In en, this message translates to:
  /// **'NO SYSTEM LOGS RECORDED'**
  String get consoleNoLogs;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'PROFILE & PLAN'**
  String get profileTitle;

  /// No description provided for @profileUser.
  ///
  /// In en, this message translates to:
  /// **'USER: EXPLORER_01'**
  String get profileUser;

  /// No description provided for @profileFreeBadge.
  ///
  /// In en, this message translates to:
  /// **'FREE TIER - TRIAL BADGE'**
  String get profileFreeBadge;

  /// No description provided for @profileProBadge.
  ///
  /// In en, this message translates to:
  /// **'PRO MODE - UNLIMITED PHOTONS'**
  String get profileProBadge;

  /// No description provided for @profileReturn.
  ///
  /// In en, this message translates to:
  /// **'RETURN TO BASE'**
  String get profileReturn;

  /// No description provided for @exportTitle.
  ///
  /// In en, this message translates to:
  /// **'SMART EXPORT'**
  String get exportTitle;

  /// No description provided for @exportOptions.
  ///
  /// In en, this message translates to:
  /// **'EXPORT OPTIONS'**
  String get exportOptions;

  /// No description provided for @exportProjectFolder.
  ///
  /// In en, this message translates to:
  /// **'Current Project Folder'**
  String get exportProjectFolder;

  /// No description provided for @exportProjectFolderSub.
  ///
  /// In en, this message translates to:
  /// **'Save CSV + JSON to {project}/data'**
  String exportProjectFolderSub(String project);

  /// No description provided for @exportExternal.
  ///
  /// In en, this message translates to:
  /// **'External Storage / Share'**
  String get exportExternal;

  /// No description provided for @exportExternalSub.
  ///
  /// In en, this message translates to:
  /// **'Choose location or share via Email/WhatsApp'**
  String get exportExternalSub;

  /// No description provided for @exportNoProject.
  ///
  /// In en, this message translates to:
  /// **'No active project'**
  String get exportNoProject;

  /// No description provided for @exportDone.
  ///
  /// In en, this message translates to:
  /// **'Exported to project folder!'**
  String get exportDone;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String exportFailed(String error);

  /// No description provided for @guestTipMoreBody.
  ///
  /// In en, this message translates to:
  /// **'Photo search and the AI organization wand run on your own AI key. Add a Claude, Gemini or Grok key in Settings > AI. Please contact support for more feature requests.'**
  String get guestTipMoreBody;

  /// No description provided for @guestTipDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get guestTipDismiss;

  /// No description provided for @guestTipContact.
  ///
  /// In en, this message translates to:
  /// **'Contact support: {email}'**
  String guestTipContact(String email);

  /// No description provided for @guestTipFill.
  ///
  /// In en, this message translates to:
  /// **'Fill test data'**
  String get guestTipFill;

  /// No description provided for @guestTipLess.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get guestTipLess;

  /// No description provided for @guestTipMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get guestTipMore;

  /// No description provided for @guestTipBulb.
  ///
  /// In en, this message translates to:
  /// **'Guest demo tip — tap to activate'**
  String get guestTipBulb;

  /// No description provided for @guestTipTap.
  ///
  /// In en, this message translates to:
  /// **'Tap'**
  String get guestTipTap;

  /// No description provided for @tutorialSubscriptTitle.
  ///
  /// In en, this message translates to:
  /// **'SUBSCRIPT NOTATION'**
  String get tutorialSubscriptTitle;

  /// No description provided for @tutorialProTipsTitle.
  ///
  /// In en, this message translates to:
  /// **'PRO TIPS & TRICKS'**
  String get tutorialProTipsTitle;

  /// No description provided for @tutorialNotationA1.
  ///
  /// In en, this message translates to:
  /// **'Letter = column, number = row (or vice versa per settings)'**
  String get tutorialNotationA1;

  /// No description provided for @tutorialNotationA34.
  ///
  /// In en, this message translates to:
  /// **'Slot A, contains Boxes 3 AND 4 (merged)'**
  String get tutorialNotationA34;

  /// No description provided for @tutorialVisualIndicators.
  ///
  /// In en, this message translates to:
  /// **'VISUAL INDICATORS:'**
  String get tutorialVisualIndicators;

  /// No description provided for @tutorialOrangeDot.
  ///
  /// In en, this message translates to:
  /// **'Orange dot = Contents changed (moved). Glowing subtly in corner.'**
  String get tutorialOrangeDot;

  /// No description provided for @tutorialCyanDot.
  ///
  /// In en, this message translates to:
  /// **'Bluish-cyan dot = Combined/merged totes (multiple boxes in slot).'**
  String get tutorialCyanDot;

  /// No description provided for @tutorialTipApproxTitle.
  ///
  /// In en, this message translates to:
  /// **'APPROXIMATIONS (~)'**
  String get tutorialTipApproxTitle;

  /// No description provided for @tutorialTipApproxBody.
  ///
  /// In en, this message translates to:
  /// **'Use the yellow ~ button to toggle exact vs approximate quantities. Or say \'about 5\' when using voice input.'**
  String get tutorialTipApproxBody;

  /// No description provided for @tutorialTipVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'VOICE INPUT'**
  String get tutorialTipVoiceTitle;

  /// No description provided for @tutorialTipVoiceBody.
  ///
  /// In en, this message translates to:
  /// **'Mic next to description and quantity: speak to fill fields. Pro mode: vocal quantities for multi-item inventory.'**
  String get tutorialTipVoiceBody;

  /// No description provided for @tutorialTipQrTitle.
  ///
  /// In en, this message translates to:
  /// **'QR EXPORT'**
  String get tutorialTipQrTitle;

  /// No description provided for @tutorialTipQrBody.
  ///
  /// In en, this message translates to:
  /// **'Generate QR per tote in Database. Toggle fields in Settings > QR Code Export. Use ^/v carets above eye to select all for QR.'**
  String get tutorialTipQrBody;

  /// No description provided for @tutorialTipPanTitle.
  ///
  /// In en, this message translates to:
  /// **'PAN TO SELECTED'**
  String get tutorialTipPanTitle;

  /// No description provided for @tutorialTipPanBody.
  ///
  /// In en, this message translates to:
  /// **'In Database mode, use the target icon to snap the camera to your last selected box.'**
  String get tutorialTipPanBody;

  /// No description provided for @tutorialTipSelectTitle.
  ///
  /// In en, this message translates to:
  /// **'SELECT TOTE MODE'**
  String get tutorialTipSelectTitle;

  /// No description provided for @tutorialTipSelectBody.
  ///
  /// In en, this message translates to:
  /// **'Use this mode to quickly tap any box from a wide view to jump straight to its database entry.'**
  String get tutorialTipSelectBody;

  /// No description provided for @tutorialTipAiTitle.
  ///
  /// In en, this message translates to:
  /// **'AI ORGANIZER'**
  String get tutorialTipAiTitle;

  /// No description provided for @tutorialTipAiBody.
  ///
  /// In en, this message translates to:
  /// **'The magic wand analyzes your contents and suggests a physical movement plan to group similar items.'**
  String get tutorialTipAiBody;

  /// No description provided for @tutorialNext.
  ///
  /// In en, this message translates to:
  /// **'NEXT'**
  String get tutorialNext;

  /// No description provided for @tutorialBack.
  ///
  /// In en, this message translates to:
  /// **'BACK'**
  String get tutorialBack;

  /// No description provided for @tutorialGotIt.
  ///
  /// In en, this message translates to:
  /// **'GOT IT'**
  String get tutorialGotIt;

  /// No description provided for @tutorialFinish.
  ///
  /// In en, this message translates to:
  /// **'FINISH'**
  String get tutorialFinish;

  /// No description provided for @reviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Enjoying Digital Twin?'**
  String get reviewTitle;

  /// No description provided for @reviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your feedback helps us improve!'**
  String get reviewSubtitle;

  /// No description provided for @reviewHint.
  ///
  /// In en, this message translates to:
  /// **'How can we improve?'**
  String get reviewHint;

  /// No description provided for @reviewLater.
  ///
  /// In en, this message translates to:
  /// **'LATER'**
  String get reviewLater;

  /// No description provided for @reviewSubmit.
  ///
  /// In en, this message translates to:
  /// **'SUBMIT'**
  String get reviewSubmit;

  /// No description provided for @reviewRateNow.
  ///
  /// In en, this message translates to:
  /// **'RATE NOW'**
  String get reviewRateNow;

  /// No description provided for @reviewRating1.
  ///
  /// In en, this message translates to:
  /// **'😔 We can do better'**
  String get reviewRating1;

  /// No description provided for @reviewRating2.
  ///
  /// In en, this message translates to:
  /// **'🤔 Room for improvement'**
  String get reviewRating2;

  /// No description provided for @reviewRating3.
  ///
  /// In en, this message translates to:
  /// **'😊 It\'s okay'**
  String get reviewRating3;

  /// No description provided for @reviewRating4.
  ///
  /// In en, this message translates to:
  /// **'😃 Great app!'**
  String get reviewRating4;

  /// No description provided for @reviewRating5.
  ///
  /// In en, this message translates to:
  /// **'🤩 Absolutely love it!'**
  String get reviewRating5;

  /// No description provided for @reviewThanksHigh.
  ///
  /// In en, this message translates to:
  /// **'Thank you for being part of the future!'**
  String get reviewThanksHigh;

  /// No description provided for @reviewThanksLow.
  ///
  /// In en, this message translates to:
  /// **'We value your input. Let\'s make it better.'**
  String get reviewThanksLow;

  /// No description provided for @voiceTitle.
  ///
  /// In en, this message translates to:
  /// **'VOCAL QUANTITIES'**
  String get voiceTitle;

  /// No description provided for @voiceListening.
  ///
  /// In en, this message translates to:
  /// **'Listening... {seconds} s'**
  String voiceListening(int seconds);

  /// No description provided for @voiceParsing.
  ///
  /// In en, this message translates to:
  /// **'Parsing...'**
  String get voiceParsing;

  /// No description provided for @voiceSpeakPrompt.
  ///
  /// In en, this message translates to:
  /// **'Speak your inventory'**
  String get voiceSpeakPrompt;

  /// No description provided for @voiceLimit.
  ///
  /// In en, this message translates to:
  /// **'Keep it brief; limit reached'**
  String get voiceLimit;

  /// No description provided for @voiceEditHint.
  ///
  /// In en, this message translates to:
  /// **'Edit quantities, then tap Done:'**
  String get voiceEditHint;

  /// No description provided for @voiceCancel.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get voiceCancel;

  /// No description provided for @voiceParse.
  ///
  /// In en, this message translates to:
  /// **'PARSE'**
  String get voiceParse;

  /// No description provided for @voiceBack.
  ///
  /// In en, this message translates to:
  /// **'BACK'**
  String get voiceBack;

  /// No description provided for @voiceDone.
  ///
  /// In en, this message translates to:
  /// **'DONE'**
  String get voiceDone;

  /// No description provided for @aiPanelBadCode.
  ///
  /// In en, this message translates to:
  /// **'That is not a Claude (sk-ant-...), Gemini (AIza...) or Grok (xai-...) key.'**
  String get aiPanelBadCode;

  /// No description provided for @aiPanelClaudeSaved.
  ///
  /// In en, this message translates to:
  /// **'Claude key saved in the phone keystore.'**
  String get aiPanelClaudeSaved;

  /// No description provided for @aiPanelGeminiSaved.
  ///
  /// In en, this message translates to:
  /// **'Gemini key saved.'**
  String get aiPanelGeminiSaved;

  /// No description provided for @aiPanelPasteTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste API key'**
  String get aiPanelPasteTitle;

  /// No description provided for @aiPanelCancel.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get aiPanelCancel;

  /// No description provided for @aiPanelSave.
  ///
  /// In en, this message translates to:
  /// **'SAVE'**
  String get aiPanelSave;

  /// No description provided for @aiPanelNoKey.
  ///
  /// In en, this message translates to:
  /// **'No key yet.'**
  String get aiPanelNoKey;

  /// No description provided for @aiPanelConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected: {name}'**
  String aiPanelConnected(String name);

  /// No description provided for @aiPanelSignedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {who}'**
  String aiPanelSignedInAs(String who);

  /// No description provided for @aiPanelHeader.
  ///
  /// In en, this message translates to:
  /// **'AI CONNECTION'**
  String get aiPanelHeader;

  /// No description provided for @aiPanelOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get aiPanelOff;

  /// No description provided for @aiPanelModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get aiPanelModel;

  /// No description provided for @aiPanelScanKey.
  ///
  /// In en, this message translates to:
  /// **'SCAN KEY QR'**
  String get aiPanelScanKey;

  /// No description provided for @aiPanelPasteKey.
  ///
  /// In en, this message translates to:
  /// **'PASTE KEY'**
  String get aiPanelPasteKey;

  /// No description provided for @aiPanelTest.
  ///
  /// In en, this message translates to:
  /// **'TEST'**
  String get aiPanelTest;

  /// No description provided for @aiPanelForgetKey.
  ///
  /// In en, this message translates to:
  /// **'FORGET KEY'**
  String get aiPanelForgetKey;

  /// No description provided for @aiPanelKeyRemoved.
  ///
  /// In en, this message translates to:
  /// **'Key removed from this phone.'**
  String get aiPanelKeyRemoved;

  /// No description provided for @aiPanelFastest.
  ///
  /// In en, this message translates to:
  /// **'Your key stays in this device\'s secure storage, never in projects or backups. Usage is billed to your own account with that provider.'**
  String get aiPanelFastest;

  /// No description provided for @aiPanelAccount.
  ///
  /// In en, this message translates to:
  /// **'ACCOUNT'**
  String get aiPanelAccount;

  /// No description provided for @aiPanelGuest.
  ///
  /// In en, this message translates to:
  /// **'Using as guest. Everything stays on this phone and works offline.'**
  String get aiPanelGuest;

  /// No description provided for @aiPanelGoogle.
  ///
  /// In en, this message translates to:
  /// **'SIGN IN WITH GOOGLE (OPTIONAL)'**
  String get aiPanelGoogle;

  /// No description provided for @aiPanelSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get aiPanelSignedIn;

  /// No description provided for @aiPanelSignOut.
  ///
  /// In en, this message translates to:
  /// **'SIGN OUT'**
  String get aiPanelSignOut;

  /// No description provided for @aiPanelScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan key QR'**
  String get aiPanelScanTitle;

  /// No description provided for @aiPanelScanHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at a QR code that holds your key.'**
  String get aiPanelScanHint;

  /// No description provided for @aiPanelStatusOff.
  ///
  /// In en, this message translates to:
  /// **'AI is off. Photos are saved without recognition.'**
  String get aiPanelStatusOff;

  /// No description provided for @aiPanelStatusClaudeReady.
  ///
  /// In en, this message translates to:
  /// **'Claude {model} ready (key {key})'**
  String aiPanelStatusClaudeReady(String model, String key);

  /// No description provided for @aiPanelStatusClaudeNoKey.
  ///
  /// In en, this message translates to:
  /// **'Claude selected, no key yet. Scan or paste one.'**
  String get aiPanelStatusClaudeNoKey;

  /// No description provided for @aiPanelStatusGeminiReady.
  ///
  /// In en, this message translates to:
  /// **'Gemini ready (key {key})'**
  String aiPanelStatusGeminiReady(String key);

  /// No description provided for @aiPanelStatusGeminiNoKey.
  ///
  /// In en, this message translates to:
  /// **'Gemini selected, no key yet.'**
  String get aiPanelStatusGeminiNoKey;

  /// No description provided for @aiPanelNoteSonnet.
  ///
  /// In en, this message translates to:
  /// **'Default. Strong vision, about half the cost of Opus.'**
  String get aiPanelNoteSonnet;

  /// No description provided for @aiPanelNoteOpus.
  ///
  /// In en, this message translates to:
  /// **'Best recognition on cluttered bins. Slower, costs more.'**
  String get aiPanelNoteOpus;

  /// No description provided for @aiPanelNoteHaiku.
  ///
  /// In en, this message translates to:
  /// **'Cheapest and fastest. Weaker on cluttered bins.'**
  String get aiPanelNoteHaiku;

  /// No description provided for @firstRunStep0Title.
  ///
  /// In en, this message translates to:
  /// **'Add inventory'**
  String get firstRunStep0Title;

  /// No description provided for @firstRunStep0Desc.
  ///
  /// In en, this message translates to:
  /// **'Tap an empty shelf slot to create a tote. Drag totes to move them.'**
  String get firstRunStep0Desc;

  /// No description provided for @firstRunStep1Title.
  ///
  /// In en, this message translates to:
  /// **'Film canister'**
  String get firstRunStep1Title;

  /// No description provided for @firstRunStep1Desc.
  ///
  /// In en, this message translates to:
  /// **'Select a tote first. The film canister appears when a tote is selected—add multiple photos per tote.'**
  String get firstRunStep1Desc;

  /// No description provided for @firstRunStep2Title.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get firstRunStep2Title;

  /// No description provided for @firstRunStep2Desc.
  ///
  /// In en, this message translates to:
  /// **'Select a tote first, then use the camera button to photograph contents. AI can analyze items.'**
  String get firstRunStep2Desc;

  /// No description provided for @firstRunStep3Title.
  ///
  /// In en, this message translates to:
  /// **'Database'**
  String get firstRunStep3Title;

  /// No description provided for @firstRunStep3Desc.
  ///
  /// In en, this message translates to:
  /// **'Open the database to edit descriptions, quantities, and manage all totes. Swipe down to hide, or drag the top grip to resize. Go ahead and try it out!'**
  String get firstRunStep3Desc;

  /// No description provided for @firstRunStep4Title.
  ///
  /// In en, this message translates to:
  /// **'AI Organizer'**
  String get firstRunStep4Title;

  /// No description provided for @firstRunStep4Desc.
  ///
  /// In en, this message translates to:
  /// **'The magic wand suggests how to reorganize inventory for better grouping.'**
  String get firstRunStep4Desc;

  /// No description provided for @firstRunHeader.
  ///
  /// In en, this message translates to:
  /// **'FEATURE WALKTHROUGH'**
  String get firstRunHeader;

  /// No description provided for @firstRunStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String firstRunStepOf(int step, int total);

  /// No description provided for @firstRunSeeHelp.
  ///
  /// In en, this message translates to:
  /// **'See Help in Settings for more tips.'**
  String get firstRunSeeHelp;

  /// No description provided for @firstRunDontShow.
  ///
  /// In en, this message translates to:
  /// **'Don\'t show this again'**
  String get firstRunDontShow;

  /// No description provided for @firstRunHelp.
  ///
  /// In en, this message translates to:
  /// **'HELP'**
  String get firstRunHelp;

  /// No description provided for @firstRunSkip.
  ///
  /// In en, this message translates to:
  /// **'SKIP'**
  String get firstRunSkip;

  /// No description provided for @firstRunFinish.
  ///
  /// In en, this message translates to:
  /// **'FINISH TUTORIAL'**
  String get firstRunFinish;

  /// No description provided for @firstRunNext.
  ///
  /// In en, this message translates to:
  /// **'NEXT'**
  String get firstRunNext;

  /// No description provided for @firstRunGotIt.
  ///
  /// In en, this message translates to:
  /// **'GOT IT'**
  String get firstRunGotIt;

  /// No description provided for @sheetVoiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice search not available on this device'**
  String get sheetVoiceUnavailable;

  /// No description provided for @sheetWandTitle.
  ///
  /// In en, this message translates to:
  /// **'AI organization wand'**
  String get sheetWandTitle;

  /// No description provided for @sheetNothingToOrganize.
  ///
  /// In en, this message translates to:
  /// **'No items to organize! Add contents to totes first.'**
  String get sheetNothingToOrganize;

  /// No description provided for @sheetAiError.
  ///
  /// In en, this message translates to:
  /// **'AI Error: {error}'**
  String sheetAiError(String error);

  /// No description provided for @sheetPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Organization Plan'**
  String get sheetPlanTitle;

  /// No description provided for @sheetPlanEmpty.
  ///
  /// In en, this message translates to:
  /// **'No organization steps identified.'**
  String get sheetPlanEmpty;

  /// No description provided for @sheetPoweredByGemini.
  ///
  /// In en, this message translates to:
  /// **'Powered by Google Gemini'**
  String get sheetPoweredByGemini;

  /// No description provided for @sheetClose.
  ///
  /// In en, this message translates to:
  /// **'CLOSE'**
  String get sheetClose;

  /// No description provided for @sheetBatchColorTitle.
  ///
  /// In en, this message translates to:
  /// **'Batch Color: Apply to all totes'**
  String get sheetBatchColorTitle;

  /// No description provided for @sheetBody.
  ///
  /// In en, this message translates to:
  /// **'Body'**
  String get sheetBody;

  /// No description provided for @sheetLid.
  ///
  /// In en, this message translates to:
  /// **'Lid'**
  String get sheetLid;

  /// No description provided for @sheetApplyAll.
  ///
  /// In en, this message translates to:
  /// **'Apply to all {count} totes'**
  String sheetApplyAll(int count);

  /// No description provided for @sheetDatabaseTitle.
  ///
  /// In en, this message translates to:
  /// **'WAREHOUSE DATABASE'**
  String get sheetDatabaseTitle;

  /// No description provided for @sheetPanLast.
  ///
  /// In en, this message translates to:
  /// **'Pan to Last Selected'**
  String get sheetPanLast;

  /// No description provided for @sheetSelectMode.
  ///
  /// In en, this message translates to:
  /// **'Select Tote Mode'**
  String get sheetSelectMode;

  /// No description provided for @sheetCollapseAll.
  ///
  /// In en, this message translates to:
  /// **'Collapse All'**
  String get sheetCollapseAll;

  /// No description provided for @sheetExpandAll.
  ///
  /// In en, this message translates to:
  /// **'Expand All'**
  String get sheetExpandAll;

  /// No description provided for @sheetHideFloor.
  ///
  /// In en, this message translates to:
  /// **'Hide Floor Totes'**
  String get sheetHideFloor;

  /// No description provided for @sheetShowFloor.
  ///
  /// In en, this message translates to:
  /// **'Show Floor Totes'**
  String get sheetShowFloor;

  /// No description provided for @sheetAddSmart.
  ///
  /// In en, this message translates to:
  /// **'Add New Smart Tote'**
  String get sheetAddSmart;

  /// No description provided for @sheetMagicWand.
  ///
  /// In en, this message translates to:
  /// **'Magic Wand: AI Organizer'**
  String get sheetMagicWand;

  /// No description provided for @sheetBatchColorTip.
  ///
  /// In en, this message translates to:
  /// **'Batch Color: Apply to all totes'**
  String get sheetBatchColorTip;

  /// No description provided for @sheetSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search items or tote ID...'**
  String get sheetSearchHint;

  /// No description provided for @sheetVoiceSearch.
  ///
  /// In en, this message translates to:
  /// **'Voice search'**
  String get sheetVoiceSearch;

  /// No description provided for @sheetToteName.
  ///
  /// In en, this message translates to:
  /// **'TOTE {name}'**
  String sheetToteName(String name);

  /// No description provided for @sheetContentsPending.
  ///
  /// In en, this message translates to:
  /// **'CONTENTS PENDING'**
  String get sheetContentsPending;

  /// No description provided for @sheetLabel.
  ///
  /// In en, this message translates to:
  /// **'LABEL: '**
  String get sheetLabel;

  /// No description provided for @sheetPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get sheetPhoto;

  /// No description provided for @sheetQr.
  ///
  /// In en, this message translates to:
  /// **'QR'**
  String get sheetQr;

  /// No description provided for @sheetColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get sheetColor;

  /// No description provided for @sheetStyle.
  ///
  /// In en, this message translates to:
  /// **'STYLE: '**
  String get sheetStyle;

  /// No description provided for @sheetXray.
  ///
  /// In en, this message translates to:
  /// **'X-RAY'**
  String get sheetXray;

  /// No description provided for @sheetDetailedDesc.
  ///
  /// In en, this message translates to:
  /// **'DETAILED DESCRIPTION'**
  String get sheetDetailedDesc;

  /// No description provided for @sheetTapAddDesc.
  ///
  /// In en, this message translates to:
  /// **'(Tap to add description)'**
  String get sheetTapAddDesc;

  /// No description provided for @sheetQuantities.
  ///
  /// In en, this message translates to:
  /// **'INVENTORY QUANTITIES'**
  String get sheetQuantities;

  /// No description provided for @sheetNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items added yet'**
  String get sheetNoItems;

  /// No description provided for @sheetVoiceQuantityTip.
  ///
  /// In en, this message translates to:
  /// **'Voice quantity'**
  String get sheetVoiceQuantityTip;

  /// No description provided for @sheetAddNewItem.
  ///
  /// In en, this message translates to:
  /// **'ADD NEW ITEM'**
  String get sheetAddNewItem;

  /// No description provided for @sheetVoiceAddItem.
  ///
  /// In en, this message translates to:
  /// **'Voice add item'**
  String get sheetVoiceAddItem;

  /// No description provided for @sheetGenerateQr.
  ///
  /// In en, this message translates to:
  /// **'Generate new QR code'**
  String get sheetGenerateQr;

  /// No description provided for @sheetEditDescTitle.
  ///
  /// In en, this message translates to:
  /// **'EDIT DESCRIPTION'**
  String get sheetEditDescTitle;

  /// No description provided for @sheetDescHint.
  ///
  /// In en, this message translates to:
  /// **'Enter detailed description...'**
  String get sheetDescHint;

  /// No description provided for @sheetVoiceInput.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get sheetVoiceInput;

  /// No description provided for @sheetCancel.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get sheetCancel;

  /// No description provided for @sheetSave.
  ///
  /// In en, this message translates to:
  /// **'SAVE'**
  String get sheetSave;

  /// No description provided for @sheetAddItemTitle.
  ///
  /// In en, this message translates to:
  /// **'ADD ITEM'**
  String get sheetAddItemTitle;

  /// No description provided for @sheetItemHint.
  ///
  /// In en, this message translates to:
  /// **'Item name (e.g. T-Shirts or ~5 Bolts)'**
  String get sheetItemHint;

  /// No description provided for @sheetAdd.
  ///
  /// In en, this message translates to:
  /// **'ADD'**
  String get sheetAdd;

  /// No description provided for @sheetQtyHint.
  ///
  /// In en, this message translates to:
  /// **'Enter quantity for {item}'**
  String sheetQtyHint(String item);

  /// No description provided for @sheetVoiceQtyTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice quantity for {item}'**
  String sheetVoiceQtyTitle(String item);

  /// No description provided for @sheetListening.
  ///
  /// In en, this message translates to:
  /// **'Listening...'**
  String get sheetListening;

  /// No description provided for @sheetTapMic.
  ///
  /// In en, this message translates to:
  /// **'Tap mic to speak'**
  String get sheetTapMic;

  /// No description provided for @sheetListen.
  ///
  /// In en, this message translates to:
  /// **'LISTEN'**
  String get sheetListen;

  /// No description provided for @sheetVocalButton.
  ///
  /// In en, this message translates to:
  /// **'Add vocal quantities (experimental)'**
  String get sheetVocalButton;

  /// No description provided for @sheetLess.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get sheetLess;

  /// No description provided for @sheetMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get sheetMore;

  /// No description provided for @sheetVocalHelp.
  ///
  /// In en, this message translates to:
  /// **'Speak your inventory in one go. Example: \"I have about 5 screws, exactly 2 hammers, and roughly 10 nails\". AI parses and adds items.'**
  String get sheetVocalHelp;

  /// No description provided for @organizerHeavyLow.
  ///
  /// In en, this message translates to:
  /// **'Heavy: better low'**
  String get organizerHeavyLow;

  /// No description provided for @organizerLightHigh.
  ///
  /// In en, this message translates to:
  /// **'Light: better higher'**
  String get organizerLightHigh;

  /// No description provided for @organizerReleaseDock.
  ///
  /// In en, this message translates to:
  /// **'Release to dock here'**
  String get organizerReleaseDock;

  /// No description provided for @organizerDragAnySlot.
  ///
  /// In en, this message translates to:
  /// **'Drag it onto any slot'**
  String get organizerDragAnySlot;

  /// No description provided for @organizerGrabOrAi.
  ///
  /// In en, this message translates to:
  /// **'Grab it to place, or AI places it in {seconds}s'**
  String organizerGrabOrAi(int seconds);

  /// No description provided for @organizerDocking.
  ///
  /// In en, this message translates to:
  /// **'Docking...'**
  String get organizerDocking;

  /// No description provided for @organizerMerging.
  ///
  /// In en, this message translates to:
  /// **'Merging...'**
  String get organizerMerging;

  /// No description provided for @organizerExecuting.
  ///
  /// In en, this message translates to:
  /// **'Executing...'**
  String get organizerExecuting;

  /// No description provided for @organizerPreviewMode.
  ///
  /// In en, this message translates to:
  /// **'Preview Mode'**
  String get organizerPreviewMode;

  /// No description provided for @organizerTitle.
  ///
  /// In en, this message translates to:
  /// **'AI ORGANIZER'**
  String get organizerTitle;

  /// No description provided for @organizerRemove.
  ///
  /// In en, this message translates to:
  /// **'REMOVE'**
  String get organizerRemove;

  /// No description provided for @organizerActionSwap.
  ///
  /// In en, this message translates to:
  /// **'SWAP'**
  String get organizerActionSwap;

  /// No description provided for @organizerActionMove.
  ///
  /// In en, this message translates to:
  /// **'MOVE'**
  String get organizerActionMove;

  /// No description provided for @organizerActionMerge.
  ///
  /// In en, this message translates to:
  /// **'MERGE'**
  String get organizerActionMerge;

  /// No description provided for @organizerActionRemove.
  ///
  /// In en, this message translates to:
  /// **'REMOVE'**
  String get organizerActionRemove;

  /// No description provided for @organizerUndo.
  ///
  /// In en, this message translates to:
  /// **'UNDO'**
  String get organizerUndo;

  /// No description provided for @organizerLetAiPlace.
  ///
  /// In en, this message translates to:
  /// **'LET AI PLACE'**
  String get organizerLetAiPlace;

  /// No description provided for @organizerDockingBtn.
  ///
  /// In en, this message translates to:
  /// **'DOCKING'**
  String get organizerDockingBtn;

  /// No description provided for @organizerPlaceNow.
  ///
  /// In en, this message translates to:
  /// **'PLACE NOW'**
  String get organizerPlaceNow;

  /// No description provided for @organizerApply.
  ///
  /// In en, this message translates to:
  /// **'APPLY'**
  String get organizerApply;

  /// No description provided for @organizerDone.
  ///
  /// In en, this message translates to:
  /// **'DONE'**
  String get organizerDone;

  /// No description provided for @organizerNext.
  ///
  /// In en, this message translates to:
  /// **'NEXT'**
  String get organizerNext;

  /// No description provided for @organizerSkip.
  ///
  /// In en, this message translates to:
  /// **'SKIP'**
  String get organizerSkip;

  /// No description provided for @organizerExit.
  ///
  /// In en, this message translates to:
  /// **'EXIT'**
  String get organizerExit;

  /// No description provided for @organizerAllApplied.
  ///
  /// In en, this message translates to:
  /// **'All recommended changes\nhave been applied.'**
  String get organizerAllApplied;

  /// No description provided for @organizerComplete.
  ///
  /// In en, this message translates to:
  /// **'Organization Complete'**
  String get organizerComplete;

  /// No description provided for @organizerCounts.
  ///
  /// In en, this message translates to:
  /// **'Applied: {applied}  •  Skipped: {skipped}'**
  String organizerCounts(int applied, int skipped);

  /// No description provided for @organizerClose.
  ///
  /// In en, this message translates to:
  /// **'CLOSE'**
  String get organizerClose;

  /// No description provided for @projectTitle.
  ///
  /// In en, this message translates to:
  /// **'PROJECT MANAGER'**
  String get projectTitle;

  /// No description provided for @projectUnsaved.
  ///
  /// In en, this message translates to:
  /// **'UNSAVED'**
  String get projectUnsaved;

  /// No description provided for @projectProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing...'**
  String get projectProcessing;

  /// No description provided for @projectActions.
  ///
  /// In en, this message translates to:
  /// **'ACTIONS'**
  String get projectActions;

  /// No description provided for @projectData.
  ///
  /// In en, this message translates to:
  /// **'PROJECT DATA'**
  String get projectData;

  /// No description provided for @projectRecent.
  ///
  /// In en, this message translates to:
  /// **'RECENT PROJECTS'**
  String get projectRecent;

  /// No description provided for @projectPathCopied.
  ///
  /// In en, this message translates to:
  /// **'Path copied: {path}'**
  String projectPathCopied(String path);

  /// No description provided for @projectCopyPath.
  ///
  /// In en, this message translates to:
  /// **'Copy path'**
  String get projectCopyPath;

  /// No description provided for @projectOpenFolder.
  ///
  /// In en, this message translates to:
  /// **'Open in file manager'**
  String get projectOpenFolder;

  /// No description provided for @projectMetaCreated.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get projectMetaCreated;

  /// No description provided for @projectMetaModified.
  ///
  /// In en, this message translates to:
  /// **'Last Modified'**
  String get projectMetaModified;

  /// No description provided for @projectMetaTotes.
  ///
  /// In en, this message translates to:
  /// **'Totes'**
  String get projectMetaTotes;

  /// No description provided for @projectMetaDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get projectMetaDescription;

  /// No description provided for @projectSaved.
  ///
  /// In en, this message translates to:
  /// **'Project saved successfully'**
  String get projectSaved;

  /// No description provided for @projectSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save project'**
  String get projectSaveFailed;

  /// No description provided for @projectSaveBtn.
  ///
  /// In en, this message translates to:
  /// **'SAVE PROJECT'**
  String get projectSaveBtn;

  /// No description provided for @projectNewBtn.
  ///
  /// In en, this message translates to:
  /// **'NEW PROJECT'**
  String get projectNewBtn;

  /// No description provided for @projectOpenBtn.
  ///
  /// In en, this message translates to:
  /// **'OPEN PROJECT'**
  String get projectOpenBtn;

  /// No description provided for @projectImportBtn.
  ///
  /// In en, this message translates to:
  /// **'IMPORT CSV'**
  String get projectImportBtn;

  /// No description provided for @projectCloseBtn.
  ///
  /// In en, this message translates to:
  /// **'CLOSE PROJECT'**
  String get projectCloseBtn;

  /// No description provided for @projectNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No data files yet'**
  String get projectNoFiles;

  /// No description provided for @projectImportHint.
  ///
  /// In en, this message translates to:
  /// **'Import a CSV to get started'**
  String get projectImportHint;

  /// No description provided for @projectNoRecent.
  ///
  /// In en, this message translates to:
  /// **'No recent projects'**
  String get projectNoRecent;

  /// No description provided for @projectOpenChip.
  ///
  /// In en, this message translates to:
  /// **'OPEN'**
  String get projectOpenChip;

  /// No description provided for @projectNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get projectNewTitle;

  /// No description provided for @projectNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Project Name'**
  String get projectNameLabel;

  /// No description provided for @projectCancel.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get projectCancel;

  /// No description provided for @projectCreate.
  ///
  /// In en, this message translates to:
  /// **'CREATE'**
  String get projectCreate;

  /// No description provided for @projectEnterName.
  ///
  /// In en, this message translates to:
  /// **'Please enter a project name'**
  String get projectEnterName;

  /// No description provided for @projectCreated.
  ///
  /// In en, this message translates to:
  /// **'Project \"{name}\" created successfully'**
  String projectCreated(String name);

  /// No description provided for @projectCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to create project'**
  String get projectCreateFailed;

  /// No description provided for @projectOpened.
  ///
  /// In en, this message translates to:
  /// **'Project \"{name}\" opened'**
  String projectOpened(String name);

  /// No description provided for @projectOpenCancelled.
  ///
  /// In en, this message translates to:
  /// **'Failed to open project or cancelled'**
  String get projectOpenCancelled;

  /// No description provided for @projectOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to open project'**
  String get projectOpenFailed;

  /// No description provided for @projectCsvImported.
  ///
  /// In en, this message translates to:
  /// **'CSV imported: {file}'**
  String projectCsvImported(String file);

  /// No description provided for @projectImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Import cancelled or failed'**
  String get projectImportFailed;

  /// No description provided for @projectUnsavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Unsaved Changes'**
  String get projectUnsavedTitle;

  /// No description provided for @projectUnsavedBody.
  ///
  /// In en, this message translates to:
  /// **'Save changes before closing?'**
  String get projectUnsavedBody;

  /// No description provided for @projectDiscard.
  ///
  /// In en, this message translates to:
  /// **'DISCARD'**
  String get projectDiscard;

  /// No description provided for @projectSave.
  ///
  /// In en, this message translates to:
  /// **'SAVE'**
  String get projectSave;

  /// No description provided for @projectClosed.
  ///
  /// In en, this message translates to:
  /// **'Project closed'**
  String get projectClosed;

  /// No description provided for @projectRows.
  ///
  /// In en, this message translates to:
  /// **'{count} rows'**
  String projectRows(int count);

  /// No description provided for @projectNoData.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get projectNoData;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'SETTINGS'**
  String get settingsTitle;

  /// No description provided for @settingsTitlePro.
  ///
  /// In en, this message translates to:
  /// **'PRO SETTINGS'**
  String get settingsTitlePro;

  /// No description provided for @settingsGuestBanner.
  ///
  /// In en, this message translates to:
  /// **'GUEST MODE: Sync Disabled'**
  String get settingsGuestBanner;

  /// No description provided for @settingsOperatorProfile.
  ///
  /// In en, this message translates to:
  /// **'OPERATOR PROFILE'**
  String get settingsOperatorProfile;

  /// No description provided for @settingsGuestOperator.
  ///
  /// In en, this message translates to:
  /// **'GUEST OPERATOR'**
  String get settingsGuestOperator;

  /// No description provided for @settingsOfflineMode.
  ///
  /// In en, this message translates to:
  /// **'Offline Mode / Limited Sync'**
  String get settingsOfflineMode;

  /// No description provided for @settingsSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get settingsSignOut;

  /// No description provided for @settingsProModeHeader.
  ///
  /// In en, this message translates to:
  /// **'PRO MODE'**
  String get settingsProModeHeader;

  /// No description provided for @settingsProModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Pro Mode (AI Features)'**
  String get settingsProModeTitle;

  /// No description provided for @settingsProModeSub.
  ///
  /// In en, this message translates to:
  /// **'Disable to save API calls (Offline Mode)'**
  String get settingsProModeSub;

  /// No description provided for @settingsProOn.
  ///
  /// In en, this message translates to:
  /// **'Pro Mode ON: AI features enabled'**
  String get settingsProOn;

  /// No description provided for @settingsProOff.
  ///
  /// In en, this message translates to:
  /// **'Pro Mode OFF: Offline mode (AI skipped)'**
  String get settingsProOff;

  /// No description provided for @settingsFacilityGrid.
  ///
  /// In en, this message translates to:
  /// **'FACILITY GRID'**
  String get settingsFacilityGrid;

  /// No description provided for @settingsRows.
  ///
  /// In en, this message translates to:
  /// **'Rows'**
  String get settingsRows;

  /// No description provided for @settingsCols.
  ///
  /// In en, this message translates to:
  /// **'Cols'**
  String get settingsCols;

  /// No description provided for @settingsApplyGrid.
  ///
  /// In en, this message translates to:
  /// **'APPLY GRID RESIZE'**
  String get settingsApplyGrid;

  /// No description provided for @settingsSlotLabels.
  ///
  /// In en, this message translates to:
  /// **'SLOT LABELS (A1, B2...)'**
  String get settingsSlotLabels;

  /// No description provided for @settingsLettersOn.
  ///
  /// In en, this message translates to:
  /// **'Letters on'**
  String get settingsLettersOn;

  /// No description provided for @settingsLettersColumns.
  ///
  /// In en, this message translates to:
  /// **'Columns (A,B,C left→right)'**
  String get settingsLettersColumns;

  /// No description provided for @settingsLettersRows.
  ///
  /// In en, this message translates to:
  /// **'Rows (A,B,C bottom→top)'**
  String get settingsLettersRows;

  /// No description provided for @settingsColumnsCaps.
  ///
  /// In en, this message translates to:
  /// **'COLUMNS'**
  String get settingsColumnsCaps;

  /// No description provided for @settingsRowsCaps.
  ///
  /// In en, this message translates to:
  /// **'ROWS'**
  String get settingsRowsCaps;

  /// No description provided for @settingsStartAt.
  ///
  /// In en, this message translates to:
  /// **'Start at'**
  String get settingsStartAt;

  /// No description provided for @settingsStartBase.
  ///
  /// In en, this message translates to:
  /// **'Base (bottom = 1/A)'**
  String get settingsStartBase;

  /// No description provided for @settingsStartTop.
  ///
  /// In en, this message translates to:
  /// **'Top (top = 1/A)'**
  String get settingsStartTop;

  /// No description provided for @settingsBaseBottom.
  ///
  /// In en, this message translates to:
  /// **'BASE (BOTTOM)'**
  String get settingsBaseBottom;

  /// No description provided for @settingsTopCaps.
  ///
  /// In en, this message translates to:
  /// **'TOP'**
  String get settingsTopCaps;

  /// No description provided for @settingsColorThemeHeader.
  ///
  /// In en, this message translates to:
  /// **'COLOR THEME (UI)'**
  String get settingsColorThemeHeader;

  /// No description provided for @settingsColorTheme.
  ///
  /// In en, this message translates to:
  /// **'Color Theme'**
  String get settingsColorTheme;

  /// No description provided for @settingsThemeNeon.
  ///
  /// In en, this message translates to:
  /// **'NEON'**
  String get settingsThemeNeon;

  /// No description provided for @settingsThemeCyan.
  ///
  /// In en, this message translates to:
  /// **'CYAN'**
  String get settingsThemeCyan;

  /// No description provided for @settingsThemeXenon.
  ///
  /// In en, this message translates to:
  /// **'XENON'**
  String get settingsThemeXenon;

  /// No description provided for @settingsThemeAmber.
  ///
  /// In en, this message translates to:
  /// **'AMBER'**
  String get settingsThemeAmber;

  /// No description provided for @settingsThemeMagenta.
  ///
  /// In en, this message translates to:
  /// **'MAGENTA'**
  String get settingsThemeMagenta;

  /// No description provided for @settingsThemeMinimalist.
  ///
  /// In en, this message translates to:
  /// **'MINIMALIST'**
  String get settingsThemeMinimalist;

  /// No description provided for @settingsThemeTrust.
  ///
  /// In en, this message translates to:
  /// **'TRUST'**
  String get settingsThemeTrust;

  /// No description provided for @settingsMaterialHeader.
  ///
  /// In en, this message translates to:
  /// **'MATERIAL SYSTEM (3D)'**
  String get settingsMaterialHeader;

  /// No description provided for @settingsRackMaterial.
  ///
  /// In en, this message translates to:
  /// **'Rack Material'**
  String get settingsRackMaterial;

  /// No description provided for @settingsMaterialMetalSub.
  ///
  /// In en, this message translates to:
  /// **'METAL (Steel Frame)'**
  String get settingsMaterialMetalSub;

  /// No description provided for @settingsMaterialWoodSub.
  ///
  /// In en, this message translates to:
  /// **'WOOD (Natural Frame)'**
  String get settingsMaterialWoodSub;

  /// No description provided for @settingsMaterialPlasticSub.
  ///
  /// In en, this message translates to:
  /// **'PLASTIC (Tubular)'**
  String get settingsMaterialPlasticSub;

  /// No description provided for @settingsMetal.
  ///
  /// In en, this message translates to:
  /// **'METAL'**
  String get settingsMetal;

  /// No description provided for @settingsWood.
  ///
  /// In en, this message translates to:
  /// **'WOOD'**
  String get settingsWood;

  /// No description provided for @settingsPlastic.
  ///
  /// In en, this message translates to:
  /// **'PLASTIC'**
  String get settingsPlastic;

  /// No description provided for @settingsVisualHeader.
  ///
  /// In en, this message translates to:
  /// **'VISUAL CONFIGURATION'**
  String get settingsVisualHeader;

  /// No description provided for @settingsAutoPan.
  ///
  /// In en, this message translates to:
  /// **'Auto-Pan Camera'**
  String get settingsAutoPan;

  /// No description provided for @settingsAutoPanSub.
  ///
  /// In en, this message translates to:
  /// **'Camera follows Next/Prev selection'**
  String get settingsAutoPanSub;

  /// No description provided for @settingsEmojis.
  ///
  /// In en, this message translates to:
  /// **'Interactive Emojis'**
  String get settingsEmojis;

  /// No description provided for @settingsEmojisSub.
  ///
  /// In en, this message translates to:
  /// **'Juiced physics: bouncy hops, frictionless slide'**
  String get settingsEmojisSub;

  /// No description provided for @settingsResetEmoji.
  ///
  /// In en, this message translates to:
  /// **'Reset Emoji Physics'**
  String get settingsResetEmoji;

  /// No description provided for @settingsResetEmojiSub.
  ///
  /// In en, this message translates to:
  /// **'Drop all emojis back to starting positions'**
  String get settingsResetEmojiSub;

  /// No description provided for @settingsEmojiReset.
  ///
  /// In en, this message translates to:
  /// **'Physics reset - emojis will drop!'**
  String get settingsEmojiReset;

  /// No description provided for @settingsSoundFx.
  ///
  /// In en, this message translates to:
  /// **'Sound Effects'**
  String get settingsSoundFx;

  /// No description provided for @settingsSoundFxSub.
  ///
  /// In en, this message translates to:
  /// **'Satisfying \'snack\' sound on actions'**
  String get settingsSoundFxSub;

  /// No description provided for @settingsVibration.
  ///
  /// In en, this message translates to:
  /// **'Action Vibrations'**
  String get settingsVibration;

  /// No description provided for @settingsVibrationSub.
  ///
  /// In en, this message translates to:
  /// **'Tactile feedback on selection and movement'**
  String get settingsVibrationSub;

  /// No description provided for @settingsFloorTexture.
  ///
  /// In en, this message translates to:
  /// **'Floor Texture'**
  String get settingsFloorTexture;

  /// No description provided for @settingsFloorCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current: {texture}'**
  String settingsFloorCurrent(String texture);

  /// No description provided for @settingsFloorVoid.
  ///
  /// In en, this message translates to:
  /// **'VOID'**
  String get settingsFloorVoid;

  /// No description provided for @settingsFloorConcrete.
  ///
  /// In en, this message translates to:
  /// **'CONCRETE'**
  String get settingsFloorConcrete;

  /// No description provided for @settingsFloorVinyl.
  ///
  /// In en, this message translates to:
  /// **'VINYL'**
  String get settingsFloorVinyl;

  /// No description provided for @settingsFloorBlackVoid.
  ///
  /// In en, this message translates to:
  /// **'BLACK VOID'**
  String get settingsFloorBlackVoid;

  /// No description provided for @settingsFloorVinylLight.
  ///
  /// In en, this message translates to:
  /// **'VINYL (LIGHT)'**
  String get settingsFloorVinylLight;

  /// No description provided for @settingsToteShape.
  ///
  /// In en, this message translates to:
  /// **'Tote Shape'**
  String get settingsToteShape;

  /// No description provided for @settingsToteShapeSub.
  ///
  /// In en, this message translates to:
  /// **'Box = solid wall, Trapezoid = nesting bins'**
  String get settingsToteShapeSub;

  /// No description provided for @settingsStyleApplied.
  ///
  /// In en, this message translates to:
  /// **'Style applied to all totes'**
  String get settingsStyleApplied;

  /// No description provided for @settingsShapeBox.
  ///
  /// In en, this message translates to:
  /// **'SOLID BOX'**
  String get settingsShapeBox;

  /// No description provided for @settingsShapeTrapezoid.
  ///
  /// In en, this message translates to:
  /// **'TRAPEZOID BIN'**
  String get settingsShapeTrapezoid;

  /// No description provided for @settingsBodyColor.
  ///
  /// In en, this message translates to:
  /// **'Default Body Color'**
  String get settingsBodyColor;

  /// No description provided for @settingsAppliedNew.
  ///
  /// In en, this message translates to:
  /// **'Applied to new totes'**
  String get settingsAppliedNew;

  /// No description provided for @settingsLidColor.
  ///
  /// In en, this message translates to:
  /// **'Default Lid Color'**
  String get settingsLidColor;

  /// No description provided for @settingsApplyStyleAll.
  ///
  /// In en, this message translates to:
  /// **'APPLY STYLE TO ALL TOTES'**
  String get settingsApplyStyleAll;

  /// No description provided for @settingsStyleAppliedBang.
  ///
  /// In en, this message translates to:
  /// **'Style applied to all totes!'**
  String get settingsStyleAppliedBang;

  /// No description provided for @settingsQrHeader.
  ///
  /// In en, this message translates to:
  /// **'QR CODE EXPORT'**
  String get settingsQrHeader;

  /// No description provided for @settingsQrAutoUpdate.
  ///
  /// In en, this message translates to:
  /// **'Auto Update QR Locations on tote move'**
  String get settingsQrAutoUpdate;

  /// No description provided for @settingsQrAutoUpdateSub.
  ///
  /// In en, this message translates to:
  /// **'When on, QR position (row/col/orphan) updates to landing spot when totes move'**
  String get settingsQrAutoUpdateSub;

  /// No description provided for @settingsQrColorSub.
  ///
  /// In en, this message translates to:
  /// **'Body/lid colors'**
  String get settingsQrColorSub;

  /// No description provided for @settingsQrQuantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity of items'**
  String get settingsQrQuantity;

  /// No description provided for @settingsQrQuantitySub.
  ///
  /// In en, this message translates to:
  /// **'Item counts'**
  String get settingsQrQuantitySub;

  /// No description provided for @settingsQrItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get settingsQrItems;

  /// No description provided for @settingsQrItemsSub.
  ///
  /// In en, this message translates to:
  /// **'Item names'**
  String get settingsQrItemsSub;

  /// No description provided for @settingsQrDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get settingsQrDescription;

  /// No description provided for @settingsQrDescriptionSub.
  ///
  /// In en, this message translates to:
  /// **'Contents text'**
  String get settingsQrDescriptionSub;

  /// No description provided for @settingsQrPosition.
  ///
  /// In en, this message translates to:
  /// **'Position on rack'**
  String get settingsQrPosition;

  /// No description provided for @settingsQrPositionSub.
  ///
  /// In en, this message translates to:
  /// **'Row/col'**
  String get settingsQrPositionSub;

  /// No description provided for @settingsQrWorld.
  ///
  /// In en, this message translates to:
  /// **'World coordinates'**
  String get settingsQrWorld;

  /// No description provided for @settingsQrWorldSub.
  ///
  /// In en, this message translates to:
  /// **'orphanX/orphanZ (off by default)'**
  String get settingsQrWorldSub;

  /// No description provided for @settingsQrPhotoPath.
  ///
  /// In en, this message translates to:
  /// **'Link to front photo filepath (EXPERIMENTAL)'**
  String get settingsQrPhotoPath;

  /// No description provided for @settingsQrPhotoPathSub.
  ///
  /// In en, this message translates to:
  /// **'Saved project filepath will show on QR scan; cloud QR photo links coming soon'**
  String get settingsQrPhotoPathSub;

  /// No description provided for @settingsExportAllQr.
  ///
  /// In en, this message translates to:
  /// **'EXPORT ALL QR CODES'**
  String get settingsExportAllQr;

  /// No description provided for @settingsExportQrBook.
  ///
  /// In en, this message translates to:
  /// **'EXPORT MULTI-PAGE QR BOOK'**
  String get settingsExportQrBook;

  /// No description provided for @settingsPrintQr.
  ///
  /// In en, this message translates to:
  /// **'PRINT QR CODES'**
  String get settingsPrintQr;

  /// No description provided for @settingsProjectMgmt.
  ///
  /// In en, this message translates to:
  /// **'PROJECT MANAGEMENT'**
  String get settingsProjectMgmt;

  /// No description provided for @settingsDataHeader.
  ///
  /// In en, this message translates to:
  /// **'DATA & LOGISTICS'**
  String get settingsDataHeader;

  /// No description provided for @settingsSmartExport.
  ///
  /// In en, this message translates to:
  /// **'SMART EXPORT (CSV + JSON)'**
  String get settingsSmartExport;

  /// No description provided for @settingsOpenConsole.
  ///
  /// In en, this message translates to:
  /// **'OPEN SYSTEM CONSOLE'**
  String get settingsOpenConsole;

  /// No description provided for @settingsTryTestData.
  ///
  /// In en, this message translates to:
  /// **'TRY WITH TEST DATA (TEST RACK)'**
  String get settingsTryTestData;

  /// No description provided for @settingsDanger.
  ///
  /// In en, this message translates to:
  /// **'DANGER ZONE'**
  String get settingsDanger;

  /// No description provided for @settingsResetWarn.
  ///
  /// In en, this message translates to:
  /// **'Resetting facility will erase all metadata.'**
  String get settingsResetWarn;

  /// No description provided for @settingsResetLayout.
  ///
  /// In en, this message translates to:
  /// **'RESET FACILITY LAYOUT'**
  String get settingsResetLayout;

  /// No description provided for @settingsHelpAbout.
  ///
  /// In en, this message translates to:
  /// **'HELP & ABOUT'**
  String get settingsHelpAbout;

  /// No description provided for @settingsNomenclature.
  ///
  /// In en, this message translates to:
  /// **'Nomenclature'**
  String get settingsNomenclature;

  /// No description provided for @settingsNomenclatureSub.
  ///
  /// In en, this message translates to:
  /// **'Learn the subscript/superscript slot labels (Letterₙᵐ)'**
  String get settingsNomenclatureSub;

  /// No description provided for @settingsReplayTour.
  ///
  /// In en, this message translates to:
  /// **'Show feature walkthrough again'**
  String get settingsReplayTour;

  /// No description provided for @settingsReplayTourSub.
  ///
  /// In en, this message translates to:
  /// **'Replay the first-run tutorial'**
  String get settingsReplayTourSub;

  /// No description provided for @settingsReplayTourSnack.
  ///
  /// In en, this message translates to:
  /// **'Feature walkthrough will show when you return.'**
  String get settingsReplayTourSnack;

  /// No description provided for @settingsHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get settingsHelp;

  /// No description provided for @settingsHelpSub.
  ///
  /// In en, this message translates to:
  /// **'Quick reference guide'**
  String get settingsHelpSub;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @settingsAboutSub.
  ///
  /// In en, this message translates to:
  /// **'Release • Version 1.0.5'**
  String get settingsAboutSub;

  /// No description provided for @settingsRelease.
  ///
  /// In en, this message translates to:
  /// **'RELEASE'**
  String get settingsRelease;

  /// No description provided for @settingsAppName.
  ///
  /// In en, this message translates to:
  /// **'Digital Twin Inventory'**
  String get settingsAppName;

  /// No description provided for @settingsCopyright.
  ///
  /// In en, this message translates to:
  /// **'© 2026 All Rights Reserved'**
  String get settingsCopyright;

  /// No description provided for @settingsQuickHelp.
  ///
  /// In en, this message translates to:
  /// **'QUICK HELP'**
  String get settingsQuickHelp;

  /// No description provided for @settingsHelpNavTitle.
  ///
  /// In en, this message translates to:
  /// **'NAVIGATION'**
  String get settingsHelpNavTitle;

  /// No description provided for @settingsHelpNavBody.
  ///
  /// In en, this message translates to:
  /// **'• Tap tote to select\n• Drag to move totes\n• Pinch to zoom\n• Two-finger pan to scroll'**
  String get settingsHelpNavBody;

  /// No description provided for @settingsHelpCamTitle.
  ///
  /// In en, this message translates to:
  /// **'CAMERA CONTROLS'**
  String get settingsHelpCamTitle;

  /// No description provided for @settingsHelpCamBody.
  ///
  /// In en, this message translates to:
  /// **'• Use ◀ ▶ ▲ ▼ arrows to browse totes\n• Select-all (above eye): tap = select all, long-press = deselect\n• History icon: deep log of tote moves\n• Eye icon toggles labels'**
  String get settingsHelpCamBody;

  /// No description provided for @settingsHelpVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'VOICE & QR'**
  String get settingsHelpVoiceTitle;

  /// No description provided for @settingsHelpVoiceBody.
  ///
  /// In en, this message translates to:
  /// **'• Mic next to description/quantity for voice input\n• Yellow ~ button toggles exact vs approximate\n• Generate QR per tote in Database; Export all in Settings'**
  String get settingsHelpVoiceBody;

  /// No description provided for @settingsHelpAiTitle.
  ///
  /// In en, this message translates to:
  /// **'AI FEATURES'**
  String get settingsHelpAiTitle;

  /// No description provided for @settingsHelpAiBody.
  ///
  /// In en, this message translates to:
  /// **'• Select a tote first, then Camera button scans contents\n• Magic wand generates organization plan\n• X-Ray mode shows item emojis'**
  String get settingsHelpAiBody;

  /// No description provided for @settingsHelpOrgTitle.
  ///
  /// In en, this message translates to:
  /// **'AI ORGANIZATION (EXPERIMENTAL)'**
  String get settingsHelpOrgTitle;

  /// No description provided for @settingsHelpOrgBody.
  ///
  /// In en, this message translates to:
  /// **'The Gemini AI organization feature is experimental and under development. Results may vary. We recommend populating totes with test data first to verify behavior.'**
  String get settingsHelpOrgBody;

  /// No description provided for @settingsHelpColorTitle.
  ///
  /// In en, this message translates to:
  /// **'COLOR & APPEARANCE'**
  String get settingsHelpColorTitle;

  /// No description provided for @settingsHelpColorBody.
  ///
  /// In en, this message translates to:
  /// **'• In Settings → Color Theme, switch between NEON, CYAN, XENON, AMBER, MAGENTA, MINIMALIST, and TRUST to change the UI glow.\n• Material System (WOOD / METAL / PLASTIC) only changes the rack look in 3D, not the UI colors.\n• Default Body/Lid Color controls the palette new totes start with; use “Apply style to all totes” to push it across the rack.'**
  String get settingsHelpColorBody;

  /// No description provided for @settingsHelpStartTitle.
  ///
  /// In en, this message translates to:
  /// **'GETTING STARTED'**
  String get settingsHelpStartTitle;

  /// No description provided for @settingsHelpStartBody.
  ///
  /// In en, this message translates to:
  /// **'Use \'Open Test Rack\' in Settings to try the AI organizer, merges and swap animations on fake bins. Your real rack is not changed.'**
  String get settingsHelpStartBody;

  /// No description provided for @settingsClose.
  ///
  /// In en, this message translates to:
  /// **'CLOSE'**
  String get settingsClose;

  /// No description provided for @settingsNoRackTotes.
  ///
  /// In en, this message translates to:
  /// **'No rack totes to export'**
  String get settingsNoRackTotes;

  /// No description provided for @settingsExportAllTitle.
  ///
  /// In en, this message translates to:
  /// **'EXPORT ALL QR CODES'**
  String get settingsExportAllTitle;

  /// No description provided for @settingsExportAllBody.
  ///
  /// In en, this message translates to:
  /// **'{count} totes. Individual files (one per tote), not PDF. Share to folder or email.'**
  String settingsExportAllBody(int count);

  /// No description provided for @settingsCancel.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get settingsCancel;

  /// No description provided for @settingsExportBtn.
  ///
  /// In en, this message translates to:
  /// **'EXPORT'**
  String get settingsExportBtn;

  /// No description provided for @settingsExportReady.
  ///
  /// In en, this message translates to:
  /// **'Export ready'**
  String get settingsExportReady;

  /// No description provided for @settingsExportError.
  ///
  /// In en, this message translates to:
  /// **'Export error: {error}'**
  String settingsExportError(String error);

  /// No description provided for @settingsGeneratingPdf.
  ///
  /// In en, this message translates to:
  /// **'Generating PDF...'**
  String get settingsGeneratingPdf;

  /// No description provided for @settingsNoValidQr.
  ///
  /// In en, this message translates to:
  /// **'No valid QR codes'**
  String get settingsNoValidQr;

  /// No description provided for @settingsExportedPages.
  ///
  /// In en, this message translates to:
  /// **'Exported {count} pages'**
  String settingsExportedPages(int count);

  /// No description provided for @settingsFloorLabel.
  ///
  /// In en, this message translates to:
  /// **'Floor ({x}, {z})'**
  String settingsFloorLabel(String x, String z);

  /// No description provided for @settingsPrintTitle.
  ///
  /// In en, this message translates to:
  /// **'PRINT QR CODES'**
  String get settingsPrintTitle;

  /// No description provided for @settingsPrintSizes.
  ///
  /// In en, this message translates to:
  /// **'Label sizes: 1×1\", 2×2\", Avery 5160 (30/sheet), Other (custom)'**
  String get settingsPrintSizes;

  /// No description provided for @settingsPrintHint.
  ///
  /// In en, this message translates to:
  /// **'Export as JPEG/PNG first, then print from your device.'**
  String get settingsPrintHint;

  /// No description provided for @settingsAboutSystem.
  ///
  /// In en, this message translates to:
  /// **'3D Inventory Management System\nPowered by Google Gemini AI'**
  String get settingsAboutSystem;

  /// No description provided for @settingsAboutCopyright.
  ///
  /// In en, this message translates to:
  /// **'© 2026 Digital Twin Inventory\nAll Rights Reserved'**
  String get settingsAboutCopyright;

  /// No description provided for @settingsVersion.
  ///
  /// In en, this message translates to:
  /// **'Version 1.0.5'**
  String get settingsVersion;

  /// No description provided for @settingsGridResized.
  ///
  /// In en, this message translates to:
  /// **'Grid resized successfully!'**
  String get settingsGridResized;

  /// No description provided for @settingsDataLoss.
  ///
  /// In en, this message translates to:
  /// **'DATA LOSS WARNING'**
  String get settingsDataLoss;

  /// No description provided for @settingsShrinkWarn.
  ///
  /// In en, this message translates to:
  /// **'Shrinking the grid will permanently DELETE {count} tote(s) that no longer fit.'**
  String settingsShrinkWarn(int count);

  /// No description provided for @settingsExportBefore.
  ///
  /// In en, this message translates to:
  /// **'Would you like to export your data before proceeding?'**
  String get settingsExportBefore;

  /// No description provided for @settingsCannotUndo.
  ///
  /// In en, this message translates to:
  /// **'This action cannot be undone.'**
  String get settingsCannotUndo;

  /// No description provided for @settingsBackupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved to project folder!'**
  String get settingsBackupSaved;

  /// No description provided for @settingsExportBackup.
  ///
  /// In en, this message translates to:
  /// **'EXPORT BACKUP'**
  String get settingsExportBackup;

  /// No description provided for @settingsDeleteResize.
  ///
  /// In en, this message translates to:
  /// **'DELETE & RESIZE'**
  String get settingsDeleteResize;

  /// No description provided for @settingsGridResizedDeleted.
  ///
  /// In en, this message translates to:
  /// **'Grid resized. {count} tote(s) deleted.'**
  String settingsGridResizedDeleted(int count);

  /// No description provided for @settingsTestRefilled.
  ///
  /// In en, this message translates to:
  /// **'Test Rack refilled: {count} fake bins.'**
  String settingsTestRefilled(int count);

  /// No description provided for @settingsTestOpen.
  ///
  /// In en, this message translates to:
  /// **'Test Rack open: {count} fake bins. Your rack is saved and untouched.'**
  String settingsTestOpen(int count);

  /// No description provided for @settingsTestFail.
  ///
  /// In en, this message translates to:
  /// **'Could not open the Test Rack.'**
  String get settingsTestFail;

  /// No description provided for @settingsMyRack.
  ///
  /// In en, this message translates to:
  /// **'MY RACK'**
  String get settingsMyRack;

  /// No description provided for @settingsRefillTest.
  ///
  /// In en, this message translates to:
  /// **'REFILL TEST RACK'**
  String get settingsRefillTest;

  /// No description provided for @settingsOpenTest.
  ///
  /// In en, this message translates to:
  /// **'OPEN TEST RACK (FAKE DATA)'**
  String get settingsOpenTest;

  /// No description provided for @settingsBackToMine.
  ///
  /// In en, this message translates to:
  /// **'BACK TO MY RACK'**
  String get settingsBackToMine;

  /// No description provided for @settingsBackOnRack.
  ///
  /// In en, this message translates to:
  /// **'Back on your rack.'**
  String get settingsBackOnRack;

  /// No description provided for @settingsRackReopenFail.
  ///
  /// In en, this message translates to:
  /// **'Could not reopen your rack.'**
  String get settingsRackReopenFail;

  /// No description provided for @settingsInTest.
  ///
  /// In en, this message translates to:
  /// **'You are in the Test Rack. Nothing here touches your real bins.'**
  String get settingsInTest;

  /// No description provided for @settingsTestBlurb.
  ///
  /// In en, this message translates to:
  /// **'Fake bins in a separate project, with pairs PREVIEW SORT can merge.'**
  String get settingsTestBlurb;

  /// No description provided for @settingsNoProjectOpen.
  ///
  /// In en, this message translates to:
  /// **'No Project Open'**
  String get settingsNoProjectOpen;

  /// No description provided for @settingsOrganizeFolders.
  ///
  /// In en, this message translates to:
  /// **'Organize data with folders'**
  String get settingsOrganizeFolders;

  /// No description provided for @settingsCreateOrOpen.
  ///
  /// In en, this message translates to:
  /// **'Create or open a project to manage files'**
  String get settingsCreateOrOpen;

  /// No description provided for @settingsOpenManager.
  ///
  /// In en, this message translates to:
  /// **'OPEN PROJECT MANAGER'**
  String get settingsOpenManager;

  /// No description provided for @settingsQrColor.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get settingsQrColor;

  /// No description provided for @aiStatusGrokReady.
  ///
  /// In en, this message translates to:
  /// **'Grok ready (key {key})'**
  String aiStatusGrokReady(String key);

  /// No description provided for @aiStatusGrokNoKey.
  ///
  /// In en, this message translates to:
  /// **'Grok selected, no key yet. Scan or paste one.'**
  String get aiStatusGrokNoKey;

  /// No description provided for @aiPanelStatusGrokReady.
  ///
  /// In en, this message translates to:
  /// **'Grok ready (key {key})'**
  String aiPanelStatusGrokReady(String key);

  /// No description provided for @aiPanelStatusGrokNoKey.
  ///
  /// In en, this message translates to:
  /// **'Grok selected, no key yet. Scan or paste one.'**
  String get aiPanelStatusGrokNoKey;

  /// No description provided for @aiPanelGrokSaved.
  ///
  /// In en, this message translates to:
  /// **'Grok key saved in the phone keystore.'**
  String get aiPanelGrokSaved;

  /// No description provided for @aiPanelWebNote.
  ///
  /// In en, this message translates to:
  /// **'AI keys are added in the Android app. This web demo does not keep keys.'**
  String get aiPanelWebNote;

  /// No description provided for @pairGrok.
  ///
  /// In en, this message translates to:
  /// **'Grok connected from your PC'**
  String get pairGrok;

  /// No description provided for @grokNoKey.
  ///
  /// In en, this message translates to:
  /// **'No Grok key on this phone. Open Settings > AI and add your key.'**
  String get grokNoKey;

  /// No description provided for @grokTimeout.
  ///
  /// In en, this message translates to:
  /// **'Grok took too long to answer. The photo is saved; try again.'**
  String get grokTimeout;

  /// No description provided for @grokOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection to Grok. The photo is saved; scan again when online.'**
  String get grokOffline;

  /// No description provided for @grokUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Grok sent an unreadable reply.'**
  String get grokUnreadable;

  /// No description provided for @grokDeclined.
  ///
  /// In en, this message translates to:
  /// **'Grok declined to describe this photo. Add the items by hand or retake the photo.'**
  String get grokDeclined;

  /// No description provided for @grokOutOfRoom.
  ///
  /// In en, this message translates to:
  /// **'Grok ran out of room before answering. Try fewer photos at once.'**
  String get grokOutOfRoom;

  /// No description provided for @grokKeyRejected.
  ///
  /// In en, this message translates to:
  /// **'Grok key was rejected. Add a fresh key in Settings > AI.'**
  String get grokKeyRejected;

  /// No description provided for @grokRateLimit.
  ///
  /// In en, this message translates to:
  /// **'Grok rate limit reached. Waiting and retrying...'**
  String get grokRateLimit;

  /// No description provided for @grokBusy.
  ///
  /// In en, this message translates to:
  /// **'Grok is busy right now. Try again in a minute.'**
  String get grokBusy;

  /// No description provided for @grokError.
  ///
  /// In en, this message translates to:
  /// **'Grok error {status}'**
  String grokError(int status);

  /// No description provided for @grokErrorDetail.
  ///
  /// In en, this message translates to:
  /// **'Grok error {status}: {detail}'**
  String grokErrorDetail(int status, String detail);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
