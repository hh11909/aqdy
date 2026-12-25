import 'package:aqdy/features/chat/domain/attachment_rules.dart';
import 'package:aqdy/features/chat/domain/entities/chat_attachment.dart';
import 'package:aqdy/features/chat/domain/repositories/attachment_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

/// One file returned by the platform picker, before it is a [ChatAttachment].
class PickedDeviceFile {
  const PickedDeviceFile({
    required this.name,
    required this.uri,
    this.reportedBytes,
    this.readBytes,
  });

  final String name;
  final Uri uri;

  /// Size the picker already knows, or null when it has to be read.
  final int? reportedBytes;

  /// Reads the size from disk when [reportedBytes] is null.
  final Future<int?> Function()? readBytes;
}

/// Opens the platform file browser or camera and maps the picked files to
/// [ChatAttachment]s. `pickFiles` allows several files; cancel is an empty list.
class FilePickerAttachmentPicker implements AttachmentPicker {
  const FilePickerAttachmentPicker({
    this.pickFiles = pickDeviceFiles,
    this.capturePhoto = captureDevicePhoto,
    this.clearCache = clearCachedFiles,
  });

  final Future<List<PickedDeviceFile>> Function() pickFiles;
  final Future<PickedDeviceFile?> Function() capturePhoto;
  final Future<void> Function() clearCache;

  @override
  Future<void> clearTemporaryFiles() => clearCache();

  @override
  Future<List<ChatAttachment>> pickAttachments({
    AttachmentSource source = AttachmentSource.device,
  }) async {
    final List<PickedDeviceFile> files;
    if (source == AttachmentSource.camera) {
      final photo = await capturePhoto();
      if (photo == null) return const [];
      files = [photo];
    } else {
      // Google Drive is a provider inside the Android system document picker,
      // so both device and Drive use the same picker.
      files = await pickFiles();
    }

    final attachments = <ChatAttachment>[];
    for (final file in files) {
      attachments.add(
        ChatAttachment(
          name: file.name,
          mimeType: attachmentMimeTypeForFileName(file.name),
          sizeBytes: await _sizeBytes(file),
          sourceUri: file.uri.toString(),
        ),
      );
    }
    return attachments;
  }

  static Future<int> _sizeBytes(PickedDeviceFile file) async {
    final reported = file.reportedBytes;
    if (reported != null) return reported;
    try {
      return await file.readBytes?.call() ?? 0;
    } on Exception {
      return 0;
    }
  }
}

/// Default device picker: JPG, JPEG, PNG, HEIC, HEIF and PDF, several at once.
Future<List<PickedDeviceFile>> pickDeviceFiles() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: allowedAttachmentExtensions,
  );
  return [
    for (final file in files)
      PickedDeviceFile(
        name: file.name,
        uri: file.uri,
        reportedBytes: file.lengthSync(),
        readBytes: file.length,
      ),
  ];
}

/// One camera capture call: the platform camera with optional compression.
typedef CameraPickImage = Future<XFile?> Function({
  required ImageSource source,
  double? maxWidth,
  int? imageQuality,
});

/// Camera photos are capped so a page stays readable but uploads stay small.
const cameraPhotoMaxWidth = 2000.0;
const cameraPhotoQuality = 85;

/// Default camera source: one photo taken with the device camera.
Future<PickedDeviceFile?> captureDevicePhoto({
  CameraPickImage? pickImage,
}) async {
  final image = await (pickImage ?? ImagePicker().pickImage)(
    source: ImageSource.camera,
    maxWidth: cameraPhotoMaxWidth,
    imageQuality: cameraPhotoQuality,
  );
  if (image == null) return null;
  return PickedDeviceFile(
    name: image.name,
    uri: Uri.file(image.path),
    readBytes: () async => await image.length(),
  );
}

/// Default temp-file cleanup: removes cached files created by the pickers.
Future<void> clearCachedFiles() => FilePicker.clearTemporaryFiles();
