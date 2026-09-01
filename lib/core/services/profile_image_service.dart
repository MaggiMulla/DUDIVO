import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class ProfileImageService {
  ProfileImageService._();

  static final ProfileImageService instance =
      ProfileImageService._();

  final ImagePicker _picker = ImagePicker();

  Future<String?> pickFromGallery() async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1200,
      maxHeight: 1200,
    );

    if (image == null) {
      return null;
    }

    return _persist(
      File(image.path),
    );
  }

  Future<String?> takePhoto() async {
    final image = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1200,
      maxHeight: 1200,
    );

    if (image == null) {
      return null;
    }

    return _persist(
      File(image.path),
    );
  }

  Future<String> _persist(
    File source,
  ) async {
    final directory =
        await getApplicationDocumentsDirectory();

    final imagesDirectory = Directory(
      '${directory.path}/profile_images',
    );

    if (!await imagesDirectory.exists()) {
      await imagesDirectory.create(
        recursive: true,
      );
    }

    final extension =
        source.path.contains('.')
            ? source.path.substring(
                source.path.lastIndexOf('.'),
              )
            : '.jpg';

    final destination = File(
      '${imagesDirectory.path}/profile_'
      '${DateTime.now().millisecondsSinceEpoch}'
      '$extension',
    );

    await source.copy(destination.path);

    return destination.path;
  }

  Future<void> deleteImage(
    String? path,
  ) async {
    if (path == null || path.trim().isEmpty) {
      return;
    }

    try {
      final file = File(path);

      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Best-effort cleanup.
    }
  }
}
