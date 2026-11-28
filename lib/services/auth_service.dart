import 'dart:math';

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

  /// Cria uma conta (de instrutor, por padrão). O banco cria o perfil e o
  /// registro de instrutor a partir dos metadados.
  Future<SessaoAuth> cadastrar({
    required String nome,
    required String email,
    required String senha,
    bool aluno = false,
  }) async {
    final json =
        await _api.post(
              '/auth/v1/signup',
              corpo: {
                'email': email.trim(),
                'password': senha,
                'data': {
                  'nome': nome.trim(),
                  'role': aluno ? 'student' : 'instructor',
                  'consentimento_versao': Config.versaoTermos,
                },
              },
              autenticado: false,
            )
            as Map<String, dynamic>;
    if (json['access_token'] == null) {
      // Projeto com confirmação por e-mail ligada: a conta existe, mas sem sessão.
      throw const ErroApp('Conta criada. Confirme seu e-mail e depois entre.', tipo: TipoErro.autenticacao);
    }
    return SessaoAuth.fromAuthResponse(json);
  }

  /// Conta de convidado para conhecer o app sem cadastro: o próprio app gera um
  /// e-mail e uma senha aleatórios e cria uma conta descartável.
  Future<SessaoAuth> entrarComoConvidado({bool aluno = false}) {
    final aleatorio = Random.secure();
    String sorteio(int tamanho, String letras) =>
        List.generate(tamanho, (_) => letras[aleatorio.nextInt(letras.length)]).join();
    const minusculas = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final codigo = sorteio(10, minusculas);
    return cadastrar(
      nome: aluno ? 'Aluno convidado' : 'Instrutor convidado',
      aluno: aluno,
      email: 'convidado-$codigo@$dominioConvidado',
      // Letras e números: passa na mesma regra de senha do cadastro.
      senha: '${sorteio(20, '${minusculas}ABCDEFGHIJKLMNOPQRSTUVWXYZ')}a1',
    );
  }

  /// Contas de convidado são reconhecidas por este domínio no e-mail.
  static const dominioConvidado = 'convidado.agendainstrutor.app';

  static bool ehConvidado(String email) => email.endsWith('@$dominioConvidado');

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
