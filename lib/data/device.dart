import 'package:file_selector/file_selector.dart' as fs;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/register.dart';

/// A file the tablet handed over, still in the system's own temporary area.
class PickedMedia {
  const PickedMedia({required this.path, required this.extension});
  final String path;

  /// Without the dot, lower case: `jpg`, `mp4`.
  final String extension;
}

/// The three things only the tablet can do: its camera, its file browser and
/// its share sheet. Behind one interface so every screen can be driven in a
/// test without a device.
abstract class DeviceCapture {
  /// A photo or a video, straight from the camera. Null if the assessor backed
  /// out. The file is copied into the app's own evidence folder by the store;
  /// it is never sent anywhere.
  Future<PickedMedia?> captureEvidence(EvidenceKind kind);

  /// The text of a checklist file the centre picked, or null if they backed
  /// out. Throws [DeviceFailure] when the file could not be read — a checklist
  /// that half-loaded must never pass for a loaded one.
  Future<String?> readChecklistFile();

  /// Hands text and files to the tablet's own share sheet. The app sends
  /// nothing itself; what happens next is the user's choice on their device.
  Future<void> share({
    required String subject,
    required String text,
    List<String> filePaths = const [],
  });
}

class DeviceFailure implements Exception {
  const DeviceFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class PlatformDevice implements DeviceCapture {
  final ImagePicker _picker = ImagePicker();

  @override
  Future<PickedMedia?> captureEvidence(EvidenceKind kind) async {
    try {
      final XFile? file = switch (kind) {
        // Evidence of a performance is taken at the time, not chosen from the
        // gallery afterwards.
        EvidenceKind.photo => await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 2000,
          maxHeight: 2000,
          imageQuality: 85,
        ),
        EvidenceKind.video => await _picker.pickVideo(
          source: ImageSource.camera,
          maxDuration: const Duration(minutes: 5),
        ),
      };
      if (file == null) return null;
      return PickedMedia(
        path: file.path,
        extension: _extensionOf(file.path, kind),
      );
    } on Exception catch (e) {
      throw DeviceFailure('The camera could not be used: ${e.runtimeType}.');
    }
  }

  @override
  Future<String?> readChecklistFile() async {
    try {
      final file = await fs.openFile(
        acceptedTypeGroups: const [
          fs.XTypeGroup(label: 'CBC checklist (JSON)', extensions: ['json']),
        ],
      );
      if (file == null) return null;
      return await file.readAsString();
    } on Exception catch (e) {
      throw DeviceFailure('That file could not be read: ${e.runtimeType}.');
    }
  }

  @override
  Future<void> share({
    required String subject,
    required String text,
    List<String> filePaths = const [],
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        subject: subject,
        text: text,
        files: filePaths.isEmpty ? null : [for (final p in filePaths) XFile(p)],
      ),
    );
  }

  static String _extensionOf(String path, EvidenceKind kind) {
    final dot = path.lastIndexOf('.');
    if (dot > 0 && dot < path.length - 1) {
      return path.substring(dot + 1).toLowerCase();
    }
    return kind == EvidenceKind.photo ? 'jpg' : 'mp4';
  }
}
