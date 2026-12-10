import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../services/device_info_service.dart';
import '../../services/media_store_service.dart';
import '../db/database_service.dart';
import '../models/models.dart';

/// Everything collected across the three form screens.
class FeedbackDraft {
  const FeedbackDraft({
    required this.reporter,
    required this.title,
    required this.category,
    required this.severity,
    required this.description,
    required this.media,
  });

  final Reporter reporter;
  final String title;
  final BugCategory category;
  final BugSeverity severity;
  final String description;
  final List<PickedMedia> media;
}

class FeedbackRepository {
  FeedbackRepository(
    this._db,
    this._mediaStore,
    this._deviceInfo, {
    Uuid? uuid,
    DateTime Function()? clock,
  })  : _uuid = uuid ?? const Uuid(),
        _clock = clock ?? DateTime.now;

  static const mediaFolder = 'Media';

  final DatabaseService _db;
  final MediaStoreService _mediaStore;
  final DeviceInfoService _deviceInfo;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Copies the picked media to Downloads/Feedback/Media through MediaStore,
  /// then stores the entry, its reporter and media links in one transaction.
  Future<String> submit(FeedbackDraft draft, DeviceOwner owner) async {
    final id = _uuid.v4();
    final now = _clock();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(now);
    final shortId = id.substring(0, 8);

    final stored = <StoredMedia>[];
    for (var i = 0; i < draft.media.length; i++) {
      final m = draft.media[i];
      final ext = p.extension(m.fileName).isEmpty
          ? (m.kind == MediaKind.video ? '.mp4' : '.jpg')
          : p.extension(m.fileName).toLowerCase();
      final name = 'feedback_${stamp}_${shortId}_${i + 1}$ext';
      final saved = await _mediaStore.saveToDownloads(
        sourcePath: m.localPath,
        displayName: name,
        mimeType: m.mimeType,
        subDirectory: mediaFolder,
      );
      stored.add(
        StoredMedia(
          fileName: p.basename(saved.publicPath),
          mimeType: m.mimeType,
          kind: m.kind,
          uri: saved.uri,
          publicPath: saved.publicPath,
        ),
      );
    }

    await _db.insertFeedback(
      id: id,
      ownerUid: owner.uid,
      reporter: draft.reporter,
      title: draft.title,
      category: draft.category,
      severity: draft.severity,
      description: draft.description,
      deviceInfo: await _deviceInfo.describe(),
      createdAt: now,
      media: stored,
    );
    return id;
  }

  Future<int> count() => _db.countFeedback();

  Future<List<FeedbackEntry>> all() => _db.getAllFeedback();

  /// Removes the entry from the database and its media from Downloads.
  /// Returns how many media files could not be removed (e.g. the user
  /// already deleted them, or the app was reinstalled and lost ownership).
  Future<int> delete(String id) async {
    final media = await _db.deleteFeedback(id);
    var failed = 0;
    for (final m in media) {
      if (!await _mediaStore.delete(m.uri)) failed++;
    }
    return failed;
  }
}
