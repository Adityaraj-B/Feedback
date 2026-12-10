import 'package:equatable/equatable.dart';

/// A Google account that is signed in through Firebase.
class AppUser extends Equatable {
  const AppUser({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoUrl,
  });

  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;

  @override
  List<Object?> get props => [uid, email, displayName, photoUrl];
}

/// The device owner: the first Google account that signed in on this device.
class DeviceOwner extends Equatable {
  const DeviceOwner({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoUrl,
    required this.registeredAt,
  });

  factory DeviceOwner.fromUser(AppUser user, DateTime at) => DeviceOwner(
        uid: user.uid,
        email: user.email,
        displayName: user.displayName,
        photoUrl: user.photoUrl,
        registeredAt: at,
      );

  factory DeviceOwner.fromMap(Map<String, Object?> map) => DeviceOwner(
        uid: map['uid']! as String,
        email: map['email']! as String,
        displayName: map['display_name']! as String,
        photoUrl: map['photo_url'] as String?,
        registeredAt:
            DateTime.fromMillisecondsSinceEpoch(map['registered_at']! as int),
      );

  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;
  final DateTime registeredAt;

  Map<String, Object?> toMap() => {
        'uid': uid,
        'email': email,
        'display_name': displayName,
        'photo_url': photoUrl,
        'registered_at': registeredAt.millisecondsSinceEpoch,
      };

  String get label => '$displayName <$email>';

  @override
  List<Object?> get props => [uid, email, displayName, photoUrl, registeredAt];
}

/// The person submitting feedback (not necessarily the device owner).
class Reporter extends Equatable {
  const Reporter({required this.name, required this.email, required this.phone});

  final String name;
  final String email;
  final String phone;

  @override
  List<Object?> get props => [name, email, phone];
}

enum BugSeverity {
  low('Low'),
  medium('Medium'),
  high('High'),
  critical('Critical');

  const BugSeverity(this.label);
  final String label;

  static BugSeverity fromName(String name) =>
      values.firstWhere((s) => s.name == name, orElse: () => BugSeverity.medium);
}

enum BugCategory {
  crash('Crash'),
  ui('UI / Layout'),
  performance('Performance'),
  functionality('Functionality'),
  other('Other');

  const BugCategory(this.label);
  final String label;

  static BugCategory fromName(String name) =>
      values.firstWhere((c) => c.name == name, orElse: () => BugCategory.other);
}

enum MediaKind { image, video }

/// A file picked on the Media screen, still living in the app cache.
class PickedMedia extends Equatable {
  const PickedMedia({
    required this.localPath,
    required this.fileName,
    required this.mimeType,
    required this.kind,
    required this.sizeBytes,
  });

  final String localPath;
  final String fileName;
  final String mimeType;
  final MediaKind kind;
  final int sizeBytes;

  @override
  List<Object?> get props => [localPath, fileName, mimeType, kind, sizeBytes];
}

/// A media file that was copied to shared storage and linked to an entry.
class StoredMedia extends Equatable {
  const StoredMedia({
    required this.fileName,
    required this.mimeType,
    required this.kind,
    required this.uri,
    required this.publicPath,
  });

  factory StoredMedia.fromMap(Map<String, Object?> map) => StoredMedia(
        fileName: map['file_name']! as String,
        mimeType: map['mime_type']! as String,
        kind: MediaKind.values.byName(map['kind']! as String),
        uri: map['uri']! as String,
        publicPath: map['public_path']! as String,
      );

  final String fileName;
  final String mimeType;
  final MediaKind kind;

  /// content:// URI returned by MediaStore.
  final String uri;

  /// Human readable location, e.g. `Download/Feedback/Media/img.jpg`.
  final String publicPath;

  Map<String, Object?> toMap(String feedbackId) => {
        'feedback_id': feedbackId,
        'file_name': fileName,
        'mime_type': mimeType,
        'kind': kind.name,
        'uri': uri,
        'public_path': publicPath,
      };

  @override
  List<Object?> get props => [fileName, mimeType, kind, uri, publicPath];
}

/// A persisted feedback submission joined with its reporter and media.
class FeedbackEntry extends Equatable {
  const FeedbackEntry({
    required this.id,
    required this.ownerEmail,
    required this.ownerName,
    required this.reporter,
    required this.title,
    required this.category,
    required this.severity,
    required this.description,
    required this.deviceInfo,
    required this.createdAt,
    required this.media,
  });

  final String id;
  final String ownerEmail;
  final String ownerName;
  final Reporter reporter;
  final String title;
  final BugCategory category;
  final BugSeverity severity;
  final String description;
  final String deviceInfo;
  final DateTime createdAt;
  final List<StoredMedia> media;

  @override
  List<Object?> get props => [
        id,
        ownerEmail,
        ownerName,
        reporter,
        title,
        category,
        severity,
        description,
        deviceInfo,
        createdAt,
        media,
      ];
}
