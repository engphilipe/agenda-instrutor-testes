import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/modelos.dart';
import '../repositories/cache_repository.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/perfil_service.dart';
import '../utils/erros.dart';

enum EstadoSessao { carregando, deslogado, logado }

/// Sessão do usuário: login, cadastro e saída. Os tokens ficam salvos no
/// aparelho com SharedPreferences (localStorage no navegador), então o usuário
/// continua logado ao fechar e abrir o app — inclusive sem internet, usando o
/// perfil salvo no SQLite.
class Sessao extends ChangeNotifier {
  Sessao(this._api, this._auth, this._perfis, this._cache) {
    _api.token = () => _sessao?.accessToken;
    _api.usuarioId = () => _sessao?.usuarioId;
    _api.renovarToken = _renovar;
  }

  static const _chave = 'sessao';

  final ApiService _api;
  final AuthService _auth;
  final PerfilService _perfis;
  final CacheRepository _cache;

  SessaoAuth? _sessao;
  Perfil? _perfil;
  EstadoSessao _estado = EstadoSessao.carregando;
  String? erroAoRestaurar;

  EstadoSessao get estado => _estado;
  Perfil? get perfil => _perfil;
  String get usuarioId => _sessao!.usuarioId;
  String get email => _sessao?.email ?? '';

  /// Abre o app com a sessão salva, se houver.
  Future<void> restaurar() async {
    final prefs = await SharedPreferences.getInstance();
    final salvo = prefs.getString(_chave);
    if (salvo == null) return _mudar(EstadoSessao.deslogado);
    try {
      _sessao = SessaoAuth.fromJson(jsonDecode(salvo) as Map<String, dynamic>);
      if (_sessao!.expirada) {
        try {
          if (!await _renovar()) return _mudar(EstadoSessao.deslogado);
        } on ErroApp catch (e) {
          // Sem internet: segue com o token antigo; ele é renovado quando a rede voltar.
          if (e.tipo != TipoErro.conexao) rethrow;
        }
      }
      _perfil = await _perfis.meuPerfil(usuarioId);
      _mudar(EstadoSessao.logado);
    } on ErroApp catch (e) {
      if (e.tipo == TipoErro.autenticacao) await _limpar();
      erroAoRestaurar = e.mensagem;
      _mudar(EstadoSessao.deslogado);
    }
  }

  Future<void> entrar(String email, String senha) async {
    await _iniciar(await _auth.entrar(email, senha));
  }

  Future<void> cadastrar({
    required String nome,
    required String email,
    required String senha,
    required bool instrutor,
  }) async {
    await _iniciar(await _auth.cadastrar(
      nome: nome,
      email: email,
      senha: senha,
      instrutor: instrutor,
    ));
  }

  /// Conta descartável para testar o app sem cadastro.
  Future<void> entrarComoConvidado({required bool instrutor}) async {
    await _iniciar(await _auth.entrarComoConvidado(instrutor: instrutor));
  }

  bool get convidado => AuthService.ehConvidado(email);

  Future<void> sair() async {
    try {
      await _auth.sair();
    } on ErroApp {
      // Sem rede: a sessão local é apagada mesmo assim.
    }
    final id = _sessao?.usuarioId;
    if (id != null) await _cache.limpar(id);
    await _limpar();
    _mudar(EstadoSessao.deslogado);
  }

  /// Atualiza o perfil exibido depois de uma edição.
  void perfilAtualizado(Perfil perfil) {
    _perfil = perfil;
    notifyListeners();
  }

  Future<void> _iniciar(SessaoAuth sessao) async {
    _sessao = sessao;
    try {
      _perfil = await _perfis.meuPerfil(sessao.usuarioId);
    } on ErroApp {
      _sessao = null;
      rethrow;
    }
    await _salvar();
    _mudar(EstadoSessao.logado);
  }

  Future<bool> _renovar() async {
    final atual = _sessao;
    if (atual == null) return false;
    try {
      _sessao = await _auth.renovar(atual.refreshToken);
      await _salvar();
      return true;
    } on ErroApp catch (e) {
      if (e.tipo == TipoErro.conexao) rethrow;
      await _limpar();
      _mudar(EstadoSessao.deslogado);
      return false;
    }
  }

  Future<void> _salvar() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chave, jsonEncode(_sessao!.toJson()));
  }

  Future<void> _limpar() async {
    _sessao = null;
    _perfil = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_chave);
  }

  void _mudar(EstadoSessao estado) {
    _estado = estado;
    notifyListeners();
  }
}
