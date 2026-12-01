class AuthResponse {
  final String token;
  final String email;
  final String message;

  const AuthResponse({
    required this.token,
    required this.email,
    required this.message,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      token: json['token'] as String? ?? '',
      email: json['email'] as String? ?? '',
      message: json['message'] as String? ?? 'Success',
    );
  }

  factory AuthResponse.fromMessage(String message) {
    return AuthResponse(token: '', email: '', message: message);
  }
}
