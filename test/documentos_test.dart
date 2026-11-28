import 'dart:convert';
import 'dart:typed_data';

import 'package:agenda_instrutor_flutter/config.dart';
import 'package:agenda_instrutor_flutter/database/app_database.dart';
import 'package:agenda_instrutor_flutter/models/documento.dart';
import 'package:agenda_instrutor_flutter/models/sessao_auth.dart';
import 'package:agenda_instrutor_flutter/repositories/cache_repository.dart';
import 'package:agenda_instrutor_flutter/services/api_service.dart';
import 'package:agenda_instrutor_flutter/services/auth_service.dart';
import 'package:agenda_instrutor_flutter/services/documentos_service.dart';
import 'package:agenda_instrutor_flutter/services/perfil_service.dart';
import 'package:agenda_instrutor_flutter/services/token_storage.dart';
import 'package:agenda_instrutor_flutter/state/sessao.dart';
import 'package:agenda_instrutor_flutter/utils/erros.dart';
import 'package:agenda_instrutor_flutter/utils/formatacao.dart';
import 'package:agenda_instrutor_flutter/utils/validadores.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Requisição que chegou ao servidor falso do Dio.
class Recebida {
  Recebida(this.opcoes, this.corpo);
  final RequestOptions opcoes;
  final Uint8List corpo;
  String get texto => latin1.decode(corpo);
}

/// Adaptador HTTP falso para o Dio: lê o corpo inteiro (o que dispara o
/// `onSendProgress`) e responde com o que o teste definir.
class ServidorDio implements HttpClientAdapter {
  ServidorDio(this.responder);

  final (int, Object?) Function(Recebida) responder;
  final recebidas = <Recebida>[];

  @override
  Future<ResponseBody> fetch(RequestOptions opcoes, Stream<Uint8List>? corpo, Future<void>? cancelar) async {
    final bytes = BytesBuilder();
    if (corpo != null) {
      await for (final parte in corpo) {
        bytes.add(parte);
      }
    }
    final recebida = Recebida(opcoes, bytes.takeBytes());
    recebidas.add(recebida);
    final (status, json) = responder(recebida);
    return ResponseBody.fromString(
      jsonEncode(json),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ArquivoSelecionado pdf([int tamanho = 300 * 1024]) =>
    ArquivoSelecionado.deBytes('Relatório Final.pdf', Uint8List(tamanho));

void main() {
  group('validação do arquivo', () {
    test('sem arquivo selecionado', () {
      expect(validarArquivo(null), 'Selecione um documento antes de enviar.');
    });

    test('formato fora de PDF/PNG/JPG', () {
      expect(
        validarArquivo(ArquivoSelecionado.deBytes('virus.exe', Uint8List(10))),
        'Formato não aceito. Envie PDF, PNG ou JPG.',
      );
    });

    test('acima do limite de 5 MB (sem carregar o conteúdo)', () {
      const grande = ArquivoSelecionado(nome: 'foto.jpg', tamanho: 6 * 1024 * 1024);
      expect(validarArquivo(grande), 'O arquivo tem 6 MB. O limite é 5 MB.');
    });

    test('PDF, PNG e JPG dentro do limite passam', () {
      expect(validarArquivo(pdf()), isNull);
      expect(validarArquivo(ArquivoSelecionado.deBytes('a.PNG', Uint8List(5))), isNull);
      expect(validarArquivo(ArquivoSelecionado.deBytes('b.jpeg', Uint8List(5))), isNull);
      expect(validarArquivo(ArquivoSelecionado.deBytes('c.jpg', Uint8List(Config.tamanhoMaximoDocumento))), isNull);
    });

    test('nome e tamanho exibidos', () {
      expect(formatarTamanho(532), '532 B');
      expect(formatarTamanho(49459), '48,3 KB');
      expect(formatarTamanho(5 * 1024 * 1024), '5 MB');
      expect(DocumentosService.nomeSeguro('Relatório Final (v2).pdf'), 'Relatorio_Final_v2.pdf');
      expect(Documento.nomeOriginal('1764340000000_Relatorio.pdf'), 'Relatorio.pdf');
    });
  });

  group('upload multipart (Dio)', () {
    late ApiService api;
    setUp(() => api = ApiService(cliente: MockClient((_) async => http.Response('[]', 200)))..token = () => 'tok');

    test('200: POST multipart com Authorization: Bearer e progresso', () async {
      final servidor = ServidorDio((_) => (200, {'Key': 'instructor-documents/u1/entregas/x.pdf'}));
      final service = DocumentosService(api, dio: Dio()..httpClientAdapter = servidor);
      final progresso = <double>[];

      final doc = await service.enviar(
        usuarioId: 'u1',
        arquivo: pdf(),
        aoEnviar: (enviados, total) => progresso.add(enviados / total),
      );

      final r = servidor.recebidas.single;
      expect(r.opcoes.method, 'POST');
      expect(r.opcoes.uri.path, startsWith('/storage/v1/object/instructor-documents/u1/entregas/'));
      expect(r.opcoes.uri.path, endsWith('_Relatorio_Final.pdf'));
      expect(r.opcoes.headers['Authorization'], 'Bearer tok');
      expect(r.opcoes.headers['apikey'], Config.supabaseKey);
      expect(r.opcoes.contentType, startsWith('multipart/form-data; boundary='));
      expect(r.texto, contains('name="arquivo"; filename="Relatório Final.pdf"'.replaceAll('ó', 'Ã³')));
      expect(r.texto, contains('content-type: application/pdf'));
      expect(progresso, isNotEmpty);
      expect(progresso.last, 1.0);
      expect(doc.nome, 'Relatorio_Final.pdf');
      expect(doc.tamanho, 300 * 1024);
    });

    test('não envia nada sem arquivo válido', () async {
      final servidor = ServidorDio((_) => (200, {}));
      final service = DocumentosService(api, dio: Dio()..httpClientAdapter = servidor);
      await expectLater(
        service.enviar(usuarioId: 'u1', arquivo: ArquivoSelecionado.deBytes('a.exe', Uint8List(3))),
        throwsA(isA<ErroApp>().having((e) => e.tipo, 'tipo', TipoErro.validacao)),
      );
      expect(servidor.recebidas, isEmpty);
    });

    test('401: renova o token e envia de novo', () async {
      var token = 'velho';
      api
        ..token = (() => token)
        ..renovarToken = () async {
          token = 'novo';
          return true;
        };
      final servidor = ServidorDio(
        (r) => r.opcoes.headers['Authorization'] == 'Bearer novo'
            ? (200, {'Key': 'ok'})
            : (400, {'statusCode': '403', 'error': 'Unauthorized', 'message': 'jwt expired'}),
      );
      final service = DocumentosService(api, dio: Dio()..httpClientAdapter = servidor);

      await service.enviar(usuarioId: 'u1', arquivo: pdf());
      expect(servidor.recebidas, hasLength(2));
    });

    test('401 sem renovação: sessão expirada', () async {
      final servidor = ServidorDio((_) => (401, {'message': 'Invalid JWT'}));
      final service = DocumentosService(api, dio: Dio()..httpClientAdapter = servidor);
      await expectLater(
        service.enviar(usuarioId: 'u1', arquivo: pdf()),
        throwsA(isA<ErroApp>().having((e) => e.tipo, 'tipo', TipoErro.autenticacao)),
      );
    });

    test('403: pasta de outro usuário é recusada pelo servidor', () async {
      final servidor = ServidorDio(
        (_) => (
          400,
          {'statusCode': '403', 'error': 'Unauthorized', 'message': 'new row violates row-level security policy'},
        ),
      );
      final service = DocumentosService(api, dio: Dio()..httpClientAdapter = servidor);
      await expectLater(
        service.enviarPara(caminho: 'outro-usuario/x.pdf', arquivo: pdf()),
        throwsA(
          isA<ErroApp>()
              .having((e) => e.tipo, 'tipo', TipoErro.permissao)
              .having((e) => e.codigo, 'codigo', 'SEM_PERMISSAO'),
        ),
      );
    });

    test('413: arquivo grande demais para o servidor', () async {
      final servidor = ServidorDio((_) => (413, {'statusCode': '413', 'error': 'Payload too large'}));
      final service = DocumentosService(api, dio: Dio()..httpClientAdapter = servidor);
      await expectLater(
        service.enviar(usuarioId: 'u1', arquivo: pdf()),
        throwsA(isA<ErroApp>().having((e) => e.mensagem, 'mensagem', contains('5 MB'))),
      );
    });

    test('sem internet: erro de conexão', () async {
      final dio = Dio()
        ..httpClientAdapter = ServidorDio(
          (_) => throw DioException.connectionError(requestOptions: RequestOptions(), reason: 'sem rede'),
        );
      await expectLater(
        DocumentosService(api, dio: dio).enviar(usuarioId: 'u1', arquivo: pdf()),
        throwsA(same(ErroApp.conexao)),
      );
    });
  });

  test('lista os documentos enviados (GET da pasta do usuário)', () async {
    late http.Request enviada;
    final api = ApiService(
      cliente: MockClient((req) async {
        enviada = req;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode([
              {
                'name': '1764340000000_Relatorio.pdf',
                'id': 'a1',
                'created_at': '2026-11-28T15:00:00Z',
                'metadata': {'size': 2048, 'mimetype': 'application/pdf'},
              },
              {'name': 'subpasta', 'id': null, 'created_at': null, 'metadata': null},
            ]),
          ),
          200,
        );
      }),
    )..token = () => 'tok';

    final docs = await DocumentosService(api).listar('u1');

    expect(enviada.url.path, '/storage/v1/object/list/instructor-documents');
    expect(enviada.headers['Authorization'], 'Bearer tok');
    expect(jsonDecode(enviada.body)['prefix'], 'u1/entregas/');
    expect(docs, hasLength(1));
    expect(docs.single.nome, 'Relatorio.pdf');
    expect(docs.single.caminho, 'u1/entregas/1764340000000_Relatorio.pdf');
    expect(docs.single.tamanho, 2048);
  });

  test('excluir: DELETE com o caminho no corpo', () async {
    late http.Request enviada;
    final api = ApiService(
      cliente: MockClient((req) async {
        enviada = req;
        return http.Response('[{"name": "u1/entregas/1_a.pdf"}]', 200);
      }),
    )..token = () => 'tok';
    final doc = Documento(
      caminho: 'u1/entregas/1_a.pdf',
      nome: 'a.pdf',
      tamanho: 1,
      tipoMime: 'application/pdf',
      enviadoEm: DateTime(2026),
    );
    await DocumentosService(api).excluir(doc);
    expect(enviada.method, 'DELETE');
    expect(enviada.url.path, '/storage/v1/object/instructor-documents');
    expect(jsonDecode(enviada.body), {
      'prefixes': ['u1/entregas/1_a.pdf'],
    });
  });

  test('Storage: token inválido no corpo conta como 401; 403 continua 403', () {
    // Respostas reais do Supabase Storage (HTTP 400 com o código no corpo).
    expect(statusEfetivo(400, {'statusCode': '403', 'message': 'JWS Protected Header is invalid'}), 401);
    expect(statusEfetivo(400, {'statusCode': '403', 'message': 'jwt expired'}), 401);
    expect(statusEfetivo(400, {'statusCode': '403', 'message': '"exp" claim timestamp check failed'}), 401);
    expect(statusEfetivo(400, {'statusCode': '403', 'message': 'invalid signature'}), 401);
    expect(statusEfetivo(400, {'statusCode': '403', 'message': 'new row violates row-level security policy'}), 403);
    expect(statusEfetivo(200, [1, 2]), 200);
  });

  group('token: armazenamento e logout', () {
    sqfliteFfiInit();
    setUp(() async {
      AppDatabase.fabricaDeTeste = databaseFactoryFfi;
      await AppDatabase.fechar();
    });

    Map<String, dynamic> respostaLogin(String token) => {
      'access_token': token,
      'refresh_token': 'r-$token',
      'expires_in': 3600,
      'user': {'id': 'u1', 'email': 'ana@exemplo.com'},
    };

    test('login guarda o token, requisições usam Bearer e logout apaga', () async {
      final requisicoes = <http.Request>[];
      final api = ApiService(
        cliente: MockClient((req) async {
          requisicoes.add(req);
          if (req.url.path == '/auth/v1/token') {
            return http.Response(jsonEncode(respostaLogin('abc')), 200);
          }
          if (req.url.path == '/auth/v1/logout') return http.Response('', 204);
          return http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {'id': 'u1', 'role': 'instructor', 'nome': 'Ana', 'telefone': null, 'cidade_id': null},
              ]),
            ),
            200,
          );
        }),
        cache: CacheRepository(),
      );
      final tokens = TokenStorageEmMemoria();
      final sessao = Sessao(api, AuthService(api), PerfilService(api), CacheRepository(), tokens);

      await sessao.entrar('ana@exemplo.com', 'senha123');
      expect(sessao.estado, EstadoSessao.logado);
      expect(tokens.salvo?.accessToken, 'abc');
      // Login não leva token; a consulta do perfil leva.
      expect(requisicoes.first.headers.containsKey('Authorization'), isFalse);
      expect(requisicoes[1].headers['Authorization'], 'Bearer abc');

      await sessao.sair();
      expect(tokens.salvo, isNull);
      expect(sessao.estado, EstadoSessao.deslogado);
      expect(api.token?.call(), isNull);
    });

    test('ao abrir o app, restaura a sessão salva', () async {
      final api = ApiService(
        cliente: MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(
              jsonEncode([
                {'id': 'u1', 'role': 'student', 'nome': 'Bia', 'telefone': null, 'cidade_id': null},
              ]),
            ),
            200,
          ),
        ),
      );
      final tokens = TokenStorageEmMemoria()..salvo = SessaoAuth.fromAuthResponse(respostaLogin('xyz'));
      final sessao = Sessao(api, AuthService(api), PerfilService(api), CacheRepository(), tokens);

      await sessao.restaurar();
      expect(sessao.estado, EstadoSessao.logado);
      // Conta de aluno: o app bloqueia as telas do instrutor.
      expect(sessao.perfil!.ehInstrutor, isFalse);
    });
  });
}
