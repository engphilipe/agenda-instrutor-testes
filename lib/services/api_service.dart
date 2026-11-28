import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../repositories/cache_repository.dart';
import '../utils/erros.dart';

/// Resposta de uma consulta que pode ter vindo do servidor ou, sem internet,
/// da cópia salva no SQLite.
class Consulta<T> {
  const Consulta(this.dados, {this.salvoEm});

  final T dados;

  /// Preenchido quando os dados vieram do aparelho (sem internet).
  final DateTime? salvoEm;

  bool get doAparelho => salvoEm != null;

  Consulta<R> map<R>(R Function(T dados) f) => Consulta(f(dados), salvoEm: salvoEm);
}

/// Cliente HTTP do Supabase: Auth (`/auth/v1`) e banco via PostgREST (`/rest/v1`).
///
/// Única classe do app que faz requisições. Monta os cabeçalhos, aplica timeout,
/// interpreta o status HTTP, renova o token quando ele expira e converte qualquer
/// falha em [ErroApp].
class ApiService {
  ApiService({http.Client? cliente, CacheRepository? cache})
      : _http = cliente ?? http.Client(),
        _cache = cache;

  final http.Client _http;
  final CacheRepository? _cache;

  /// Token do usuário logado (definido pela sessão).
  String? Function()? token;

  /// Id do usuário logado: separa as respostas salvas de cada conta.
  String? Function()? usuarioId;

  /// Renova o token expirado; devolve `false` se não conseguir (sessão perdida).
  Future<bool> Function()? renovarToken;

  /// GET — consultar dados.
  Future<dynamic> get(String caminho, {Map<String, Object>? query}) =>
      _enviar('GET', caminho, query: query);

  /// GET que guarda a resposta no SQLite. Sem internet, devolve a última
  /// resposta salva (se houver) em vez de falhar.
  Future<Consulta<dynamic>> getComCache(String caminho, {Map<String, Object>? query}) async {
    final usuario = usuarioId?.call();
    final chave = Uri(path: caminho, queryParameters: query).toString();
    try {
      final json = await get(caminho, query: query);
      if (_cache != null && usuario != null) {
        try {
          await _cache.salvar(usuario, chave, json);
        } catch (_) {
          // Sem espaço ou banco local indisponível: a consulta segue sem cópia.
        }
      }
      return Consulta(json);
    } on ErroApp catch (e) {
      if (e.tipo != TipoErro.conexao || _cache == null || usuario == null) rethrow;
      final salva = await _cache.ler(usuario, chave);
      if (salva == null) rethrow;
      return Consulta(salva.json, salvoEm: salva.salvoEm);
    }
  }

  /// POST — criar dados (ou chamar funções do banco).
  Future<dynamic> post(
    String caminho, {
    Object? corpo,
    Map<String, Object>? query,
    Map<String, String>? cabecalhos,
    bool autenticado = true,
  }) =>
      _enviar(
        'POST',
        caminho,
        corpo: corpo,
        query: query,
        cabecalhos: cabecalhos,
        autenticado: autenticado,
      );

  /// PUT — gravar o registro inteiro (cria ou substitui).
  Future<dynamic> put(String caminho, {required Object corpo, Map<String, Object>? query}) =>
      _enviar(
        'PUT',
        caminho,
        corpo: corpo,
        query: query,
        cabecalhos: const {'Prefer': 'return=representation'},
      );

  /// PATCH — alterar só alguns campos.
  Future<dynamic> patch(String caminho, {required Object corpo, Map<String, Object>? query}) =>
      _enviar(
        'PATCH',
        caminho,
        corpo: corpo,
        query: query,
        cabecalhos: const {'Prefer': 'return=representation'},
      );

  /// DELETE — remover dados.
  Future<void> delete(String caminho, {required Map<String, Object> query}) =>
      _enviar('DELETE', caminho, query: query);

  /// Chama uma função do banco (`/rest/v1/rpc/<nome>`).
  Future<dynamic> rpc(String funcao, Map<String, Object?> parametros) =>
      post('/rest/v1/rpc/$funcao', corpo: parametros);

  /// Converte o JSON recebido em objetos Dart. Se o servidor devolver algo fora
  /// do formato esperado (campo faltando, tipo diferente), vira [ErroApp].
  static T converter<T>(T Function() conversao) {
    try {
      return conversao();
    } on TypeError {
      throw ErroApp.respostaInesperada;
    } on FormatException {
      throw ErroApp.respostaInesperada;
    } on ArgumentError {
      throw ErroApp.respostaInesperada;
    } on StateError {
      throw ErroApp.respostaInesperada;
    }
  }

  /// Lista JSON → lista de objetos Dart.
  static List<T> lista<T>(Object? json, T Function(Map<String, dynamic>) fromJson) =>
      converter(() => [for (final item in json as List) fromJson(item as Map<String, dynamic>)]);

  Future<dynamic> _enviar(
    String metodo,
    String caminho, {
    Object? corpo,
    Map<String, Object>? query,
    Map<String, String>? cabecalhos,
    bool autenticado = true,
    bool podeRenovar = true,
  }) async {
    final uri = Uri.parse('${Config.supabaseUrl}$caminho').replace(queryParameters: query);
    final requisicao = http.Request(metodo, uri)
      ..headers.addAll({
        'apikey': Config.supabaseKey,
        'Accept': 'application/json',
        'Content-Type': 'application/json; charset=UTF-8',
        ...?cabecalhos,
      });
    final tokenAtual = autenticado ? token?.call() : null;
    if (tokenAtual != null) {
      requisicao.headers['Authorization'] = 'Bearer $tokenAtual';
    }
    if (corpo != null) requisicao.body = jsonEncode(corpo);

    final http.Response resposta;
    try {
      final enviado = await _http.send(requisicao).timeout(Config.timeout);
      resposta = await http.Response.fromStream(enviado).timeout(Config.timeout);
    } on TimeoutException {
      throw ErroApp.tempoEsgotado;
    } on http.ClientException {
      throw ErroApp.conexao;
    }

    final json = _decodificar(resposta);
    // 200 OK, 201 Created, 204 No Content…
    if (resposta.statusCode >= 200 && resposta.statusCode < 300) return json;

    // 401: token vencido. Renova uma vez e repete a requisição.
    if (resposta.statusCode == 401 &&
        tokenAtual != null &&
        podeRenovar &&
        renovarToken != null &&
        await renovarToken!()) {
      return _enviar(
        metodo,
        caminho,
        corpo: corpo,
        query: query,
        cabecalhos: cabecalhos,
        podeRenovar: false,
      );
    }
    throw erroDaResposta(resposta.statusCode, json);
  }

  static Object? _decodificar(http.Response resposta) {
    final texto = utf8.decode(resposta.bodyBytes, allowMalformed: true);
    if (texto.trim().isEmpty) return null;
    try {
      return jsonDecode(texto);
    } on FormatException {
      if (resposta.statusCode >= 500) throw ErroApp.indisponivel;
      if (resposta.statusCode < 300) throw ErroApp.respostaInesperada;
      return null;
    }
  }
}
