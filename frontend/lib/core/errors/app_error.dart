class AppError implements Exception {
  AppError(this.message, {this.code = 'APP_ERROR'});

  final String code;
  final String message;

  @override
  String toString() => message;
}
