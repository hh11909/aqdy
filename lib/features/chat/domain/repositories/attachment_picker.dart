import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';

/// Where the user gets an attachment from.
enum AttachmentSource {
  /// Take a photo with the device camera.
  camera,

  /// Pick one or more files from the phone's file browser.
  device,

  /// Pick a file from Google Drive (through the Android document picker).
  drive,
}

/// Lets the user choose files from the device's file browser or camera.
abstract interface class AttachmentPicker {
  /// Returns the chosen files, or an empty list when the picker is dismissed.
  Future<List<ChatAttachment>> pickAttachments({
    AttachmentSource source = AttachmentSource.device,
  });

  /// Removes temporary copies the picker cached on the device.
  Future<void> clearTemporaryFiles();
}
