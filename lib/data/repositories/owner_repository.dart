import '../db/database_service.dart';
import '../models/models.dart';

sealed class OwnershipResult {
  const OwnershipResult();
}

class OwnershipGranted extends OwnershipResult {
  const OwnershipGranted(this.owner, {required this.newlyRegistered});
  final DeviceOwner owner;
  final bool newlyRegistered;
}

class OwnershipDenied extends OwnershipResult {
  const OwnershipDenied(this.owner);

  /// The account that actually owns this device.
  final DeviceOwner owner;
}

/// Decides who the device owner is. The first Google account that signs in
/// claims the device; every other account is rejected. Signing out never
/// clears the owner record.
class OwnerRepository {
  OwnerRepository(this._db, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DatabaseService _db;
  final DateTime Function() _clock;

  Future<DeviceOwner?> currentOwner() => _db.getOwner();

  Future<OwnershipResult> claimOrVerify(AppUser user) async {
    final candidate = DeviceOwner.fromUser(user, _clock());
    final stored = await _db.registerOwnerIfAbsent(candidate);
    if (identical(stored, candidate)) {
      return OwnershipGranted(stored, newlyRegistered: true);
    }
    if (stored.uid != user.uid) return OwnershipDenied(stored);

    // Same owner signing in again: keep name / photo in sync with Google.
    if (stored.displayName != user.displayName ||
        stored.photoUrl != user.photoUrl ||
        stored.email != user.email) {
      final updated = DeviceOwner(
        uid: stored.uid,
        email: user.email,
        displayName: user.displayName,
        photoUrl: user.photoUrl,
        registeredAt: stored.registeredAt,
      );
      await _db.updateOwnerProfile(updated);
      return OwnershipGranted(updated, newlyRegistered: false);
    }
    return OwnershipGranted(stored, newlyRegistered: false);
  }
}
