import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../data/models/models.dart';

enum MediaSource { gallery, cameraPhoto, cameraVideo }

abstract class MediaPickerService {
  Future<List<PickedMedia>> pick(MediaSource source);
}

class ImagePickerMediaService implements MediaPickerService {
  ImagePickerMediaService([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<List<PickedMedia>> pick(MediaSource source) async {
    final List<XFile> files;
    switch (source) {
      case MediaSource.gallery:
        files = await _picker.pickMultipleMedia(imageQuality: 85);
      case MediaSource.cameraPhoto:
        final f = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
        files = [?f];
      case MediaSource.cameraVideo:
        final f = await _picker.pickVideo(
          source: ImageSource.camera,
          maxDuration: const Duration(minutes: 2),
        );
        files = [?f];
    }
    final out = <PickedMedia>[];
    for (final f in files) {
      final mime = f.mimeType ?? mimeFromExtension(f.path);
      out.add(
        PickedMedia(
          localPath: f.path,
          fileName: p.basename(f.path),
          mimeType: mime,
          kind: mime.startsWith('video/') ? MediaKind.video : MediaKind.image,
          sizeBytes: await File(f.path).length(),
        ),
      );
    }
    return out;
  }

  static String mimeFromExtension(String path) {
    switch (p.extension(path).toLowerCase()) {
      case '.png':
        return 'image/png';
      case '.gif':
        return 'image/gif';
      case '.webp':
        return 'image/webp';
      case '.heic':
        return 'image/heic';
      case '.mp4':
        return 'video/mp4';
      case '.mov':
        return 'video/quicktime';
      case '.3gp':
        return 'video/3gpp';
      case '.mkv':
        return 'video/x-matroska';
      case '.webm':
        return 'video/webm';
      default:
        return 'image/jpeg';
    }
  }
}
