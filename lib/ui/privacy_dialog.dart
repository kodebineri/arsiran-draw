import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';
import 'phone_sheet.dart';

import '../core/google_drive_config.dart';
import '../models/vector.dart';

Future<void> showPrivacyPolicyDialog(
  BuildContext context, {
  List<AssetAttribution> attributions = const [],
}) {
  return showPhoneAwareDialog<void>(
    context: context,
    builder: (_, sheet) =>
        _PrivacyPolicyDialog(attributions: attributions, sheet: sheet),
  );
}

class _PrivacyPolicyDialog extends StatelessWidget {
  const _PrivacyPolicyDialog({required this.attributions, this.sheet = false});

  final List<AssetAttribution> attributions;
  final bool sheet;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.62;
    final googleDriveEnabled = GoogleDriveConfig.enabled;
    final dialog = AlertDialog(
      key: ValueKey('privacy-dialog'),
      backgroundColor: ArsiranPalette.dialogSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: ArsiranPalette.adapt(Color(0x1FFFFFFF))),
      ),
      titlePadding: EdgeInsets.fromLTRB(22, 20, 18, 8),
      contentPadding: EdgeInsets.fromLTRB(22, 0, 22, 8),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ArsiranPalette.adapt(Color(0x264F7DF3)),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              LucideIcons.shieldCheck,
              size: 20,
              color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Privacy & Network',
                  key: ValueKey('privacy-dialog-title'),
                  style: TextStyle(
                    color: ArsiranPalette.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'How Arsiran Draw handles your artwork, network requests, and asset credits.',
                  style: TextStyle(
                    color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                    fontSize: 11,
                    height: 1.3,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _section(
                  key: ValueKey('privacy-local-storage'),
                  icon: LucideIcons.hardDrive,
                  title: 'Local-first storage',
                  children: [
                    _BodyText(
                      'Projects, palettes, and settings are stored only on this device in the app documents folder (arsiran_projects.json), with fonts cached under arsiran_fonts/.',
                    ),
                    SizedBox(height: 6),
                    _BodyText(
                      'There are no Arsiran Draw accounts and no Arsiran-controlled cloud sync. There is no third-party advertising and no analytics or crash-reporting uploads. Arsiran Draw Pro and optional add-on packs are own in-app purchases, not third-party ads. Your artwork and projects are never sent to Arsiran Draw servers; there is no Arsiran Draw server. Optional push notifications are off unless you enable Push Notifications in Settings.',
                    ),
                    SizedBox(height: 6),
                    _BodyText(
                      googleDriveEnabled
                          ? 'Files leave the device only when you choose Export or Share, when you use Google Drive actions, when you choose Print (handed to your device print service/printer), or when you explicitly use a network feature below. Purchase entitlements are cached locally on your device by the RevenueCat SDK.'
                          : 'Files leave the device only when you choose Export or Share, when you choose Print (handed to your device print service/printer), or when you explicitly use a network feature below. Purchase entitlements are cached locally on your device by the RevenueCat SDK.',
                    ),
                  ],
                ),
                _section(
                  key: ValueKey('privacy-network-disclosure'),
                  icon: LucideIcons.globe,
                  title: 'Network features (used only on demand)',
                  children: [
                    _BodyText(
                      'The editor itself works offline. Network requests happen only for the following features:',
                    ),
                    SizedBox(height: 7),
                    _Bullet(
                      label: 'Free Assets',
                      text: 'Searches and downloads use Iconify (icons), Openverse and source hosts such as Wikimedia (vector designs and Creative Commons photos), and Picsum/Unsplash (photos). Your search terms and standard connection data such as your IP address are sent to those providers to return results.',
                    ),
                    SizedBox(height: 6),
                    _Bullet(
                      label: 'Font Library',
                      text: 'Google Fonts is contacted for catalog metadata, previews, and font downloads. Downloaded fonts are cached locally in arsiran_fonts/.',
                    ),
                    if (googleDriveEnabled) ...[
                      SizedBox(height: 6),
                      _Bullet(
                        label: 'Google Drive',
                        text: 'When you choose Open from Google Drive, Insert Image → Google Drive, or Action → Save to Drive, Google Sign-In authenticates your Google account and the Google Drive API lists, downloads, or uploads only the files you select. Google receives your Google account identity, file names/metadata and contents you choose, and connection data such as your IP address. Files move directly between this device and your Google Drive; there is no Arsiran Draw server. Access uses drive.readonly for browsing/opening files and drive.file for uploading exports to an "Arsiran Draw" folder. Google Sign-In may cache authorization tokens on this device; Settings → Google Drive shows the linked account and provides Unlink Google Drive Account (also available as Unlink account in the Drive picker) to sign out and revoke the app authorization, or revoke it in your Google Account permissions.',
                      ),
                    ],
                    SizedBox(height: 6),
                    _Bullet(
                      label: 'Print',
                      text: 'Choosing Print renders a PDF locally and hands it to the device system print service and the printer you choose (Android Print Services / iOS AirPrint). Arsiran Draw does not send print jobs to its own servers.',
                    ),
                    SizedBox(height: 6),
                    _Bullet(
                      label: 'Access codes',
                      text: 'If you enter an access code in About, Firebase Cloud Firestore (Google Firebase) receives the code and standard connection data such as your IP address to verify whether the code is active. No artwork or project data is sent. Access codes are optional and used only to unlock features locally on the device.',
                    ),
                    SizedBox(height: 6),
                    _Bullet(
                      label: 'Push notifications',
                      text: 'Optional and off by default. When you enable Push Notifications in Settings, the app requests notification permission and subscribes to Arsiran Draw announcement topics through Firebase Cloud Messaging (Google Firebase): arsiran_updates for general announcements, plus arsiran_draw_pro when Arsiran Draw Pro is active and arsiran_pack_collectors when you own at least three add-on packs. Firebase receives a device messaging token/identifier, app/device/platform details, and connection data such as your IP address so announcements can be delivered. No third-party ads, no analytics, and no artwork or project data are sent. Arsiran Draw Pro and optional add-on packs are own in-app purchases, not third-party ads. Disable Push Notifications to unsubscribe all topics; Reset All Settings also disables it.',
                    ),
                    SizedBox(height: 6),
                    _Bullet(
                      label: 'Arsiran Draw Pro in-app purchase',
                      text: 'Google Play (Android) or the App Store (iOS) processes payments. RevenueCat validates purchases, restores entitlements, and reports entitlement status using an anonymous app user ID, purchase and entitlement data, app/device/platform details, and standard connection data such as your IP address. Your artwork, projects, and payment card details are not sent to RevenueCat. Restore Purchases and Purchase Support use the same RevenueCat service.',
                    ),
                    SizedBox(height: 7),
                    _BodyText(
                      'Third-party providers process requests under their own privacy policies and terms. Downloads and purchase checks may be unavailable offline or when a provider rate-limits requests.',
                    ),
                  ],
                ),
                _section(
                  key: ValueKey('privacy-asset-attribution'),
                  icon: LucideIcons.badgeCheck,
                  title: 'Asset attribution',
                  children: [
                    _BodyText(
                      'Free images and vectors whose licenses require credit (for example CC BY) automatically receive a framed credit caption inserted below the component. You can move, edit, or remove that caption like any other text.',
                    ),
                    SizedBox(height: 6),
                    _BodyText(
                      'Title, creator, license, license URL, and source URL are saved in the project file under attributions, including for assets where credit is optional (such as CC0 or Unsplash). Check each asset license before publishing your artwork.',
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Credits in this project (${attributions.length})',
                      key: ValueKey('privacy-attribution-count'),
                      style: TextStyle(
                        color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Plus Jakarta Sans',
                      ),
                    ),
                    SizedBox(height: 6),
                    if (attributions.isEmpty)
                      _BodyText(
                        'No free-asset attributions saved yet.',
                        key: ValueKey('privacy-no-attributions'),
                      )
                    else
                      for (final attribution in attributions)
                        _AttributionCard(attribution: attribution),
                  ],
                ),
                _BodyText(
                  googleDriveEnabled
                      ? 'Third-party services referenced by optional features: Iconify (iconify.design), Openverse (openverse.org), Wikimedia Commons, Picsum (picsum.photos), Unsplash (unsplash.com), Google Fonts (fonts.google.com), Google Drive API and Google Sign-In (google.com), Firebase Cloud Firestore and Firebase Cloud Messaging (firebase.google.com), RevenueCat (revenuecat.com), Google Play, and the Apple App Store.'
                      : 'Third-party services referenced by optional features: Iconify (iconify.design), Openverse (openverse.org), Wikimedia Commons, Picsum (picsum.photos), Unsplash (unsplash.com), Google Fonts (fonts.google.com), Firebase Cloud Firestore and Firebase Cloud Messaging (firebase.google.com), RevenueCat (revenuecat.com), Google Play, and the Apple App Store.',
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          key: ValueKey('privacy-close'),
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: ArsiranPalette.adapt(Color(0xFF94A3B8)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: Text('Close'),
        ),
      ],
    );
    return presentPhoneDialog(sheet: sheet, dialog: dialog);
  }

  Widget _section({
    required Key key,
    required IconData icon,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      key: key,
      margin: EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x33000000)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ArsiranPalette.adapt(Color(0x14FFFFFF))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 15,
                color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
              ),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: ArsiranPalette.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Plus Jakarta Sans',
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _AttributionCard extends StatelessWidget {
  const _AttributionCard({required this.attribution});

  final AssetAttribution attribution;

  @override
  Widget build(BuildContext context) {
    final line = attribution.creditLine.trim().isEmpty
        ? attribution.title.trim()
        : attribution.creditLine.trim();
    return Container(
      key: ValueKey('attribution-${attribution.id}'),
      margin: EdgeInsets.only(bottom: 7),
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: ArsiranPalette.adapt(Color(0x40000000)),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: ArsiranPalette.adapt(Color(0x1AFFFFFF))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            line.isEmpty ? attribution.kind : line,
            style: TextStyle(
              color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.3,
              fontFamily: 'Plus Jakarta Sans',
            ),
          ),
          if (attribution.sourceUrl.isNotEmpty) ...[
            SizedBox(height: 3),
            Text(
              'Source: ${attribution.sourceUrl}',
              style: TextStyle(
                color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                fontSize: 10,
                height: 1.3,
                fontFamily: 'JetBrains Mono',
              ),
            ),
          ],
          if (attribution.licenseUrl.isNotEmpty) ...[
            SizedBox(height: 2),
            Text(
              'License: ${attribution.licenseUrl}',
              style: TextStyle(
                color: ArsiranPalette.adapt(Color(0xFF94A3B8)),
                fontSize: 10,
                height: 1.3,
                fontFamily: 'JetBrains Mono',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BodyText extends StatelessWidget {
  const _BodyText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
        fontSize: 11.5,
        height: 1.45,
        fontFamily: 'Plus Jakarta Sans',
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 5),
          child: Icon(
            LucideIcons.dot,
            size: 12,
            color: ArsiranPalette.adapt(Color(0xFF7DA2FF)),
          ),
        ),
        SizedBox(width: 5),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: TextStyle(
                color: ArsiranPalette.adapt(Color(0xFFCBD5E1)),
                fontSize: 11.5,
                height: 1.45,
                fontFamily: 'Plus Jakarta Sans',
              ),
              children: [
                TextSpan(
                  text: '$label: ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ArsiranPalette.adapt(Color(0xFFE2E8F0)),
                  ),
                ),
                TextSpan(text: text),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
