/// Base type for recoverable, user-facing failures.
///
/// The data layer maps transport- and platform-specific exceptions into
/// [Failure]s so the presentation layer never depends on those details.
sealed class Failure {
  const Failure(this.message);

  /// Human-readable description safe to surface to the user.
  final String message;
}

/// A network or server-side failure (connectivity, non-2xx response).
final class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

/// A request that exceeded its time budget — surfaced distinctly so realtime
/// UIs can show a STALE state rather than a generic error.
final class TimeoutFailure extends Failure {
  const TimeoutFailure(super.message);
}

/// The response arrived but could not be decoded into the expected shape
/// (unexpected/renamed fields, a non-JSON error body, etc.).
final class DecodeFailure extends Failure {
  const DecodeFailure(super.message, {this.cause});

  /// The source decoder's diagnostics. Use [message] for display.
  final FormatException? cause;
}

/// The request succeeded but there is no data to show (empty list / 204).
/// Distinct from a failure so the UI can say "nothing right now", not "error".
final class NoDataFailure extends Failure {
  const NoDataFailure(super.message);
}

/// The thing asked for does not exist (404).
///
/// Its own type because the recovery is the opposite of every other network
/// failure's. A 500 or a timeout is transient — the right response is a retry
/// button. A 404 is permanent: the report was withdrawn, or the id in a
/// notification payload never named anything. Retrying that forever is a
/// button that cannot work, so callers send the user somewhere real instead.
final class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message);
}

/// An unexpected, unclassified failure.
final class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message);
}

/// An image could not be handed to the platform's photo library.
///
/// Its own type because recovery depends on what prevented the save.
final class ImageSaveFailure extends Failure {
  const ImageSaveFailure(this.reason, super.message);

  final ImageSaveFailureReason reason;
}

/// Why an [ImageSaveFailure] happened.
enum ImageSaveFailureReason {
  /// This build has no photo library to save into.
  unavailable,

  /// The OS declined the grant and can still ask on another attempt.
  permissionDenied,

  /// The OS will only grant access through the app's settings.
  permissionSettingsRequired,

  /// System policy prevents the app from obtaining photo access.
  permissionRestricted,

  /// The write itself failed.
  failed,
}

/// A LoRa radio has no free channel slot left for DPIP's own channel.
///
/// Its own type because the recovery is specific and human: DPIP never
/// overwrites a channel the user configured, so someone has to free a slot.
final class MeshChannelNoSlotFailure extends Failure {
  const MeshChannelNoSlotFailure(super.message);
}

/// A channel with DPIP's name already exists on the radio with a different key.
///
/// Left for the user to resolve on purpose: writing a channel replaces the
/// whole slot, so "fixing" it would swap their key for the published default
/// one — and a licensed radio, which strips PSKs by itself, would turn that fix
/// into an endless rewrite-and-reboot loop.
final class MeshChannelConflictFailure extends Failure {
  const MeshChannelConflictFailure(super.message);
}

/// The OS refused a permission the operation needs (Bluetooth, location…).
///
/// Distinct from other failures so a UI can guide the user to system settings
/// when the permission was permanently denied (which a plain retry can't fix).
final class PermissionDeniedFailure extends Failure {
  const PermissionDeniedFailure(super.message);
}

/// Recoverable failures at the native Widget snapshot writing boundary.
enum WidgetSnapshotFailureReason {
  unavailable,
  invalidKind,
  invalidPayload,
  appGroupUnavailable,
  writeFailed,
}

final class WidgetSnapshotFailure extends Failure {
  const WidgetSnapshotFailure(this.reason, super.message);

  final WidgetSnapshotFailureReason reason;
}

enum ReportPictureFailureReason {
  basemapCoverageOutsideVerifiedRegion,
  unavailable,
  unsupportedAbi,
  invalidInput,
  unsupportedVersion,
  unsupportedFeature,
  limitExceeded,
  renderFailed,
  disposed,
}

final class ReportPictureFailure extends Failure {
  const ReportPictureFailure(this.reason, super.message, {this.nativeStatus});

  final ReportPictureFailureReason reason;
  final int? nativeStatus;
}
