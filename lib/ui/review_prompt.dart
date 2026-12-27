import 'package:flutter/foundation.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/env_config.dart';
import 'app_palette.dart';
import 'fox_mascot.dart';
import 'phone_sheet.dart';

/// Android application ID used for the Play Store listing.
const String arsiranAndroidPackageId = 'com.kodebineri.arsiran.draw';

/// Public Play Store listing URL for Arsiran Draw.
const String arsiranPlayStoreUrl =
    'https://play.google.com/store/apps/details?id=$arsiranAndroidPackageId';

/// Result of the one-time post-first-export rating prompt.
enum ReviewPromptAction { rate, notNow, dismissed }

typedef ReviewUrlLauncher = Future<bool> Function(Uri uri);

/// Candidate store URLs for the rating prompt in preference order.
///
/// Android uses the Play Store app's `market://` details link first and falls
/// back to the HTTPS listing. iOS uses the numeric App Store ID configured in
/// `.env` as `APP_STORE_ID` and opens the write-review page when present.
List<Uri> storeReviewUris({
  required TargetPlatform platform,
  String appStoreId = '',
}) {
  final id = appStoreId.trim();
  switch (platform) {
    case TargetPlatform.android:
      return [
        Uri.parse(
          'market://details?id=$arsiranAndroidPackageId&showAllReviews=true',
        ),
        Uri.parse(arsiranPlayStoreUrl),
      ];
    case TargetPlatform.iOS:
      if (id.isEmpty) return const <Uri>[];
      return [
        Uri.parse('https://apps.apple.com/app/id$id?action=write-review'),
      ];
    default:
      return [Uri.parse(arsiranPlayStoreUrl)];
  }
}

/// Opens the public store listing/review page for Arsiran Draw. Returns true
/// when one of the candidate URLs was handed off successfully.
Future<bool> openStoreReviewPage({ReviewUrlLauncher? launcher}) async {
  final launch = launcher ?? _launchExternal;
  final uris = storeReviewUris(
    platform: defaultTargetPlatform,
    appStoreId: EnvConfig.read('APP_STORE_ID'),
  );
  for (final uri in uris) {
    try {
      if (await launch(uri)) return true;
    } catch (_) {
      // Try the next candidate URL (e.g. Play Store app unavailable).
    }
  }
  return false;
}

Future<bool> _launchExternal(Uri uri) {
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// Store rating prompt shown after milestone successful exports (1st, 10th,
/// 100th, 200th). Portrait phones get a bottom sheet; tablets/desktop get a
/// dialog.
Future<ReviewPromptAction> showPostExportReviewPrompt(
  BuildContext context, {
  required int exportCount,
}) async {
  if (isPhonePortrait(context)) {
    final result = await showPhoneSheet<ReviewPromptAction>(
      context: context,
      fitContent: true,
      heightFactor: 0.78,
      maxHeight: 560,
      builder: (sheetContext) =>
          _ReviewPromptBody(sheet: true, exportCount: exportCount),
    );
    return result ?? ReviewPromptAction.dismissed;
  }
  final result = await showDialog<ReviewPromptAction>(
    context: context,
    builder: (_) => _ReviewPromptBody(sheet: false, exportCount: exportCount),
  );
  return result ?? ReviewPromptAction.dismissed;
}

String _ordinal(int value) {
  final mod100 = value % 100;
  if (mod100 >= 11 && mod100 <= 13) return '${value}th';
  switch (value % 10) {
    case 1:
      return '${value}st';
    case 2:
      return '${value}nd';
    case 3:
      return '${value}rd';
    default:
      return '${value}th';
  }
}

class _ReviewPromptBody extends StatelessWidget {
  const _ReviewPromptBody({required this.sheet, required this.exportCount});

  final bool sheet;
  final int exportCount;

  void _close(BuildContext context, ReviewPromptAction action) {
    Navigator.of(context).pop(action);
  }

  @override
  Widget build(BuildContext context) {
    final isIos = defaultTargetPlatform == TargetPlatform.iOS;
    final storeName = isIos ? 'the App Store' : 'Google Play';
    final content = Padding(
      padding: EdgeInsets.fromLTRB(20, sheet ? 10 : 26, 20, sheet ? 14 : 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: FoxMascot(
              asset: foxMascotCelebrateAsset,
              imageKey: const ValueKey('review-prompt-mascot'),
              size: sheet ? 86 : 94,
              semanticLabel:
                  'Arsiran Draw fox mascot celebrating your first export',
              glowColor: ArsiranPalette.accent,
              glowOpacity: ArsiranPalette.isDark ? 0.24 : 0.14,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Enjoying Arsiran Draw?',
            key: const ValueKey('review-prompt-heading'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ArsiranPalette.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'That\'s your ${_ordinal(exportCount)} export. If Arsiran Draw '
            'helps your work, a quick rating on $storeName helps other '
            'artists find it.',
            key: const ValueKey('review-prompt-message'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ArsiranPalette.mutedText,
              fontSize: 13,
              height: 1.45,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 46,
            child: FilledButton.icon(
              key: const ValueKey('review-prompt-rate'),
              onPressed: () => _close(context, ReviewPromptAction.rate),
              icon: const Icon(LucideIcons.star, size: 18),
              label: Text(isIos ? 'Rate on the App Store' : 'Rate on Google Play'),
              style: FilledButton.styleFrom(
                backgroundColor: ArsiranPalette.accent,
                foregroundColor: ArsiranPalette.onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 44,
            child: TextButton(
              key: const ValueKey('review-prompt-later'),
              onPressed: () => _close(context, ReviewPromptAction.notNow),
              style: TextButton.styleFrom(
                foregroundColor: ArsiranPalette.mutedText,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              child: const Text('Not now'),
            ),
          ),
        ],
      ),
    );

    if (sheet) {
      return KeyedSubtree(
        key: const ValueKey('review-prompt'),
        child: PhoneSheetScaffold(
          key: const ValueKey('review-prompt-sheet'),
          title: 'Rate Arsiran Draw',
          titleKey: const ValueKey('review-prompt-sheet-title'),
          closeKey: const ValueKey('review-prompt-close'),
          onClose: () => _close(context, ReviewPromptAction.notNow),
          fitContent: true,
          body: SingleChildScrollView(child: content),
        ),
      );
    }

    return Dialog(
      key: const ValueKey('review-prompt'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: Material(
          key: const ValueKey('review-prompt-dialog'),
          color: ArsiranPalette.dialogSurface,
          surfaceTintColor: Colors.transparent,
          elevation: 16,
          shadowColor: ArsiranPalette.adapt(const Color(0xCC000000)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: ArsiranPalette.adapt(const Color(0x1FFFFFFF)),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(child: content),
        ),
      ),
    );
  }
}
