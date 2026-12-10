import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// The single place that talks SQL. Everything above this layer works with
/// models only.
class DatabaseService {
  DatabaseService({DatabaseFactory? factory, String? path})
      : _factory = factory ?? databaseFactory,
        _path = path; // ignore: prefer_initializing_formals

  static const _dbName = 'feedback.db';
  static const _version = 1;

  final DatabaseFactory _factory;
  final String? _path;
  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = _path ?? p.join(await _factory.getDatabasesPath(), _dbName);
    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _onCreate,
      ),
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch()
      ..execute('''
        CREATE TABLE device_owner (
          uid TEXT PRIMARY KEY,
          email TEXT NOT NULL,
          display_name TEXT NOT NULL,
          photo_url TEXT,
          registered_at INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE reporters (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          email TEXT NOT NULL UNIQUE COLLATE NOCASE,
          phone TEXT NOT NULL,
          updated_at INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE feedback (
          id TEXT PRIMARY KEY,
          owner_uid TEXT NOT NULL REFERENCES device_owner(uid),
          reporter_id INTEGER NOT NULL REFERENCES reporters(id),
          title TEXT NOT NULL,
          category TEXT NOT NULL,
          severity TEXT NOT NULL,
          description TEXT NOT NULL,
          device_info TEXT NOT NULL,
          created_at INTEGER NOT NULL
        )''')
      ..execute('''
        CREATE TABLE feedback_media (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          feedback_id TEXT NOT NULL REFERENCES feedback(id) ON DELETE CASCADE,
          file_name TEXT NOT NULL,
          mime_type TEXT NOT NULL,
          kind TEXT NOT NULL,
          uri TEXT NOT NULL,
          public_path TEXT NOT NULL
        )''')
      ..execute('CREATE INDEX idx_feedback_created ON feedback(created_at)')
      ..execute('CREATE INDEX idx_media_feedback ON feedback_media(feedback_id)');
    await batch.commit(noResult: true);
  }

  // ---------------------------------------------------------------- owner

  Future<DeviceOwner?> getOwner() async {
    final db = await database;
    final rows = await db.query('device_owner', limit: 1);
    return rows.isEmpty ? null : DeviceOwner.fromMap(rows.first);
  }

  /// Registers [owner] only if no owner exists yet. Returns the owner that is
  /// stored after the call (which may be a pre-existing one).
  Future<DeviceOwner> registerOwnerIfAbsent(DeviceOwner owner) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.query('device_owner', limit: 1);
      if (rows.isNotEmpty) return DeviceOwner.fromMap(rows.first);
      await txn.insert('device_owner', owner.toMap());
      return owner;
    });
  }

  /// Keeps the owner's display name / photo in sync with their Google profile.
  Future<void> updateOwnerProfile(DeviceOwner owner) async {
    final db = await database;
    await db.update(
      'device_owner',
      {'display_name': owner.displayName, 'photo_url': owner.photoUrl, 'email': owner.email},
      where: 'uid = ?',
      whereArgs: [owner.uid],
    );
  }

  // ------------------------------------------------------------- feedback

  /// Inserts a feedback entry, its reporter (upserted by email) and media in
  /// a single transaction.
  Future<void> insertFeedback({
    required String id,
    required String ownerUid,
    required Reporter reporter,
    required String title,
    required BugCategory category,
    required BugSeverity severity,
    required String description,
    required String deviceInfo,
    required DateTime createdAt,
    required List<StoredMedia> media,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      final reporterId = await _upsertReporter(txn, reporter, createdAt);
      await txn.insert('feedback', {
        'id': id,
        'owner_uid': ownerUid,
        'reporter_id': reporterId,
        'title': title,
        'category': category.name,
        'severity': severity.name,
        'description': description,
        'device_info': deviceInfo,
        'created_at': createdAt.millisecondsSinceEpoch,
      });
      for (final m in media) {
        await txn.insert('feedback_media', m.toMap(id));
      }
    });
  }

  Future<int> _upsertReporter(Transaction txn, Reporter r, DateTime at) async {
    final existing = await txn.query(
      'reporters',
      columns: ['id'],
      where: 'email = ?',
      whereArgs: [r.email],
      limit: 1,
    );
    final values = {
      'name': r.name,
      'email': r.email,
      'phone': r.phone,
      'updated_at': at.millisecondsSinceEpoch,
    };
    if (existing.isNotEmpty) {
      final id = existing.first['id']! as int;
      await txn.update('reporters', values, where: 'id = ?', whereArgs: [id]);
      return id;
    }
    return txn.insert('reporters', values);
  }

  Future<int> countFeedback() async {
    final db = await database;
    return Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM feedback')) ?? 0;
  }

  /// All entries, oldest first, with reporter, owner and media joined in.
  Future<List<FeedbackEntry>> getAllFeedback() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT f.*, r.name AS r_name, r.email AS r_email, r.phone AS r_phone,
             o.email AS o_email, o.display_name AS o_name
      FROM feedback f
      JOIN reporters r ON r.id = f.reporter_id
      JOIN device_owner o ON o.uid = f.owner_uid
      ORDER BY f.created_at ASC
    ''');
    final mediaRows = await db.query('feedback_media', orderBy: 'id ASC');
    final mediaById = <String, List<StoredMedia>>{};
    for (final m in mediaRows) {
      mediaById.putIfAbsent(m['feedback_id']! as String, () => []).add(StoredMedia.fromMap(m));
    }
    return [
      for (final row in rows)
        FeedbackEntry(
          id: row['id']! as String,
          ownerEmail: row['o_email']! as String,
          ownerName: row['o_name']! as String,
          reporter: Reporter(
            name: row['r_name']! as String,
            email: row['r_email']! as String,
            phone: row['r_phone']! as String,
          ),
          title: row['title']! as String,
          category: BugCategory.fromName(row['category']! as String),
          severity: BugSeverity.fromName(row['severity']! as String),
          description: row['description']! as String,
          deviceInfo: row['device_info']! as String,
          createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at']! as int),
          media: mediaById[row['id']] ?? const [],
        ),
    ];
  }

  /// Deletes an entry (media rows cascade) and drops reporters that no
  /// longer have any feedback. Returns the media that belonged to it.
  Future<List<StoredMedia>> deleteFeedback(String id) async {
    final db = await database;
    return db.transaction((txn) async {
      final media = (await txn.query('feedback_media', where: 'feedback_id = ?', whereArgs: [id]))
          .map(StoredMedia.fromMap)
          .toList();
      await txn.delete('feedback', where: 'id = ?', whereArgs: [id]);
      await txn.rawDelete(
        'DELETE FROM reporters WHERE id NOT IN (SELECT DISTINCT reporter_id FROM feedback)',
      );
      return media;
    });
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
