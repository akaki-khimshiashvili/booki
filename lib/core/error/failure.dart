// lib/core/error/failure.dart
class AppFailure {
  final String message;
  final String? code;
  const AppFailure(this.message, {this.code});
}
