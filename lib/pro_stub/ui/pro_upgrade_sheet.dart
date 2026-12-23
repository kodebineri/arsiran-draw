import 'package:material_ui/material_ui.dart';

import '../../state/studio_controller.dart';

/// Free-build fallback: there is no Pro sheet without the private overlay.
Future<bool> showProUpgradeSheet(
  BuildContext context,
  StudioController controller, {
  String? reason,
}) async => false;

class ProUpgradeSheet extends StatelessWidget {
  const ProUpgradeSheet({super.key, required this.controller, this.reason});

  final StudioController controller;
  final String? reason;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
