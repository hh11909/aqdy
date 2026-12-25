import 'package:aqdy/features/chat/data/datasources/file_picker_attachment_picker.dart';
import 'package:aqdy/features/chat/domain/repositories/attachment_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  final lease = PickedDeviceFile(
    name: 'Lease.PDF',
    uri: _leaseUri,
    reportedBytes: 1200,
  );

  test('cancel returns no attachments', () async {
    const picker = FilePickerAttachmentPicker(pickFiles: _none);
    expect(await picker.pickAttachments(), isEmpty);
  });

  test('maps name, mime, reported size and source uri', () async {
    final picker = FilePickerAttachmentPicker(
      pickFiles: () async => [lease, _photo],
    );

    final files = await picker.pickAttachments();

    expect(files, hasLength(2));
    expect(files[0].name, 'Lease.PDF');
    expect(files[0].mimeType, 'application/pdf');
    expect(files[0].sizeBytes, 1200);
    expect(files[0].sourceUri, _leaseUri.toString());
    expect(files[1].mimeType, 'image/jpeg');
    expect(files[1].sizeBytes, 80);
    expect(files[1].sourceUri, _photoUri.toString());
  });

  test('reads the size when the picker did not report one', () async {
    final picker = FilePickerAttachmentPicker(
      pickFiles: () async => [
        PickedDeviceFile(
          name: 'scan.heic',
          uri: Uri.parse('file:///tmp/scan.heic'),
          readBytes: () async => 40,
        ),
      ],
    );

    final files = await picker.pickAttachments();

    expect(files.single.mimeType, 'image/heic');
    expect(files.single.sizeBytes, 40);
  });

  test('uses zero when the size cannot be read', () async {
    final picker = FilePickerAttachmentPicker(
      pickFiles: () async => [
        PickedDeviceFile(
          name: 'page.png',
          uri: Uri.parse('file:///tmp/page.png'),
          readBytes: () async => throw Exception('unreadable'),
        ),
      ],
    );

    expect((await picker.pickAttachments()).single.sizeBytes, 0);
  });

  test('camera source captures one photo and maps it', () async {
    var deviceOpened = 0;
    final picker = FilePickerAttachmentPicker(
      pickFiles: () async {
        deviceOpened++;
        return [lease];
      },
      capturePhoto: () async => PickedDeviceFile(
        name: 'photo.jpg',
        uri: Uri.parse('file:///tmp/photo.jpg'),
        readBytes: () async => 512,
      ),
    );

    final files = await picker.pickAttachments(source: AttachmentSource.camera);

    expect(deviceOpened, 0);
    expect(files, hasLength(1));
    expect(files.single.name, 'photo.jpg');
    expect(files.single.mimeType, 'image/jpeg');
    expect(files.single.sizeBytes, 512);
    expect(files.single.sourceUri, 'file:///tmp/photo.jpg');
  });

  test('cancelling the camera returns no attachments', () async {
    final picker = FilePickerAttachmentPicker(
      pickFiles: _none,
      capturePhoto: () async => null,
    );

    expect(
      await picker.pickAttachments(source: AttachmentSource.camera),
      isEmpty,
    );
  });

  test('drive source uses the system document picker', () async {
    final picker = FilePickerAttachmentPicker(
      pickFiles: () async => [lease],
      capturePhoto: () async => null,
    );

    final files = await picker.pickAttachments(source: AttachmentSource.drive);

    expect(files.single.name, 'Lease.PDF');
  });

  test('camera capture caps the width and compresses the photo', () async {
    ImageSource? seenSource;
    double? seenMaxWidth;
    int? seenQuality;
    final picked = await captureDevicePhoto(
      pickImage:
          ({
            required ImageSource source,
            double? maxWidth,
            int? imageQuality,
          }) async {
            seenSource = source;
            seenMaxWidth = maxWidth;
            seenQuality = imageQuality;
            return XFile('page.jpg');
          },
    );

    expect(seenSource, ImageSource.camera);
    expect(seenMaxWidth, 2000);
    expect(seenQuality, 85);
    expect(picked, isNotNull);
    expect(picked!.name, 'page.jpg');
  });

  test('clearTemporaryFiles clears the picker cache', () async {
    var cleared = 0;
    final picker = FilePickerAttachmentPicker(
      clearCache: () async => cleared++,
    );

    await picker.clearTemporaryFiles();

    expect(cleared, 1);
  });
}

Future<List<PickedDeviceFile>> _none() async => const [];

final _leaseUri = Uri.parse('content://documents/lease');
final _photoUri = Uri.parse('file:///tmp/page.jpg');

final _photo = PickedDeviceFile(
  name: 'page.jpg',
  uri: _photoUri,
  readBytes: () async => 80,
);
