import 'package:flutter/services.dart';

class SavedFile {
  const SavedFile({required this.uri, required this.publicPath});

  /// content:// URI in the MediaStore Downloads collection.
  final String uri;

  /// Human readable relative path, e.g. `Download/Feedback/Exports/x.csv`.
  final String publicPath;
}

class StorageFailure implements Exception {
  const StorageFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Scoped-storage access to the public Downloads folder.
abstract class MediaStoreService {
  Future<SavedFile> saveToDownloads({
    required String sourcePath,
    required String displayName,
    required String mimeType,
    required String subDirectory,
  });

  Future<bool> open(String uri, String mimeType);

  /// Small JPEG preview of an image or video, or null if unavailable.
  Future<Uint8List?> thumbnail(String uri, String mimeType, {int size = 320});

  /// Deletes a file this app created. Returns false if it could not.
  Future<bool> delete(String uri);
}

/// Backed by `MediaStoreChannel.kt` (MediaStore.Downloads on API 29+,
/// legacy public directory with WRITE_EXTERNAL_STORAGE on API 24-28).
class PlatformMediaStoreService implements MediaStoreService {
  static const _channel = MethodChannel('feedback/media_store');

  @override
  Future<SavedFile> saveToDownloads({
    required String sourcePath,
    required String displayName,
    required String mimeType,
    required String subDirectory,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, String>(
        'saveToDownloads',
        {
          'sourcePath': sourcePath,
          'displayName': displayName,
          'mimeType': mimeType,
          'subDirectory': subDirectory,
        },
      );
      if (result == null) throw const StorageFailure('No result from storage.');
      return SavedFile(uri: result['uri']!, publicPath: result['path']!);
    } on PlatformException catch (e) {
      throw StorageFailure(e.message ?? 'Could not save $displayName (${e.code}).');
    } on MissingPluginException {
      throw const StorageFailure('Saving to Downloads is only supported on Android.');
    }
  }

  final _thumbs = <String, Uint8List?>{};

  @override
  Future<Uint8List?> thumbnail(String uri, String mimeType, {int size = 320}) async {
    final key = '$uri@$size';
    if (_thumbs.containsKey(key)) return _thumbs[key];
    try {
      final bytes = await _channel.invokeMethod<Uint8List>(
        'thumbnail',
        {'uri': uri, 'mimeType': mimeType, 'size': size},
      );
      return _thumbs[key] = bytes;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> delete(String uri) async {
    _thumbs.removeWhere((k, _) => k.startsWith(uri));
    try {
      return await _channel.invokeMethod<bool>('deleteUri', {'uri': uri}) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> open(String uri, String mimeType) async {
    try {
      return await _channel.invokeMethod<bool>('openUri', {'uri': uri, 'mimeType': mimeType}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
