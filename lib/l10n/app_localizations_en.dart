// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get commonOk => 'OK';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonClose => 'Close';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonUndoCaps => 'UNDO';

  @override
  String get commonApply => 'Apply';

  @override
  String get commonSkip => 'Skip';

  @override
  String get commonBack => 'Back';

  @override
  String get commonDone => 'Done';

  @override
  String get commonYes => 'Yes';

  @override
  String get commonNo => 'No';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonRemove => 'Remove';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonNext => 'Next';

  @override
  String get commonPrevious => 'Previous';

  @override
  String get commonSearch => 'Search';

  @override
  String get commonSettings => 'Settings';

  @override
  String get commonOn => 'On';

  @override
  String get commonOff => 'Off';

  @override
  String get commonError => 'Error';

  @override
  String commonErrorDetail(String detail) {
    return 'Error: $detail';
  }

  @override
  String get languageSection => 'LANGUAGE';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSubtitle => 'App text, and the names AI gives new items';

  @override
  String get languageSystem => 'Phone default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSpanish => 'Español';

  @override
  String get categoryTools => 'Tools';

  @override
  String get categoryHardware => 'Hardware';

  @override
  String get categoryElectrical => 'Electrical';

  @override
  String get categoryCraft => 'Craft';

  @override
  String get categoryOfficePaper => 'Office & Paper';

  @override
  String get categoryKitchen => 'Kitchen';

  @override
  String get categoryFoodPantry => 'Food & Pantry';

  @override
  String get categoryClothing => 'Clothing';

  @override
  String get categoryLinens => 'Linens';

  @override
  String get categoryHolidayDecor => 'Holiday & Decor';

  @override
  String get categoryToysGames => 'Toys & Games';

  @override
  String get categorySportsOutdoor => 'Sports & Outdoor';

  @override
  String get categoryGarden => 'Garden';

  @override
  String get categoryCleaning => 'Cleaning';

  @override
  String get categoryAutomotive => 'Automotive';

  @override
  String get categoryHealthPersonal => 'Health & Personal';

  @override
  String get categoryPaintFinishing => 'Paint & Finishing';

  @override
  String get categoryGeneral => 'General';

  @override
  String get aiUnavailable =>
      'AI is off or has no key. Open Settings > AI to add your Claude, Gemini or Grok key.';

  @override
  String get loginGoogleBlocked =>
      'Google sign-in cannot run inside this phone frame. Open the demo in a new tab to use a real account, or skip below.';

  @override
  String get loginOpenDemo => 'Open demo to sign in';

  @override
  String get loginWithGoogle => 'Sign in with Google';

  @override
  String get loginSkip => 'Resume Demo / Skip Sign-In';

  @override
  String get loginConfirmAge =>
      'By clicking, you confirm you are 18+ and agree to the terms.';

  @override
  String get loginDisclaimer => 'DISCLAIMER';

  @override
  String get loginTerms => 'TERMS & CONDITIONS';

  @override
  String get aiProviderOff => 'AI off';

  @override
  String get aiPhotoUnreadable =>
      'Could not read this photo. Retake it and try again.';

  @override
  String get aiStatusOff => 'AI is off. Photos are saved without recognition.';

  @override
  String aiStatusClaudeReady(String model, String key) {
    return 'Claude $model ready (key $key)';
  }

  @override
  String get aiStatusClaudeNoKey =>
      'Claude selected, no key yet. Scan or paste one.';

  @override
  String aiStatusGeminiReady(String key) {
    return 'Gemini ready (key $key)';
  }

  @override
  String get aiStatusGeminiNoKey => 'Gemini selected, no key yet.';

  @override
  String get aiModelNoteSonnet =>
      'Default. Strong vision, about half the cost of Opus.';

  @override
  String get aiModelNoteOpus =>
      'Best recognition on cluttered bins. Slower, costs more.';

  @override
  String get aiModelNoteHaiku =>
      'Cheapest and fastest. Weaker on cluttered bins.';

  @override
  String get claudeNoKey =>
      'No Claude key on this phone. Open Settings > AI and scan your key.';

  @override
  String get claudeTimeout =>
      'Claude took too long to answer. The photo is saved; try again.';

  @override
  String get claudeOffline =>
      'No connection to Claude. The photo is saved; scan again when online.';

  @override
  String get claudeFailed => 'Claude request failed.';

  @override
  String get claudeNoKeyToTest => 'No key to test.';

  @override
  String get claudeNoConnection => 'No connection to Claude.';

  @override
  String get claudeUnreadable => 'Claude sent an unreadable reply.';

  @override
  String get claudeDeclined =>
      'Claude declined to describe this photo. Add the items by hand or retake the photo.';

  @override
  String get claudeOutOfRoom =>
      'Claude ran out of room before answering. Try fewer photos at once.';

  @override
  String get claudeRejected => 'Claude rejected the request';

  @override
  String claudeRejectedDetail(String detail) {
    return 'Claude rejected the request: $detail';
  }

  @override
  String get claudeKeyRejected =>
      'Claude key was rejected. Scan a fresh key in Settings > AI.';

  @override
  String get claudeModelForbidden =>
      'This key cannot use that model. Pick another model in Settings > AI.';

  @override
  String get claudeModelMissing =>
      'Model not available to this key. Pick another model in Settings > AI.';

  @override
  String get claudeTooLarge =>
      'Photos too large to send. Try fewer photos at once.';

  @override
  String get claudeRateLimit =>
      'Claude rate limit reached. Waiting and retrying...';

  @override
  String get claudeBusy => 'Claude is busy right now. Try again in a minute.';

  @override
  String claudeErrorStatus(int status) {
    return 'Claude error $status';
  }

  @override
  String claudeErrorStatusDetail(int status, String detail) {
    return 'Claude error $status: $detail';
  }

  @override
  String get pairInvalid => 'Pairing file was not a valid key.';

  @override
  String get pairClaude => 'Claude connected from your PC';

  @override
  String get pairGemini => 'Gemini connected from your PC';

  @override
  String sortAlreadyGrouped(String zones) {
    return 'Rack is already grouped by category ($zones).';
  }

  @override
  String sortMergeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count merges',
      one: '1 merge',
    );
    return '$_temp0 + ';
  }

  @override
  String sortSummary(
      String merges, int moves, int before, int after, String zones) {
    String _temp0 = intl.Intl.pluralLogic(
      moves,
      locale: localeName,
      other: '$moves moves',
      one: '1 move',
    );
    return '$merges$_temp0 to group the rack. Neighbours matching: $before% → $after%. Zones: $zones';
  }

  @override
  String get sortEmptyZone => 'Empty';

  @override
  String sortMergeStep(String from, String into, String category) {
    return 'Pour $from into $into ($category), then remove the empty bin';
  }

  @override
  String get sortGatherEmpty =>
      'Gather empty bins together to keep free space in one place';

  @override
  String sortGroup(String category) {
    return 'Group $category bins together';
  }

  @override
  String get sortBothInPlace => 'both land in place';

  @override
  String get sortAlreadyOptimized =>
      'Inventory is already optimized or no clear moves identified.';

  @override
  String get sortSmarterLayout => 'Smarter layout';

  @override
  String get guestAiBlockedHome =>
      'AI needs a key. Open Settings > AI and add your Claude, Gemini or Grok key.';

  @override
  String get guestAiBlockedPublic =>
      'AI needs your own key. Open Settings > AI and add a Claude, Gemini or Grok key.';

  @override
  String get guestTipTitle => 'Guest demo';

  @override
  String get guestTipBody =>
      'You can still explore without signing in. Fill the rack with test totes, then drag them between slots to try moving inventory.';

  @override
  String get authIframeBlocked =>
      'Google sign-in cannot run inside the resume frame. Open the demo in a new tab.';

  @override
  String get authNoIdToken =>
      'Google did not return an ID token. Check the Android SHA fingerprints and Web client ID.';

  @override
  String get authNotConfigured =>
      'Google sign-in is not configured for this host. Use Resume Demo, or open the site in its own tab.';

  @override
  String get authConfigError =>
      'Configuration Error: Verify SHA-1 in Firebase and GOOGLE_WEB_CLIENT_ID in .env.';

  @override
  String authGoogleError(String detail) {
    return 'Google Sign-In Error: $detail';
  }

  @override
  String get projectPickLocation => 'Choose location for project';

  @override
  String get projectPickFolder => 'Select project folder';

  @override
  String get projectPickCsv => 'Select CSV file to import';

  @override
  String get exportShareText => 'Inventory Export';

  @override
  String get historyTitle => 'Move History';

  @override
  String get historySubtitle => 'What happened before this moment?';

  @override
  String get historyEmpty => 'No moves yet.\nDrag totes to see history here.';

  @override
  String get historyBack => 'Back to Inventory';

  @override
  String get historyJustNow => 'Just now';

  @override
  String historyMinutesAgo(int n) {
    return '${n}m ago';
  }

  @override
  String historyHoursAgo(int n) {
    return '${n}h ago';
  }

  @override
  String get toteColorCollapse => 'Collapse';

  @override
  String toteColorBatchCount(int count) {
    return '$count totes';
  }

  @override
  String get toteColorBody => 'Body';

  @override
  String get toteColorAppliesAll => '(applies to all)';

  @override
  String get toteColorLid => 'Lid';

  @override
  String photoErrorCapturing(String error) {
    return 'Error capturing photo: $error';
  }

  @override
  String photoErrorPicking(String error) {
    return 'Error picking photo: $error';
  }

  @override
  String get photoCaptureTitle => 'Capture Tote Photo';

  @override
  String get photoCamera => 'Camera';

  @override
  String get photoGallery => 'Gallery';

  @override
  String get qrScanTitle => 'Scan QR Code';

  @override
  String get qrScannerUnavailable =>
      'Camera scanner is only available on mobile devices.\nFor Windows, please use the manual entry or QR image upload.';

  @override
  String get qrCameraPreview => 'Camera preview';

  @override
  String get qrHowScanned => 'How it looks when scanned:';

  @override
  String get qrContains => 'QR contains:';

  @override
  String get qrCopyJson => 'Copy JSON';

  @override
  String get qrCopied => 'Copied to clipboard';

  @override
  String get qrToteTitle => 'Tote QR Code';

  @override
  String get qrFloor => 'Floor';

  @override
  String qrRowCol(int row, int col) {
    return 'Row $row, Col $col';
  }

  @override
  String get qrPreviewTooltip => 'Camera preview — how QR looks when scanned';

  @override
  String get qrExportPng => 'Export PNG';

  @override
  String qrShareText(String label) {
    return 'Tote $label QR Code';
  }

  @override
  String qrExportError(String error) {
    return 'Export error: $error';
  }

  @override
  String get inputEnterValue => 'Enter value...';

  @override
  String get inputQuantity => 'Quantity';

  @override
  String get inputTapDismiss => 'Tap to dismiss';

  @override
  String get inputCancelCaps => 'CANCEL';

  @override
  String get inputConfirmCaps => 'CONFIRM';

  @override
  String get wheelAddPhotoTooltip => 'Add photo (camera)';

  @override
  String get wheelTitle => 'Tote Film Canister';

  @override
  String wheelReels(int count) {
    return '$count reels';
  }

  @override
  String get wheelAddReel => 'Add Reel';

  @override
  String get invFloor => 'Floor';

  @override
  String invRowCol(String row, String col) {
    return 'Row $row, Col $col';
  }

  @override
  String invFloorCol(String alias) {
    return 'Floor Col $alias';
  }

  @override
  String get canvasMergePrompt =>
      'Choose box to merge with and drag into merge...';

  @override
  String canvasMerged(String from, String to) {
    return 'Merged $from into $to';
  }

  @override
  String canvasMsgFloorCol(String slot) {
    return '📦 FLOOR: Col $slot';
  }

  @override
  String canvasMsgSwap(String a, String b) {
    return '⇄ SWAP: $a ↔ $b';
  }

  @override
  String canvasMsgFloorParkedAt(String name, String slot) {
    return '📦 FLOOR: $name parked at Col $slot';
  }

  @override
  String canvasMsgDocked(String name) {
    return 'DOCKED: $name';
  }

  @override
  String canvasMsgFloorParked(String name) {
    return '📦 FLOOR: $name parked';
  }

  @override
  String get canvasSwapBadge => 'SWAP';

  @override
  String get canvasView3dIso => '3D ISO';

  @override
  String get canvasViewFront2d => 'FRONT 2D';

  @override
  String get canvasFaceQr => 'QR';

  @override
  String get canvasFacePhoto => 'PHOTO';

  @override
  String get canvasFaceHidden => 'HIDDEN';

  @override
  String get canvasFaceText => 'TEXT';

  @override
  String get canvasFaceTote => 'TOTE';

  @override
  String get canvasDatabaseBtn => 'DATABASE';

  @override
  String get canvasSettingsBtn => 'SETTINGS';

  @override
  String get canvasPrevRow => 'Previous row';

  @override
  String get canvasPrevCol => 'Previous col';

  @override
  String get canvasNextCol => 'Next col';

  @override
  String get canvasNextRow => 'Next row';

  @override
  String canvasSelectedForQr(int count) {
    return '$count totes selected for QR/color';
  }

  @override
  String get canvasSelectionCleared => 'Selection cleared';

  @override
  String canvasSlotsSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count slots selected',
      one: '1 slot selected',
    );
    return '$_temp0';
  }

  @override
  String canvasAddAll(int count) {
    return 'Add All ($count)';
  }

  @override
  String get canvasDeselect => 'Deselect';

  @override
  String get canvasPhotoFabTooltip => 'Photo (hold: pick from gallery)';

  @override
  String get canvasQrBookTooltip => 'Export multi-page QR book';

  @override
  String get canvasSelectToteCamera => 'Select a tote first to use the camera';

  @override
  String get canvasGuestWandTitle => 'AI organization wand';

  @override
  String canvasTestDataAdded(int count) {
    return 'Added $count test totes. Drag a tote to another slot to move it.';
  }

  @override
  String get canvasTestDataNone =>
      'No empty slots for test data. Drag existing totes between slots.';

  @override
  String get canvasOrganizerTitle => 'AI ORGANIZER';

  @override
  String get canvasOrganizerSubtitle =>
      'Group bins by what they hold: heavy categories low, empties together, fewest moves';

  @override
  String get canvasPreviewSort => 'PREVIEW SORT';

  @override
  String get canvasPreviewSortDesc =>
      'Group bins by category; watch the next moves with Saturn ring trails';

  @override
  String get canvasSortAllNow => 'SORT ALL NOW';

  @override
  String get canvasSortAllNowDesc =>
      'Apply every move at once (no bins are ever deleted)';

  @override
  String get canvasRereadCategories => 'RE-READ CATEGORIES';

  @override
  String canvasRereadDescAi(String provider) {
    return 'Ask $provider to recategorize every bin, then preview';
  }

  @override
  String get canvasRereadDescOffline =>
      'Recategorize every bin from its item list (offline), then preview';

  @override
  String get canvasExplainLogic => 'EXPLAIN LOGIC';

  @override
  String get canvasExplainLogicDesc => 'Learn how AI decides placement';

  @override
  String canvasRereadingBusy(String provider) {
    return '$provider is re-reading categories...';
  }

  @override
  String get canvasGroupingBusy => 'Grouping bins by category...';

  @override
  String canvasPreviewBatchNote(String summary, int count) {
    return '$summary\nShowing the first $count; run Preview again for the next ones.';
  }

  @override
  String canvasSortFailed(String error) {
    return 'Sort failed: $error';
  }

  @override
  String get canvasMsgRemoved => '🗑️ REMOVED';

  @override
  String get canvasMsgMerged => '🌀 MERGED';

  @override
  String get canvasMsgSwapped => '🔄 SWAP';

  @override
  String get canvasMsgMoved => '📦 MOVED';

  @override
  String get canvasMsgUndone => '↩️ UNDONE';

  @override
  String get canvasHowAiTitle => 'How AI Organizes';

  @override
  String get canvasHowAi1Title => '1. Categories';

  @override
  String get canvasHowAi1 =>
      'Each bin gets one category from its photo read (Claude) or its item list (offline). Saved, so re-sorting is stable.';

  @override
  String get canvasHowAi2Title => '2. Zones';

  @override
  String get canvasHowAi2 =>
      'Each category gets one unbroken run of slots, snaking shelf by shelf from the bottom.';

  @override
  String get canvasHowAi3Title => '3. Heavy low, empties together';

  @override
  String get canvasHowAi3 =>
      'Tools, hardware and garden bins go on lower shelves; empty bins gather at the end as free space.';

  @override
  String get canvasHowAi4Title => '4. Fewest moves';

  @override
  String get canvasHowAi4 =>
      'Bins already in their zone stay put. Moves are swaps or moves into empty slots, best ones first. Nothing is ever deleted.';

  @override
  String get canvasGotItCaps => 'GOT IT';

  @override
  String get canvasMsgDeleted => '🗑️ DELETED';

  @override
  String get canvasMsgUndoShort => '↩️ UNDO';

  @override
  String get canvasMsgToteNotFound => '⚠️ ERROR: Tote not found';

  @override
  String canvasMsgFloorSlot(String slot) {
    return '📦 FLOOR: Slot $slot';
  }

  @override
  String get canvasMsgFloorFull => '⚠️ FLOOR FULL';

  @override
  String get canvasOffSnapTitle => 'OFF-SNAP DROP';

  @override
  String get canvasOffSnapBody =>
      'Tote dropped outside snap zones. Choose action:';

  @override
  String get canvasDeleteCaps => 'DELETE';

  @override
  String get canvasFloorCaps => 'FLOOR';

  @override
  String get canvasAddTagTitle => 'ADD TAG';

  @override
  String get canvasAddTagHint => 'Enter item tag...';

  @override
  String get canvasCancelCaps => 'CANCEL';

  @override
  String get canvasAddCaps => 'ADD';

  @override
  String get canvasSelectTotesCaret => 'Select totes first (^ caret)';

  @override
  String get canvasGeneratingPdf => 'Generating PDF...';

  @override
  String canvasFloorCoords(String x, String z) {
    return 'Floor ($x, $z)';
  }

  @override
  String get canvasNoValidQrExport => 'No valid QR codes to export';

  @override
  String get canvasShareQrBook => 'Digital Twin QR Book';

  @override
  String canvasExportedPages(int count) {
    return 'Exported $count pages';
  }

  @override
  String canvasExportError(String error) {
    return 'Export error: $error';
  }

  @override
  String get canvasSelectToteFirstBang => 'Select a tote first!';

  @override
  String canvasCanisterEmpty(String name) {
    return 'Canister is empty for $name. Snap one!';
  }

  @override
  String get canvasCameraCaps => 'CAMERA';

  @override
  String canvasFrontPhotoUpdated(String name) {
    return 'Front photo updated for $name';
  }

  @override
  String canvasPhotoLimit(int max) {
    return 'This bin already has $max photos. Swipe the photo ring to pick or remove one.';
  }

  @override
  String get canvasContentsLabel => 'Contents';

  @override
  String get canvasVoiceInput => 'Voice input';

  @override
  String get canvasNewItem => 'New Item';

  @override
  String get canvasNameHint => 'Name (e.g. ~5 Bolts)';

  @override
  String get canvasEditTote => 'Edit Tote';

  @override
  String get canvasLabelAlias => 'Label/Alias';

  @override
  String get canvasEmojisHeader => 'EMOJIS (X-Ray Particles)';

  @override
  String get canvasInventoryQuantities => 'INVENTORY QUANTITIES';

  @override
  String get canvasAddItemCaps => 'ADD ITEM';

  @override
  String get canvasVoiceAddItem => 'Voice add item';

  @override
  String get canvasApplyChangesCaps => 'APPLY CHANGES';

  @override
  String canvasToteUpdated(String name) {
    return 'Tote updated: $name';
  }

  @override
  String get canvasPhotoAddedGallery => '📦 Photo added to gallery';

  @override
  String get canvasPhotoSavedOffline =>
      '📦 Photo saved (Offline Mode - AI skipped)';

  @override
  String get canvasSyncError =>
      'Sync Error: Tote not found in DB. Try refreshing.';

  @override
  String canvasPhotoSavedTo(String bin, String note) {
    return 'Photo saved to $bin. $note';
  }

  @override
  String canvasReadingBin(String provider, String bin, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$provider is reading $bin ($_temp0)...';
  }

  @override
  String get canvasAiReadFailed => 'AI read failed; photo saved.';

  @override
  String canvasNothingListed(String notes) {
    return 'Nothing listed: $notes Photo saved.';
  }

  @override
  String get canvasNoRecognise =>
      'Could not recognise items. Photo saved; try an open-lid shot from above.';

  @override
  String canvasCameraError(String message) {
    return 'Camera Error: Workspace preserved. ($message)';
  }

  @override
  String get canvasRetryCaps => 'RETRY';

  @override
  String get canvasSelectToteFirst => 'Select a tote first';

  @override
  String canvasPosition(String location) {
    return 'Position: $location';
  }

  @override
  String get canvasContentsColon => 'Contents:';

  @override
  String get canvasInventoryCaps => 'INVENTORY';

  @override
  String canvasGridSize(int rows, int cols) {
    return '$rows × $cols Grid';
  }

  @override
  String get canvasNoTotesSelected => 'No totes selected';

  @override
  String canvasToteLoc(String name, String location) {
    return '$name: $location';
  }

  @override
  String canvasMoreCount(int count) {
    return ' (+$count more)';
  }

  @override
  String canvasSelectionLocations(String locations, String more) {
    return 'Selection: $locations$more';
  }

  @override
  String canvasTotesCount(int count) {
    return '$count Totes';
  }

  @override
  String get canvasShareQrPng => 'Digital Twin QR Codes (PNG)';

  @override
  String get canvasShareQrJpeg => 'Digital Twin QR Codes (JPEG)';

  @override
  String canvasExportedPng(int count) {
    return 'Exported $count PNG files';
  }

  @override
  String canvasExportedJpeg(int count) {
    return 'Exported $count JPEG files';
  }

  @override
  String get canvasNoValidQr => 'No valid QR codes';

  @override
  String canvasCameraPreviewFor(String name) {
    return 'Camera preview — $name';
  }

  @override
  String get canvasFlipbookTitle => 'QR Flipbook';

  @override
  String canvasPageOf(int page, int total) {
    return '$page of $total — Multi-select';
  }

  @override
  String get consoleTitle => 'SYSTEM CONSOLE';

  @override
  String get consoleDebugOn => 'DEBUG MODE ACTIVATED - Showing system logs';

  @override
  String get consoleLogsCleared => 'LOGS CLEARED';

  @override
  String get consoleHelpText => 'Available commands: debug, clear, help';

  @override
  String get consoleInvalid =>
      'INVALID COMMAND: Only \'debug\' commands accepted';

  @override
  String get consoleCopyTooltip => 'Copy logs to clipboard';

  @override
  String get consoleCopied => 'Console logs copied to clipboard';

  @override
  String get consoleClearTooltip => 'Clear logs';

  @override
  String get consoleHint => 'Enter command (debug, clear, help)...';

  @override
  String get consoleNoLogs => 'NO SYSTEM LOGS RECORDED';

  @override
  String get profileTitle => 'PROFILE & PLAN';

  @override
  String get profileUser => 'USER: EXPLORER_01';

  @override
  String get profileFreeBadge => 'FREE TIER - TRIAL BADGE';

  @override
  String get profileProBadge => 'PRO MODE - UNLIMITED PHOTONS';

  @override
  String get profileReturn => 'RETURN TO BASE';

  @override
  String get exportTitle => 'SMART EXPORT';

  @override
  String get exportOptions => 'EXPORT OPTIONS';

  @override
  String get exportProjectFolder => 'Current Project Folder';

  @override
  String exportProjectFolderSub(String project) {
    return 'Save CSV + JSON to $project/data';
  }

  @override
  String get exportExternal => 'External Storage / Share';

  @override
  String get exportExternalSub => 'Choose location or share via Email/WhatsApp';

  @override
  String get exportNoProject => 'No active project';

  @override
  String get exportDone => 'Exported to project folder!';

  @override
  String exportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String get guestTipMoreBody =>
      'Photo search and the AI organization wand run on your own AI key. Add a Claude, Gemini or Grok key in Settings > AI. Please contact support for more feature requests.';

  @override
  String get guestTipDismiss => 'Dismiss';

  @override
  String guestTipContact(String email) {
    return 'Contact support: $email';
  }

  @override
  String get guestTipFill => 'Fill test data';

  @override
  String get guestTipLess => 'Less';

  @override
  String get guestTipMore => 'More';

  @override
  String get guestTipBulb => 'Guest demo tip — tap to activate';

  @override
  String get guestTipTap => 'Tap';

  @override
  String get tutorialSubscriptTitle => 'SUBSCRIPT NOTATION';

  @override
  String get tutorialProTipsTitle => 'PRO TIPS & TRICKS';

  @override
  String get tutorialNotationA1 =>
      'Letter = column, number = row (or vice versa per settings)';

  @override
  String get tutorialNotationA34 => 'Slot A, contains Boxes 3 AND 4 (merged)';

  @override
  String get tutorialVisualIndicators => 'VISUAL INDICATORS:';

  @override
  String get tutorialOrangeDot =>
      'Orange dot = Contents changed (moved). Glowing subtly in corner.';

  @override
  String get tutorialCyanDot =>
      'Bluish-cyan dot = Combined/merged totes (multiple boxes in slot).';

  @override
  String get tutorialTipApproxTitle => 'APPROXIMATIONS (~)';

  @override
  String get tutorialTipApproxBody =>
      'Use the yellow ~ button to toggle exact vs approximate quantities. Or say \'about 5\' when using voice input.';

  @override
  String get tutorialTipVoiceTitle => 'VOICE INPUT';

  @override
  String get tutorialTipVoiceBody =>
      'Mic next to description and quantity: speak to fill fields. Pro mode: vocal quantities for multi-item inventory.';

  @override
  String get tutorialTipQrTitle => 'QR EXPORT';

  @override
  String get tutorialTipQrBody =>
      'Generate QR per tote in Database. Toggle fields in Settings > QR Code Export. Use ^/v carets above eye to select all for QR.';

  @override
  String get tutorialTipPanTitle => 'PAN TO SELECTED';

  @override
  String get tutorialTipPanBody =>
      'In Database mode, use the target icon to snap the camera to your last selected box.';

  @override
  String get tutorialTipSelectTitle => 'SELECT TOTE MODE';

  @override
  String get tutorialTipSelectBody =>
      'Use this mode to quickly tap any box from a wide view to jump straight to its database entry.';

  @override
  String get tutorialTipAiTitle => 'AI ORGANIZER';

  @override
  String get tutorialTipAiBody =>
      'The magic wand analyzes your contents and suggests a physical movement plan to group similar items.';

  @override
  String get tutorialNext => 'NEXT';

  @override
  String get tutorialBack => 'BACK';

  @override
  String get tutorialGotIt => 'GOT IT';

  @override
  String get tutorialFinish => 'FINISH';

  @override
  String get reviewTitle => 'Enjoying Digital Twin?';

  @override
  String get reviewSubtitle => 'Your feedback helps us improve!';

  @override
  String get reviewHint => 'How can we improve?';

  @override
  String get reviewLater => 'LATER';

  @override
  String get reviewSubmit => 'SUBMIT';

  @override
  String get reviewRateNow => 'RATE NOW';

  @override
  String get reviewRating1 => '😔 We can do better';

  @override
  String get reviewRating2 => '🤔 Room for improvement';

  @override
  String get reviewRating3 => '😊 It\'s okay';

  @override
  String get reviewRating4 => '😃 Great app!';

  @override
  String get reviewRating5 => '🤩 Absolutely love it!';

  @override
  String get reviewThanksHigh => 'Thank you for being part of the future!';

  @override
  String get reviewThanksLow => 'We value your input. Let\'s make it better.';

  @override
  String get voiceTitle => 'VOCAL QUANTITIES';

  @override
  String voiceListening(int seconds) {
    return 'Listening... $seconds s';
  }

  @override
  String get voiceParsing => 'Parsing...';

  @override
  String get voiceSpeakPrompt => 'Speak your inventory';

  @override
  String get voiceLimit => 'Keep it brief; limit reached';

  @override
  String get voiceEditHint => 'Edit quantities, then tap Done:';

  @override
  String get voiceCancel => 'CANCEL';

  @override
  String get voiceParse => 'PARSE';

  @override
  String get voiceBack => 'BACK';

  @override
  String get voiceDone => 'DONE';

  @override
  String get aiPanelBadCode =>
      'That is not a Claude (sk-ant-...), Gemini (AIza...) or Grok (xai-...) key.';

  @override
  String get aiPanelClaudeSaved => 'Claude key saved in the phone keystore.';

  @override
  String get aiPanelGeminiSaved => 'Gemini key saved.';

  @override
  String get aiPanelPasteTitle => 'Paste API key';

  @override
  String get aiPanelCancel => 'CANCEL';

  @override
  String get aiPanelSave => 'SAVE';

  @override
  String get aiPanelNoKey => 'No key yet.';

  @override
  String aiPanelConnected(String name) {
    return 'Connected: $name';
  }

  @override
  String aiPanelSignedInAs(String who) {
    return 'Signed in as $who';
  }

  @override
  String get aiPanelHeader => 'AI CONNECTION';

  @override
  String get aiPanelOff => 'Off';

  @override
  String get aiPanelModel => 'Model';

  @override
  String get aiPanelScanKey => 'SCAN KEY QR';

  @override
  String get aiPanelPasteKey => 'PASTE KEY';

  @override
  String get aiPanelTest => 'TEST';

  @override
  String get aiPanelForgetKey => 'FORGET KEY';

  @override
  String get aiPanelKeyRemoved => 'Key removed from this phone.';

  @override
  String get aiPanelFastest =>
      'Your key stays in this device\'s secure storage, never in projects or backups. Usage is billed to your own account with that provider.';

  @override
  String get aiPanelAccount => 'ACCOUNT';

  @override
  String get aiPanelGuest =>
      'Using as guest. Everything stays on this phone and works offline.';

  @override
  String get aiPanelGoogle => 'SIGN IN WITH GOOGLE (OPTIONAL)';

  @override
  String get aiPanelSignedIn => 'Signed in';

  @override
  String get aiPanelSignOut => 'SIGN OUT';

  @override
  String get aiPanelScanTitle => 'Scan key QR';

  @override
  String get aiPanelScanHint =>
      'Point the camera at a QR code that holds your key.';

  @override
  String get aiPanelStatusOff =>
      'AI is off. Photos are saved without recognition.';

  @override
  String aiPanelStatusClaudeReady(String model, String key) {
    return 'Claude $model ready (key $key)';
  }

  @override
  String get aiPanelStatusClaudeNoKey =>
      'Claude selected, no key yet. Scan or paste one.';

  @override
  String aiPanelStatusGeminiReady(String key) {
    return 'Gemini ready (key $key)';
  }

  @override
  String get aiPanelStatusGeminiNoKey => 'Gemini selected, no key yet.';

  @override
  String get aiPanelNoteSonnet =>
      'Default. Strong vision, about half the cost of Opus.';

  @override
  String get aiPanelNoteOpus =>
      'Best recognition on cluttered bins. Slower, costs more.';

  @override
  String get aiPanelNoteHaiku =>
      'Cheapest and fastest. Weaker on cluttered bins.';

  @override
  String get firstRunStep0Title => 'Add inventory';

  @override
  String get firstRunStep0Desc =>
      'Tap an empty shelf slot to create a tote. Drag totes to move them.';

  @override
  String get firstRunStep1Title => 'Film canister';

  @override
  String get firstRunStep1Desc =>
      'Select a tote first. The film canister appears when a tote is selected—add multiple photos per tote.';

  @override
  String get firstRunStep2Title => 'Camera';

  @override
  String get firstRunStep2Desc =>
      'Select a tote first, then use the camera button to photograph contents. AI can analyze items.';

  @override
  String get firstRunStep3Title => 'Database';

  @override
  String get firstRunStep3Desc =>
      'Open the database to edit descriptions, quantities, and manage all totes. Swipe down to hide, or drag the top grip to resize. Go ahead and try it out!';

  @override
  String get firstRunStep4Title => 'AI Organizer';

  @override
  String get firstRunStep4Desc =>
      'The magic wand suggests how to reorganize inventory for better grouping.';

  @override
  String get firstRunHeader => 'FEATURE WALKTHROUGH';

  @override
  String firstRunStepOf(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get firstRunSeeHelp => 'See Help in Settings for more tips.';

  @override
  String get firstRunDontShow => 'Don\'t show this again';

  @override
  String get firstRunHelp => 'HELP';

  @override
  String get firstRunSkip => 'SKIP';

  @override
  String get firstRunFinish => 'FINISH TUTORIAL';

  @override
  String get firstRunNext => 'NEXT';

  @override
  String get firstRunGotIt => 'GOT IT';

  @override
  String get sheetVoiceUnavailable =>
      'Voice search not available on this device';

  @override
  String get sheetWandTitle => 'AI organization wand';

  @override
  String get sheetNothingToOrganize =>
      'No items to organize! Add contents to totes first.';

  @override
  String sheetAiError(String error) {
    return 'AI Error: $error';
  }

  @override
  String get sheetPlanTitle => 'AI Organization Plan';

  @override
  String get sheetPlanEmpty => 'No organization steps identified.';

  @override
  String get sheetPoweredByGemini => 'Powered by Google Gemini';

  @override
  String get sheetClose => 'CLOSE';

  @override
  String get sheetBatchColorTitle => 'Batch Color: Apply to all totes';

  @override
  String get sheetBody => 'Body';

  @override
  String get sheetLid => 'Lid';

  @override
  String sheetApplyAll(int count) {
    return 'Apply to all $count totes';
  }

  @override
  String get sheetDatabaseTitle => 'WAREHOUSE DATABASE';

  @override
  String get sheetPanLast => 'Pan to Last Selected';

  @override
  String get sheetSelectMode => 'Select Tote Mode';

  @override
  String get sheetCollapseAll => 'Collapse All';

  @override
  String get sheetExpandAll => 'Expand All';

  @override
  String get sheetHideFloor => 'Hide Floor Totes';

  @override
  String get sheetShowFloor => 'Show Floor Totes';

  @override
  String get sheetAddSmart => 'Add New Smart Tote';

  @override
  String get sheetMagicWand => 'Magic Wand: AI Organizer';

  @override
  String get sheetBatchColorTip => 'Batch Color: Apply to all totes';

  @override
  String get sheetSearchHint => 'Search items or tote ID...';

  @override
  String get sheetVoiceSearch => 'Voice search';

  @override
  String sheetToteName(String name) {
    return 'TOTE $name';
  }

  @override
  String get sheetContentsPending => 'CONTENTS PENDING';

  @override
  String get sheetLabel => 'LABEL: ';

  @override
  String get sheetPhoto => 'Photo';

  @override
  String get sheetQr => 'QR';

  @override
  String get sheetColor => 'Color';

  @override
  String get sheetStyle => 'STYLE: ';

  @override
  String get sheetXray => 'X-RAY';

  @override
  String get sheetDetailedDesc => 'DETAILED DESCRIPTION';

  @override
  String get sheetTapAddDesc => '(Tap to add description)';

  @override
  String get sheetQuantities => 'INVENTORY QUANTITIES';

  @override
  String get sheetNoItems => 'No items added yet';

  @override
  String get sheetVoiceQuantityTip => 'Voice quantity';

  @override
  String get sheetAddNewItem => 'ADD NEW ITEM';

  @override
  String get sheetVoiceAddItem => 'Voice add item';

  @override
  String get sheetGenerateQr => 'Generate new QR code';

  @override
  String get sheetEditDescTitle => 'EDIT DESCRIPTION';

  @override
  String get sheetDescHint => 'Enter detailed description...';

  @override
  String get sheetVoiceInput => 'Voice input';

  @override
  String get sheetCancel => 'CANCEL';

  @override
  String get sheetSave => 'SAVE';

  @override
  String get sheetAddItemTitle => 'ADD ITEM';

  @override
  String get sheetItemHint => 'Item name (e.g. T-Shirts or ~5 Bolts)';

  @override
  String get sheetAdd => 'ADD';

  @override
  String sheetQtyHint(String item) {
    return 'Enter quantity for $item';
  }

  @override
  String sheetVoiceQtyTitle(String item) {
    return 'Voice quantity for $item';
  }

  @override
  String get sheetListening => 'Listening...';

  @override
  String get sheetTapMic => 'Tap mic to speak';

  @override
  String get sheetListen => 'LISTEN';

  @override
  String get sheetVocalButton => 'Add vocal quantities (experimental)';

  @override
  String get sheetLess => 'Less';

  @override
  String get sheetMore => 'More';

  @override
  String get sheetVocalHelp =>
      'Speak your inventory in one go. Example: \"I have about 5 screws, exactly 2 hammers, and roughly 10 nails\". AI parses and adds items.';

  @override
  String get organizerHeavyLow => 'Heavy: better low';

  @override
  String get organizerLightHigh => 'Light: better higher';

  @override
  String get organizerReleaseDock => 'Release to dock here';

  @override
  String get organizerDragAnySlot => 'Drag it onto any slot';

  @override
  String organizerGrabOrAi(int seconds) {
    return 'Grab it to place, or AI places it in ${seconds}s';
  }

  @override
  String get organizerDocking => 'Docking...';

  @override
  String get organizerMerging => 'Merging...';

  @override
  String get organizerExecuting => 'Executing...';

  @override
  String get organizerPreviewMode => 'Preview Mode';

  @override
  String get organizerTitle => 'AI ORGANIZER';

  @override
  String get organizerRemove => 'REMOVE';

  @override
  String get organizerActionSwap => 'SWAP';

  @override
  String get organizerActionMove => 'MOVE';

  @override
  String get organizerActionMerge => 'MERGE';

  @override
  String get organizerActionRemove => 'REMOVE';

  @override
  String get organizerUndo => 'UNDO';

  @override
  String get organizerLetAiPlace => 'LET AI PLACE';

  @override
  String get organizerDockingBtn => 'DOCKING';

  @override
  String get organizerPlaceNow => 'PLACE NOW';

  @override
  String get organizerApply => 'APPLY';

  @override
  String get organizerDone => 'DONE';

  @override
  String get organizerNext => 'NEXT';

  @override
  String get organizerSkip => 'SKIP';

  @override
  String get organizerExit => 'EXIT';

  @override
  String get organizerAllApplied =>
      'All recommended changes\nhave been applied.';

  @override
  String get organizerComplete => 'Organization Complete';

  @override
  String organizerCounts(int applied, int skipped) {
    return 'Applied: $applied  •  Skipped: $skipped';
  }

  @override
  String get organizerClose => 'CLOSE';

  @override
  String get projectTitle => 'PROJECT MANAGER';

  @override
  String get projectUnsaved => 'UNSAVED';

  @override
  String get projectProcessing => 'Processing...';

  @override
  String get projectActions => 'ACTIONS';

  @override
  String get projectData => 'PROJECT DATA';

  @override
  String get projectRecent => 'RECENT PROJECTS';

  @override
  String projectPathCopied(String path) {
    return 'Path copied: $path';
  }

  @override
  String get projectCopyPath => 'Copy path';

  @override
  String get projectOpenFolder => 'Open in file manager';

  @override
  String get projectMetaCreated => 'Created';

  @override
  String get projectMetaModified => 'Last Modified';

  @override
  String get projectMetaTotes => 'Totes';

  @override
  String get projectMetaDescription => 'Description';

  @override
  String get projectSaved => 'Project saved successfully';

  @override
  String get projectSaveFailed => 'Failed to save project';

  @override
  String get projectSaveBtn => 'SAVE PROJECT';

  @override
  String get projectNewBtn => 'NEW PROJECT';

  @override
  String get projectOpenBtn => 'OPEN PROJECT';

  @override
  String get projectImportBtn => 'IMPORT CSV';

  @override
  String get projectCloseBtn => 'CLOSE PROJECT';

  @override
  String get projectNoFiles => 'No data files yet';

  @override
  String get projectImportHint => 'Import a CSV to get started';

  @override
  String get projectNoRecent => 'No recent projects';

  @override
  String get projectOpenChip => 'OPEN';

  @override
  String get projectNewTitle => 'New Project';

  @override
  String get projectNameLabel => 'Project Name';

  @override
  String get projectCancel => 'CANCEL';

  @override
  String get projectCreate => 'CREATE';

  @override
  String get projectEnterName => 'Please enter a project name';

  @override
  String projectCreated(String name) {
    return 'Project \"$name\" created successfully';
  }

  @override
  String get projectCreateFailed => 'Failed to create project';

  @override
  String projectOpened(String name) {
    return 'Project \"$name\" opened';
  }

  @override
  String get projectOpenCancelled => 'Failed to open project or cancelled';

  @override
  String get projectOpenFailed => 'Failed to open project';

  @override
  String projectCsvImported(String file) {
    return 'CSV imported: $file';
  }

  @override
  String get projectImportFailed => 'Import cancelled or failed';

  @override
  String get projectUnsavedTitle => 'Unsaved Changes';

  @override
  String get projectUnsavedBody => 'Save changes before closing?';

  @override
  String get projectDiscard => 'DISCARD';

  @override
  String get projectSave => 'SAVE';

  @override
  String get projectClosed => 'Project closed';

  @override
  String projectRows(int count) {
    return '$count rows';
  }

  @override
  String get projectNoData => 'No data';

  @override
  String get settingsTitle => 'SETTINGS';

  @override
  String get settingsTitlePro => 'PRO SETTINGS';

  @override
  String get settingsGuestBanner => 'GUEST MODE: Sync Disabled';

  @override
  String get settingsOperatorProfile => 'OPERATOR PROFILE';

  @override
  String get settingsGuestOperator => 'GUEST OPERATOR';

  @override
  String get settingsOfflineMode => 'Offline Mode / Limited Sync';

  @override
  String get settingsSignOut => 'Sign out';

  @override
  String get settingsProModeHeader => 'PRO MODE';

  @override
  String get settingsProModeTitle => 'Pro Mode (AI Features)';

  @override
  String get settingsProModeSub => 'Disable to save API calls (Offline Mode)';

  @override
  String get settingsProOn => 'Pro Mode ON: AI features enabled';

  @override
  String get settingsProOff => 'Pro Mode OFF: Offline mode (AI skipped)';

  @override
  String get settingsFacilityGrid => 'FACILITY GRID';

  @override
  String get settingsRows => 'Rows';

  @override
  String get settingsCols => 'Cols';

  @override
  String get settingsApplyGrid => 'APPLY GRID RESIZE';

  @override
  String get settingsSlotLabels => 'SLOT LABELS (A1, B2...)';

  @override
  String get settingsLettersOn => 'Letters on';

  @override
  String get settingsLettersColumns => 'Columns (A,B,C left→right)';

  @override
  String get settingsLettersRows => 'Rows (A,B,C bottom→top)';

  @override
  String get settingsColumnsCaps => 'COLUMNS';

  @override
  String get settingsRowsCaps => 'ROWS';

  @override
  String get settingsStartAt => 'Start at';

  @override
  String get settingsStartBase => 'Base (bottom = 1/A)';

  @override
  String get settingsStartTop => 'Top (top = 1/A)';

  @override
  String get settingsBaseBottom => 'BASE (BOTTOM)';

  @override
  String get settingsTopCaps => 'TOP';

  @override
  String get settingsColorThemeHeader => 'COLOR THEME (UI)';

  @override
  String get settingsColorTheme => 'Color Theme';

  @override
  String get settingsThemeNeon => 'NEON';

  @override
  String get settingsThemeCyan => 'CYAN';

  @override
  String get settingsThemeXenon => 'XENON';

  @override
  String get settingsThemeAmber => 'AMBER';

  @override
  String get settingsThemeMagenta => 'MAGENTA';

  @override
  String get settingsThemeMinimalist => 'MINIMALIST';

  @override
  String get settingsThemeTrust => 'TRUST';

  @override
  String get settingsMaterialHeader => 'MATERIAL SYSTEM (3D)';

  @override
  String get settingsRackMaterial => 'Rack Material';

  @override
  String get settingsMaterialMetalSub => 'METAL (Steel Frame)';

  @override
  String get settingsMaterialWoodSub => 'WOOD (Natural Frame)';

  @override
  String get settingsMaterialPlasticSub => 'PLASTIC (Tubular)';

  @override
  String get settingsMetal => 'METAL';

  @override
  String get settingsWood => 'WOOD';

  @override
  String get settingsPlastic => 'PLASTIC';

  @override
  String get settingsVisualHeader => 'VISUAL CONFIGURATION';

  @override
  String get settingsAutoPan => 'Auto-Pan Camera';

  @override
  String get settingsAutoPanSub => 'Camera follows Next/Prev selection';

  @override
  String get settingsEmojis => 'Interactive Emojis';

  @override
  String get settingsEmojisSub =>
      'Juiced physics: bouncy hops, frictionless slide';

  @override
  String get settingsResetEmoji => 'Reset Emoji Physics';

  @override
  String get settingsResetEmojiSub =>
      'Drop all emojis back to starting positions';

  @override
  String get settingsEmojiReset => 'Physics reset - emojis will drop!';

  @override
  String get settingsSoundFx => 'Sound Effects';

  @override
  String get settingsSoundFxSub => 'Satisfying \'snack\' sound on actions';

  @override
  String get settingsVibration => 'Action Vibrations';

  @override
  String get settingsVibrationSub =>
      'Tactile feedback on selection and movement';

  @override
  String get settingsFloorTexture => 'Floor Texture';

  @override
  String settingsFloorCurrent(String texture) {
    return 'Current: $texture';
  }

  @override
  String get settingsFloorVoid => 'VOID';

  @override
  String get settingsFloorConcrete => 'CONCRETE';

  @override
  String get settingsFloorVinyl => 'VINYL';

  @override
  String get settingsFloorBlackVoid => 'BLACK VOID';

  @override
  String get settingsFloorVinylLight => 'VINYL (LIGHT)';

  @override
  String get settingsToteShape => 'Tote Shape';

  @override
  String get settingsToteShapeSub =>
      'Box = solid wall, Trapezoid = nesting bins';

  @override
  String get settingsStyleApplied => 'Style applied to all totes';

  @override
  String get settingsShapeBox => 'SOLID BOX';

  @override
  String get settingsShapeTrapezoid => 'TRAPEZOID BIN';

  @override
  String get settingsBodyColor => 'Default Body Color';

  @override
  String get settingsAppliedNew => 'Applied to new totes';

  @override
  String get settingsLidColor => 'Default Lid Color';

  @override
  String get settingsApplyStyleAll => 'APPLY STYLE TO ALL TOTES';

  @override
  String get settingsStyleAppliedBang => 'Style applied to all totes!';

  @override
  String get settingsQrHeader => 'QR CODE EXPORT';

  @override
  String get settingsQrAutoUpdate => 'Auto Update QR Locations on tote move';

  @override
  String get settingsQrAutoUpdateSub =>
      'When on, QR position (row/col/orphan) updates to landing spot when totes move';

  @override
  String get settingsQrColorSub => 'Body/lid colors';

  @override
  String get settingsQrQuantity => 'Quantity of items';

  @override
  String get settingsQrQuantitySub => 'Item counts';

  @override
  String get settingsQrItems => 'Items';

  @override
  String get settingsQrItemsSub => 'Item names';

  @override
  String get settingsQrDescription => 'Description';

  @override
  String get settingsQrDescriptionSub => 'Contents text';

  @override
  String get settingsQrPosition => 'Position on rack';

  @override
  String get settingsQrPositionSub => 'Row/col';

  @override
  String get settingsQrWorld => 'World coordinates';

  @override
  String get settingsQrWorldSub => 'orphanX/orphanZ (off by default)';

  @override
  String get settingsQrPhotoPath =>
      'Link to front photo filepath (EXPERIMENTAL)';

  @override
  String get settingsQrPhotoPathSub =>
      'Saved project filepath will show on QR scan; cloud QR photo links coming soon';

  @override
  String get settingsExportAllQr => 'EXPORT ALL QR CODES';

  @override
  String get settingsExportQrBook => 'EXPORT MULTI-PAGE QR BOOK';

  @override
  String get settingsPrintQr => 'PRINT QR CODES';

  @override
  String get settingsProjectMgmt => 'PROJECT MANAGEMENT';

  @override
  String get settingsDataHeader => 'DATA & LOGISTICS';

  @override
  String get settingsSmartExport => 'SMART EXPORT (CSV + JSON)';

  @override
  String get settingsOpenConsole => 'OPEN SYSTEM CONSOLE';

  @override
  String get settingsTryTestData => 'TRY WITH TEST DATA (TEST RACK)';

  @override
  String get settingsDanger => 'DANGER ZONE';

  @override
  String get settingsResetWarn => 'Resetting facility will erase all metadata.';

  @override
  String get settingsResetLayout => 'RESET FACILITY LAYOUT';

  @override
  String get settingsHelpAbout => 'HELP & ABOUT';

  @override
  String get settingsNomenclature => 'Nomenclature';

  @override
  String get settingsNomenclatureSub =>
      'Learn the subscript/superscript slot labels (Letterₙᵐ)';

  @override
  String get settingsReplayTour => 'Show feature walkthrough again';

  @override
  String get settingsReplayTourSub => 'Replay the first-run tutorial';

  @override
  String get settingsReplayTourSnack =>
      'Feature walkthrough will show when you return.';

  @override
  String get settingsHelp => 'Help';

  @override
  String get settingsHelpSub => 'Quick reference guide';

  @override
  String get settingsAbout => 'About';

  @override
  String get settingsAboutSub => 'Release • Version 1.0.5';

  @override
  String get settingsRelease => 'RELEASE';

  @override
  String get settingsAppName => 'Digital Twin Inventory';

  @override
  String get settingsCopyright => '© 2026 All Rights Reserved';

  @override
  String get settingsQuickHelp => 'QUICK HELP';

  @override
  String get settingsHelpNavTitle => 'NAVIGATION';

  @override
  String get settingsHelpNavBody =>
      '• Tap tote to select\n• Drag to move totes\n• Pinch to zoom\n• Two-finger pan to scroll';

  @override
  String get settingsHelpCamTitle => 'CAMERA CONTROLS';

  @override
  String get settingsHelpCamBody =>
      '• Use ◀ ▶ ▲ ▼ arrows to browse totes\n• Select-all (above eye): tap = select all, long-press = deselect\n• History icon: deep log of tote moves\n• Eye icon toggles labels';

  @override
  String get settingsHelpVoiceTitle => 'VOICE & QR';

  @override
  String get settingsHelpVoiceBody =>
      '• Mic next to description/quantity for voice input\n• Yellow ~ button toggles exact vs approximate\n• Generate QR per tote in Database; Export all in Settings';

  @override
  String get settingsHelpAiTitle => 'AI FEATURES';

  @override
  String get settingsHelpAiBody =>
      '• Select a tote first, then Camera button scans contents\n• Magic wand generates organization plan\n• X-Ray mode shows item emojis';

  @override
  String get settingsHelpOrgTitle => 'AI ORGANIZATION (EXPERIMENTAL)';

  @override
  String get settingsHelpOrgBody =>
      'The Gemini AI organization feature is experimental and under development. Results may vary. We recommend populating totes with test data first to verify behavior.';

  @override
  String get settingsHelpColorTitle => 'COLOR & APPEARANCE';

  @override
  String get settingsHelpColorBody =>
      '• In Settings → Color Theme, switch between NEON, CYAN, XENON, AMBER, MAGENTA, MINIMALIST, and TRUST to change the UI glow.\n• Material System (WOOD / METAL / PLASTIC) only changes the rack look in 3D, not the UI colors.\n• Default Body/Lid Color controls the palette new totes start with; use “Apply style to all totes” to push it across the rack.';

  @override
  String get settingsHelpStartTitle => 'GETTING STARTED';

  @override
  String get settingsHelpStartBody =>
      'Use \'Open Test Rack\' in Settings to try the AI organizer, merges and swap animations on fake bins. Your real rack is not changed.';

  @override
  String get settingsClose => 'CLOSE';

  @override
  String get settingsNoRackTotes => 'No rack totes to export';

  @override
  String get settingsExportAllTitle => 'EXPORT ALL QR CODES';

  @override
  String settingsExportAllBody(int count) {
    return '$count totes. Individual files (one per tote), not PDF. Share to folder or email.';
  }

  @override
  String get settingsCancel => 'CANCEL';

  @override
  String get settingsExportBtn => 'EXPORT';

  @override
  String get settingsExportReady => 'Export ready';

  @override
  String settingsExportError(String error) {
    return 'Export error: $error';
  }

  @override
  String get settingsGeneratingPdf => 'Generating PDF...';

  @override
  String get settingsNoValidQr => 'No valid QR codes';

  @override
  String settingsExportedPages(int count) {
    return 'Exported $count pages';
  }

  @override
  String settingsFloorLabel(String x, String z) {
    return 'Floor ($x, $z)';
  }

  @override
  String get settingsPrintTitle => 'PRINT QR CODES';

  @override
  String get settingsPrintSizes =>
      'Label sizes: 1×1\", 2×2\", Avery 5160 (30/sheet), Other (custom)';

  @override
  String get settingsPrintHint =>
      'Export as JPEG/PNG first, then print from your device.';

  @override
  String get settingsAboutSystem =>
      '3D Inventory Management System\nPowered by Google Gemini AI';

  @override
  String get settingsAboutCopyright =>
      '© 2026 Digital Twin Inventory\nAll Rights Reserved';

  @override
  String get settingsVersion => 'Version 1.0.5';

  @override
  String get settingsGridResized => 'Grid resized successfully!';

  @override
  String get settingsDataLoss => 'DATA LOSS WARNING';

  @override
  String settingsShrinkWarn(int count) {
    return 'Shrinking the grid will permanently DELETE $count tote(s) that no longer fit.';
  }

  @override
  String get settingsExportBefore =>
      'Would you like to export your data before proceeding?';

  @override
  String get settingsCannotUndo => 'This action cannot be undone.';

  @override
  String get settingsBackupSaved => 'Backup saved to project folder!';

  @override
  String get settingsExportBackup => 'EXPORT BACKUP';

  @override
  String get settingsDeleteResize => 'DELETE & RESIZE';

  @override
  String settingsGridResizedDeleted(int count) {
    return 'Grid resized. $count tote(s) deleted.';
  }

  @override
  String settingsTestRefilled(int count) {
    return 'Test Rack refilled: $count fake bins.';
  }

  @override
  String settingsTestOpen(int count) {
    return 'Test Rack open: $count fake bins. Your rack is saved and untouched.';
  }

  @override
  String get settingsTestFail => 'Could not open the Test Rack.';

  @override
  String get settingsMyRack => 'MY RACK';

  @override
  String get settingsRefillTest => 'REFILL TEST RACK';

  @override
  String get settingsOpenTest => 'OPEN TEST RACK (FAKE DATA)';

  @override
  String get settingsBackToMine => 'BACK TO MY RACK';

  @override
  String get settingsBackOnRack => 'Back on your rack.';

  @override
  String get settingsRackReopenFail => 'Could not reopen your rack.';

  @override
  String get settingsInTest =>
      'You are in the Test Rack. Nothing here touches your real bins.';

  @override
  String get settingsTestBlurb =>
      'Fake bins in a separate project, with pairs PREVIEW SORT can merge.';

  @override
  String get settingsNoProjectOpen => 'No Project Open';

  @override
  String get settingsOrganizeFolders => 'Organize data with folders';

  @override
  String get settingsCreateOrOpen => 'Create or open a project to manage files';

  @override
  String get settingsOpenManager => 'OPEN PROJECT MANAGER';

  @override
  String get settingsQrColor => 'Color';

  @override
  String aiStatusGrokReady(String key) {
    return 'Grok ready (key $key)';
  }

  @override
  String get aiStatusGrokNoKey =>
      'Grok selected, no key yet. Scan or paste one.';

  @override
  String aiPanelStatusGrokReady(String key) {
    return 'Grok ready (key $key)';
  }

  @override
  String get aiPanelStatusGrokNoKey =>
      'Grok selected, no key yet. Scan or paste one.';

  @override
  String get aiPanelGrokSaved => 'Grok key saved in the phone keystore.';

  @override
  String get aiPanelWebNote =>
      'AI keys are added in the Android app. This web demo does not keep keys.';

  @override
  String get pairGrok => 'Grok connected from your PC';

  @override
  String get grokNoKey =>
      'No Grok key on this phone. Open Settings > AI and add your key.';

  @override
  String get grokTimeout =>
      'Grok took too long to answer. The photo is saved; try again.';

  @override
  String get grokOffline =>
      'No connection to Grok. The photo is saved; scan again when online.';

  @override
  String get grokUnreadable => 'Grok sent an unreadable reply.';

  @override
  String get grokDeclined =>
      'Grok declined to describe this photo. Add the items by hand or retake the photo.';

  @override
  String get grokOutOfRoom =>
      'Grok ran out of room before answering. Try fewer photos at once.';

  @override
  String get grokKeyRejected =>
      'Grok key was rejected. Add a fresh key in Settings > AI.';

  @override
  String get grokRateLimit =>
      'Grok rate limit reached. Waiting and retrying...';

  @override
  String get grokBusy => 'Grok is busy right now. Try again in a minute.';

  @override
  String grokError(int status) {
    return 'Grok error $status';
  }

  @override
  String grokErrorDetail(int status, String detail) {
    return 'Grok error $status: $detail';
  }
}
