import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Sharing helpers (system share sheet, WhatsApp, files).
class ShareService {
  ShareService._();

  static Future<void> copy(String text) => Clipboard.setData(ClipboardData(text: text));

  static Future<void> shareText(String text, {String? subject}) =>
      Share.share(text, subject: subject);

  /// Opens WhatsApp with the text pre-filled (you pick the chat/group).
  /// Returns false if it could not be opened.
  static Future<bool> whatsApp(String text) async {
    try {
      final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('WhatsApp launch failed: $e');
      return false;
    }
  }

  static Future<void> shareBytes({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? text,
  }) =>
      Share.shareXFiles(
        [XFile.fromData(bytes, mimeType: mimeType)],
        fileNameOverrides: [fileName],
        text: text,
      );

  static Future<void> shareFile({
    required String fileName,
    required String content,
    String mimeType = 'text/plain',
    String? text,
  }) =>
      Share.shareXFiles(
        [XFile.fromData(Uint8List.fromList(utf8.encode(content)), mimeType: mimeType)],
        fileNameOverrides: [fileName],
        text: text,
      );
}
