import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'library.dart';

class PlatformBridge {
  const PlatformBridge();
  static const channel = MethodChannel('com.example.damgobom/local');
  bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  Future<List<Map<String, dynamic>>> pending() async {
    if (!supported) return [];
    final values =
        await channel.invokeListMethod<dynamic>('pendingShares') ?? [];
    return values.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> acknowledge(String id) =>
      channel.invokeMethod('acknowledgeShare', id);
  // Title lookups run on the device (D26). Null when unavailable or failed.
  Future<String?> pageTitle(String url) async =>
      supported ? channel.invokeMethod<String>('pageTitle', url) : null;
  Future<String?> youtubeTitle(String url) async =>
      supported ? channel.invokeMethod<String>('youtubeTitle', url) : null;
  // Writes [text] to a temporary file and opens the iOS share sheet.
  // Null when unsupported (web); otherwise whether the user completed it.
  Future<bool?> shareFile(String name, String text) async => supported
      ? channel.invokeMethod<bool>('shareFile', {'name': name, 'text': text})
      : null;
  Future<bool> consumeReminderTap() async =>
      supported &&
      (await channel.invokeMethod<bool>('consumeReminderTap') ?? false);
  Future<String> configureReminder(
    bool enabled, {
    bool requestPermission = false,
  }) async => supported
      ? (await channel.invokeMethod<String>('configureReminder', {
              'enabled': enabled,
              'requestPermission': requestPermission,
            }) ??
            'notDetermined')
      : 'unavailable';
}

Future<int> importShares(Library library, PlatformBridge bridge) async {
  var count = 0;
  for (final entry in await bridge.pending()) {
    final id = entry['id'] as String;
    // Receipts survive deletion: replaying an unacknowledged share cannot
    // resurrect a deleted item. Always persist before acknowledgement.
    final result = await library.add(
      entry['url'] as String,
      requestId: id,
      createdAt: DateTime.tryParse(entry['createdAt'] as String? ?? ''),
      title: entry['title'] as String? ?? '',
      note: entry['note'] as String? ?? '',
    );
    await bridge.acknowledge(id);
    if (!result.duplicate) count++;
  }
  return count;
}
