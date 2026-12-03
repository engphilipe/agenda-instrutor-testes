import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/sessao_auth.dart';

/// Onde os tokens da sessão ficam guardados no aparelho.
///
/// Token é credencial sensível: não vai para SharedPreferences nem para o
/// SQLite. Fica no armazenamento seguro do sistema (Keystore no Android,
/// Keychain no iOS e, no navegador, cifrado com WebCrypto).
abstract class TokenStorage {
  Future<SessaoAuth?> ler();
  Future<void> salvar(SessaoAuth sessao);
  Future<void> apagar();
}

/// Implementação usada no app, sobre o `flutter_secure_storage`. A sessão é
/// gravada como um único JSON (token, refresh token, validade, id e e-mail) para
/// que leitura e escrita sejam atômicas.
class TokenStorageSeguro implements TokenStorage {
  TokenStorageSeguro([FlutterSecureStorage? armazenamento])
    : _armazenamento = armazenamento ?? const FlutterSecureStorage();

  static const _chave = 'sessao';

  final FlutterSecureStorage _armazenamento;

  @override
  Future<SessaoAuth?> ler() async {
    try {
      final salvo = await _armazenamento.read(key: _chave);
      if (salvo == null) return null;
      return SessaoAuth.fromJson(jsonDecode(salvo) as Map<String, dynamic>);
    } catch (_) {
      // Dado corrompido ou chave de cifra perdida (ex.: dados do site apagados):
      // descarta e pede login de novo.
      await apagar();
      return null;
    }
  }

  @override
  Future<void> salvar(SessaoAuth sessao) => _armazenamento.write(key: _chave, value: jsonEncode(sessao.toJson()));

  @override
  Future<void> apagar() async {
    try {
      await _armazenamento.delete(key: _chave);
    } catch (_) {
      // Nada salvo para apagar.
    }
  }
}

/// Usado nos testes (sem plugin nativo).
class TokenStorageEmMemoria implements TokenStorage {
  SessaoAuth? salvo;

  @override
  Future<SessaoAuth?> ler() async => salvo;

  @override
  Future<void> salvar(SessaoAuth sessao) async => salvo = sessao;

  @override
  Future<void> apagar() async => salvo = null;
}
