enum AppErrorKind {
  network,
  notFound,
  validation,
  conflict,
  forbidden,
  rateLimited,
  unknown,
}

/// The only error type repositories throw.
class AppException implements Exception {
  const AppException(this.kind, this.message, {this.fieldErrors = const {}});

  final AppErrorKind kind;
  final String message;
  final Map<String, String> fieldErrors;

  bool get isOffline => kind == AppErrorKind.network;

  @override
  String toString() => 'AppException(${kind.name}): $message';
}

String errorMessage(Object error) => error is AppException
    ? error.message
    : 'Something went wrong. Please try again.';
