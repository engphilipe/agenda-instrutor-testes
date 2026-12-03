import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

import '../config.dart';
import '../models/documento.dart';
import '../utils/erros.dart';
import '../utils/validadores.dart';
import 'api_service.dart';

/// Envio e consulta dos documentos do instrutor no Supabase Storage.
///
/// - Upload: `POST /storage/v1/object/<bucket>/<caminho>` em
///   `multipart/form-data` (campo `arquivo`), com Dio para acompanhar o
///   progresso (`onSendProgress`).
/// - Listar, abrir e excluir: requisições JSON comuns pelo [ApiService].
///
/// Todas as requisições levam `Authorization: Bearer <token>`. O servidor só
/// aceita arquivos na pasta do próprio usuário (`<id do usuário>/...`), PDF,
/// PNG ou JPG, até 5 MB; qualquer outra coisa volta como erro 4xx.
class DocumentosService {
  DocumentosService(this._api, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: Config.timeout,
              receiveTimeout: const Duration(seconds: 30),
              sendTimeout: const Duration(minutes: 2),
            ),
          );

  static const bucket = 'instructor-documents';

  final ApiService _api;
  final Dio _dio;

  /// Pasta das entregas deste app dentro da pasta do usuário.
  static String pasta(String usuarioId) => '$usuarioId/entregas/';

  /// GET da lista de documentos enviados (mais recentes primeiro).
  Future<List<Documento>> listar(String usuarioId) async {
    final prefixo = pasta(usuarioId);
    final json = await _api.post(
      '/storage/v1/object/list/$bucket',
      corpo: {
        'prefix': prefixo,
        'limit': 100,
        'offset': 0,
        'sortBy': {'column': 'created_at', 'order': 'desc'},
      },
    );
    return ApiService.converter(
      () => [
        for (final item in json as List)
          // Itens sem id são subpastas.
          if ((item as Map)['id'] != null) Documento.fromJson(item.cast(), prefixo),
      ],
    );
  }

  /// Envia o arquivo. [aoEnviar] recebe os bytes enviados e o total.
  Future<Documento> enviar({
    required String usuarioId,
    required ArquivoSelecionado arquivo,
    void Function(int enviados, int total)? aoEnviar,
  }) => enviarPara(
    caminho:
        '${pasta(usuarioId)}${DateTime.now().millisecondsSinceEpoch}_'
        '${nomeSeguro(arquivo.nome)}',
    arquivo: arquivo,
    aoEnviar: aoEnviar,
  );

  /// Envia para um caminho específico do bucket. Exposto para os testes e para
  /// demonstrar o 403: o servidor recusa caminhos fora da pasta do usuário.
  Future<Documento> enviarPara({
    required String caminho,
    required ArquivoSelecionado arquivo,
    void Function(int enviados, int total)? aoEnviar,
  }) async {
    // Validação no app (o servidor valida de novo).
    final invalido = validarArquivo(arquivo);
    if (invalido != null) throw ErroApp(invalido, tipo: TipoErro.validacao);

    await _postMultipart(caminho, arquivo, aoEnviar);
    final nomeNoServidor = caminho.substring(caminho.lastIndexOf('/') + 1);
    return Documento(
      caminho: caminho,
      nome: Documento.nomeOriginal(nomeNoServidor),
      tamanho: arquivo.tamanho,
      tipoMime: arquivo.tipoMime!,
      enviadoEm: DateTime.now(),
    );
  }

  /// Link temporário (5 min) para abrir o arquivo privado.
  Future<Uri> linkParaAbrir(Documento documento) async {
    final json = await _api.post('/storage/v1/object/sign/$bucket/${documento.caminho}', corpo: {'expiresIn': 300});
    final relativo = ApiService.converter(() => (json as Map)['signedURL'] as String);
    return Uri.parse('${Config.supabaseUrl}/storage/v1$relativo');
  }

  /// DELETE do arquivo no servidor (`DELETE /storage/v1/object/<bucket>` com a
  /// lista de caminhos no corpo).
  Future<void> excluir(Documento documento) async {
    final json = await _api.delete(
      '/storage/v1/object/$bucket',
      corpo: {
        'prefixes': [documento.caminho],
      },
    );
    // O Storage devolve os arquivos removidos; lista vazia = nada foi apagado
    // (arquivo de outro usuário ou já removido).
    if (json is List && json.isEmpty) throw ErroApp.naoEncontrado;
  }

  Future<void> _postMultipart(
    String caminho,
    ArquivoSelecionado arquivo,
    void Function(int, int)? aoEnviar, {
    bool podeRenovar = true,
  }) async {
    final token = _api.token?.call();
    // O FormData é montado a cada tentativa: um corpo multipart não pode ser
    // reenviado. O Content-Type (com o boundary) é definido pelo próprio Dio.
    final formulario = FormData.fromMap({
      'cacheControl': '3600',
      'arquivo': MultipartFile.fromBytes(
        arquivo.bytes!,
        filename: arquivo.nome,
        contentType: DioMediaType.parse(arquivo.tipoMime!),
      ),
    });

    final Response<Object?> resposta;
    try {
      resposta = await _dio.post<Object?>(
        '${Config.supabaseUrl}/storage/v1/object/$bucket/$caminho',
        data: formulario,
        options: Options(
          headers: {'apikey': Config.supabaseKey, if (token != null) 'Authorization': 'Bearer $token'},
          responseType: ResponseType.json,
          // Todos os status chegam aqui; o tratamento é feito abaixo.
          validateStatus: (_) => true,
        ),
        onSendProgress: aoEnviar,
      );
    } on DioException catch (e) {
      throw switch (e.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => ErroApp.tempoEsgotado,
        _ => ErroApp.conexao,
      };
    }

    final corpo = resposta.data;
    final status = statusEfetivo(resposta.statusCode ?? 0, corpo);
    // 200 OK: arquivo salvo.
    if (status >= 200 && status < 300) return;

    // 401: token vencido → renova uma vez e envia de novo.
    final renovar = _api.renovarToken;
    if (status == 401 && token != null && podeRenovar && renovar != null && await renovar()) {
      return _postMultipart(caminho, arquivo, aoEnviar, podeRenovar: false);
    }
    // Detalhe técnico só no log (status e corpo; nunca o token).
    debugPrint('Upload recusado: HTTP ${resposta.statusCode} (efetivo $status) $corpo');
    throw erroDoUpload(status, corpo);
  }

  /// `Relatório Final (v2).pdf` → `Relatorio_Final_v2.pdf` (o Storage só aceita
  /// alguns caracteres no caminho).
  static String nomeSeguro(String nome) {
    const acentos = {
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ã': 'a',
      'ä': 'a',
      'é': 'e',
      'ê': 'e',
      'è': 'e',
      'í': 'i',
      'ì': 'i',
      'ó': 'o',
      'ô': 'o',
      'õ': 'o',
      'ò': 'o',
      'ú': 'u',
      'ù': 'u',
      'ü': 'u',
      'ç': 'c',
      'ñ': 'n',
    };
    final semAcento = nome.split('').map((c) {
      final minuscula = c.toLowerCase();
      final troca = acentos[minuscula];
      if (troca == null) return c;
      return c == minuscula ? troca : troca.toUpperCase();
    }).join();
    final limpo = semAcento
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'_(?=\.)'), '');
    return limpo.isEmpty || limpo.startsWith('.') ? 'documento$limpo' : limpo;
  }
}
