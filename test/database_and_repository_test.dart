import 'dart:typed_data';

import 'package:feedback/data/db/database_service.dart';
import 'package:feedback/data/models/models.dart';
import 'package:feedback/data/repositories/feedback_repository.dart';
import 'package:feedback/data/repositories/owner_repository.dart';
import 'package:feedback/services/device_info_service.dart';
import 'package:feedback/services/media_store_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeMediaStore implements MediaStoreService {
  final saved = <String>[];

  @override
  Future<SavedFile> saveToDownloads({
    required String sourcePath,
    required String displayName,
    required String mimeType,
    required String subDirectory,
  }) async {
    saved.add(displayName);
    return SavedFile(
      uri: 'content://media/external/downloads/${saved.length}',
      publicPath: 'Download/Feedback/$subDirectory/$displayName',
    );
  }

  @override
  Future<bool> open(String uri, String mimeType) async => true;

  final deleted = <String>[];

  @override
  Future<bool> delete(String uri) async {
    deleted.add(uri);
    return true;
  }

  @override
  Future<Uint8List?> thumbnail(String uri, String mimeType, {int size = 320}) async => null;
}

class _FakeDevice implements DeviceInfoService {
  @override
  Future<String> describe() async => 'Test Phone · Android 15';
}

const _owner = AppUser(uid: 'u1', email: 'owner@gmail.com', displayName: 'Owner');
const _intruder = AppUser(uid: 'u2', email: 'other@gmail.com', displayName: 'Other');

void main() {
  sqfliteFfiInit();
  late DatabaseService db;

  setUp(() {
    db = DatabaseService(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  });

  tearDown(() => db.close());

  group('OwnerRepository', () {
    test('first account becomes the owner, others are denied', () async {
      final repo = OwnerRepository(db);

      final first = await repo.claimOrVerify(_owner);
      expect(first, isA<OwnershipGranted>().having((g) => g.newlyRegistered, 'new', true));

      final again = await repo.claimOrVerify(_owner);
      expect(again, isA<OwnershipGranted>().having((g) => g.newlyRegistered, 'new', false));

      final other = await repo.claimOrVerify(_intruder);
      expect(other, isA<OwnershipDenied>().having((d) => d.owner.uid, 'owner', 'u1'));
      expect((await repo.currentOwner())!.email, 'owner@gmail.com');
    });

    test('profile changes of the owner are synced', () async {
      final repo = OwnerRepository(db);
      await repo.claimOrVerify(_owner);
      await repo.claimOrVerify(const AppUser(uid: 'u1', email: 'owner@gmail.com', displayName: 'New Name'));
      expect((await repo.currentOwner())!.displayName, 'New Name');
    });
  });

  group('FeedbackRepository', () {
    test('stores entry, upserts reporter and links media', () async {
      final store = _FakeMediaStore();
      final owners = OwnerRepository(db);
      final grant = await owners.claimOrVerify(_owner) as OwnershipGranted;
      final repo = FeedbackRepository(db, store, _FakeDevice(), clock: () => DateTime(2026, 12, 8, 9));

      FeedbackDraft draft(String phone, List<PickedMedia> media) => FeedbackDraft(
            reporter: Reporter(name: 'Jane', email: 'jane@x.com', phone: phone),
            title: 'Crash on pay',
            category: BugCategory.crash,
            severity: BugSeverity.high,
            description: 'It crashes every single time.',
            media: media,
          );

      await repo.submit(
        draft('111111111', const [
          PickedMedia(
            localPath: '/cache/a.png',
            fileName: 'a.png',
            mimeType: 'image/png',
            kind: MediaKind.image,
            sizeBytes: 10,
          ),
          PickedMedia(
            localPath: '/cache/b.mp4',
            fileName: 'b.mp4',
            mimeType: 'video/mp4',
            kind: MediaKind.video,
            sizeBytes: 10,
          ),
        ]),
        grant.owner,
      );
      await repo.submit(draft('222222222', const []), grant.owner);

      expect(await repo.count(), 2);
      expect(store.saved, hasLength(2));
      expect(store.saved.first, endsWith('_1.png'));

      final all = await repo.all();
      expect(all.first.media.map((m) => m.kind), [MediaKind.image, MediaKind.video]);
      expect(all.first.media.first.publicPath, startsWith('Download/Feedback/Media/'));
      expect(all.first.deviceInfo, 'Test Phone · Android 15');
      expect(all.first.ownerEmail, 'owner@gmail.com');
      // Same reporter email -> one reporter row, latest phone wins.
      expect(all.map((e) => e.reporter.phone).toSet(), {'222222222'});
      expect(all.last.media, isEmpty);

      // Delete removes the row, its media rows and the files in Downloads.
      final failed = await repo.delete(all.first.id);
      expect(failed, 0);
      expect(store.deleted, hasLength(2));
      expect(await repo.count(), 1);
      expect((await repo.all()).single.media, isEmpty);
    });
  });
}
