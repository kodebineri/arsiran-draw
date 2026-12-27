import 'package:material_ui/material_ui.dart';

import '../../state/studio_controller.dart';

/// Free-build fallback: there is no add-on pack store without the private
/// Pro overlay.
Future<bool> showPackStoreSheet(
  BuildContext context,
  StudioController controller,
) async => false;

Future<bool> showAddOnPackOffers(
  BuildContext context,
  StudioController controller,
) async => false;

Future<bool> showActivePackOfferPopup(
  BuildContext context,
  StudioController controller,
) async => false;

class ActivePackOfferPopup extends StatelessWidget {
  const ActivePackOfferPopup({super.key, required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class PackStoreSheet extends StatelessWidget {
  const PackStoreSheet({super.key, required this.controller});

  final StudioController controller;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
