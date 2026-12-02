class ApiException implements Exception {
  final int code;
  final String message;
  final dynamic data;

  const ApiException(this.code, this.message, {this.data});

  @override
  String toString() => message;
}
