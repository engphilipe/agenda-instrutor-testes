/// Tokens da sessão do Supabase Auth (persistidos no aparelho).
class SessaoAuth {
  const SessaoAuth({
    required this.accessToken,
    required this.refreshToken,
    required this.expiraEm,
    required this.usuarioId,
    required this.email,
  });

  factory SessaoAuth.fromAuthResponse(Map<String, dynamic> j) {
    final usuario = j['user'] as Map<String, dynamic>;
    return SessaoAuth(
      accessToken: j['access_token'] as String,
      refreshToken: j['refresh_token'] as String,
      expiraEm: DateTime.now().add(Duration(seconds: j['expires_in'] as int)),
      usuarioId: usuario['id'] as String,
      email: usuario['email'] as String? ?? '',
    );
  }

  factory SessaoAuth.fromJson(Map<String, dynamic> j) => SessaoAuth(
        accessToken: j['accessToken'] as String,
        refreshToken: j['refreshToken'] as String,
        expiraEm: DateTime.parse(j['expiraEm'] as String),
        usuarioId: j['usuarioId'] as String,
        email: j['email'] as String,
      );

  final String accessToken;
  final String refreshToken;
  final DateTime expiraEm;
  final String usuarioId;
  final String email;

  bool get expirada =>
      DateTime.now().isAfter(expiraEm.subtract(const Duration(minutes: 1)));

  Map<String, String> toJson() => {
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'expiraEm': expiraEm.toIso8601String(),
        'usuarioId': usuarioId,
        'email': email,
      };
}
