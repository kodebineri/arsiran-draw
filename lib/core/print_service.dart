import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:printing/printing.dart';

enum PrintStatus { printed, cancelled, unavailable, failed }

class PrintResult {
  const PrintResult(this.status, {this.message});

  final PrintStatus status;
  final String? message;
}

bool isPrintingPlatformSupported() {
  if (kIsWeb) return false;
  if (Platform.environment['FLUTTER_TEST'] == 'true') return false;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}

/// Injectable print abstraction so widget/controller tests never touch the
/// native OS print dialog.
abstract class PrintService {
  bool get isAvailable;

  Future<PrintResult> printPdf({
    required String filename,
    required Uint8List bytes,
    required String jobName,
  });
}

class UnavailablePrintService implements PrintService {
  const UnavailablePrintService();

  @override
  bool get isAvailable => false;

  @override
  Future<PrintResult> printPdf({
    required String filename,
    required Uint8List bytes,
    required String jobName,
  }) async =>
      const PrintResult(
        PrintStatus.unavailable,
        message: 'Printing is available in the Android and iOS apps.',
      );
}

PrintService createDefaultPrintService() {
  if (!isPrintingPlatformSupported()) return const UnavailablePrintService();
  return SystemPrintService();
}

/// Uses the native Android PrintManager / iOS AirPrint dialog via `printing`.
class SystemPrintService implements PrintService {
  @override
  bool get isAvailable => isPrintingPlatformSupported();

  @override
  Future<PrintResult> printPdf({
    required String filename,
    required Uint8List bytes,
    required String jobName,
  }) async {
    try {
      final printed = await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: jobName,
      );
      return printed
          ? const PrintResult(PrintStatus.printed)
          : const PrintResult(PrintStatus.cancelled);
    } catch (error) {
      debugPrint('Printing failed: $error');
      return const PrintResult(
        PrintStatus.failed,
        message: 'Could not print this document. Check your device print service.',
      );
    }
  }
}
