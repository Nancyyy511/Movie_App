/// The ONE error type that leaves the data layer.
///
/// Repositories catch whatever a data source throws (HTTP errors, JSON
/// errors, timeouts...) and convert it into a [Failure] with a message that
/// is safe to show to the user. Cubits catch [Failure] and emit an error
/// state, so screens never deal with raw exceptions.
///
/// Pure Dart: usable from every layer.
class Failure implements Exception {
  const Failure(this.message, {this.cause});

  /// User-facing message.
  final String message;

  /// The original error, kept for debugging/logging.
  final Object? cause;

  @override
  String toString() =>
      'Failure($message${cause == null ? '' : ', cause: $cause'})';
}
