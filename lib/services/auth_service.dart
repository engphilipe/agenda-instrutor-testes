import '../config.dart';
import 'api_service.dart';
import '../models/sessao_auth.dart';
import '../utils/erros.dart';

/// Cadastro, login e renovação de sessão (Supabase Auth, `/auth/v1`).
class AuthService {
  AuthService(this._api);

  final ApiService _api;

  Future<SessaoAuth> entrar(String email, String senha) async {
    final json = await _api.post(
      '/auth/v1/token',
      query: {'grant_type': 'password'},
      corpo: {'email': email.trim(), 'password': senha},
      autenticado: false,
    );
    return SessaoAuth.fromAuthResponse(json as Map<String, dynamic>);
  }

  /// O banco cria o perfil (e o registro de instrutor) a partir dos metadados.
  Future<SessaoAuth> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required bool instrutor,
  }) async {
    final json = await _api.post(
      '/auth/v1/signup',
      corpo: {
        'email': email.trim(),
        'password': senha,
        'data': {
          'nome': nome.trim(),
          'role': instrutor ? 'instructor' : 'student',
          'consentimento_versao': Config.versaoTermos,
        },
      },
      autenticado: false,
    ) as Map<String, dynamic>;
    if (json['access_token'] == null) {
      // Projeto com confirmação por e-mail ligada: a conta existe, mas sem sessão.
      throw const ErroApp(
        'Conta criada. Confirme seu e-mail e depois entre.',
        tipo: TipoErro.autenticacao,
      );
    }
    return SessaoAuth.fromAuthResponse(json);
  }

  Future<SessaoAuth> renovar(String refreshToken) async {
    final json = await _api.post(
      '/auth/v1/token',
      query: {'grant_type': 'refresh_token'},
      corpo: {'refresh_token': refreshToken},
      autenticado: false,
    );
    return SessaoAuth.fromAuthResponse(json as Map<String, dynamic>);
  }

  Future<void> sair() => _api.post('/auth/v1/logout');
}
