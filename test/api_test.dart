import 'dart:convert';

import 'package:agenda_instrutor_flutter/config.dart';
import 'package:agenda_instrutor_flutter/models/modelos.dart';
import 'package:agenda_instrutor_flutter/services/api_service.dart';
import 'package:agenda_instrutor_flutter/services/perfil_service.dart';
import 'package:agenda_instrutor_flutter/services/veiculos_service.dart';
import 'package:agenda_instrutor_flutter/utils/erros.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response json(Object corpo, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(corpo)), status);

void main() {
  test('envia apikey e token e converte o JSON em objeto Dart', () async {
    late http.Request enviada;
    final api = ApiService(
      cliente: MockClient((req) async {
        enviada = req;
        return json([
          {'id': 'u1', 'role': 'instructor', 'nome': 'João', 'telefone': null, 'cidade_id': null},
        ]);
      }),
    )..token = (() => 'tok');

    final perfil = await PerfilService(api).meuPerfil('u1');

    expect(perfil.nome, 'João');
    expect(perfil.ehInstrutor, isTrue);
    expect(enviada.method, 'GET');
    expect(enviada.url.path, '/rest/v1/profiles');
    expect(enviada.url.queryParameters['id'], 'eq.u1');
    expect(enviada.headers['apikey'], Config.supabaseKey);
    expect(enviada.headers['Authorization'], 'Bearer tok');
  });

  test('renova o token vencido e repete a requisição', () async {
    var token = 'velho';
    var chamadas = 0;
    final api = ApiService(
      cliente: MockClient((req) async {
        chamadas++;
        return req.headers['Authorization'] == 'Bearer novo'
            ? http.Response('[]', 200)
            : http.Response('{"message":"JWT expired"}', 401);
      }),
    )
      ..token = (() => token)
      ..renovarToken = () async {
        token = 'novo';
        return true;
      };

    expect(await api.get('/rest/v1/bookings'), isEmpty);
    expect(chamadas, 2);
  });

  test('falha de rede vira erro de conexão', () async {
    final api = ApiService(cliente: MockClient((_) => throw http.ClientException('offline')));
    expect(
      () => api.get('/rest/v1/bookings'),
      throwsA(isA<ErroApp>().having((e) => e.tipo, 'tipo', TipoErro.conexao)),
    );
  });

  test('status 404 e 500 viram mensagens para o usuário', () async {
    for (final status in [404, 500]) {
      final api = ApiService(cliente: MockClient((_) async => http.Response('', status)));
      await expectLater(
        api.get('/rest/v1/bookings'),
        throwsA(isA<ErroApp>().having((e) => e.tipo, 'tipo', TipoErro.servico)),
      );
    }
  });

  test('JSON fora do formato esperado não derruba o app', () async {
    final api = ApiService(
      cliente: MockClient((_) async => json([
            {'id': 123, 'nome': null},
          ])),
    );
    await expectLater(
      PerfilService(api).meuPerfil('u1'),
      throwsA(same(ErroApp.respostaInesperada)),
    );
  });

  test('veículos: POST cria, PUT grava o registro inteiro e DELETE remove', () async {
    final enviadas = <http.Request>[];
    final api = ApiService(
      cliente: MockClient((req) async {
        enviadas.add(req);
        return json(
          [
            {
              'id': 'v1',
              'modelo': 'Onix',
              'categoria': 'B',
              'ano': 2022,
              'detalhes': null,
              'fotos': ['u1/v1/foto.jpg'],
              'criado_em': '2026-11-28T12:00:00Z',
            },
          ],
          req.method == 'POST' ? 201 : 200,
        );
      }),
    );
    final veiculos = VeiculosService(api);

    final criado = await veiculos.criar('u1', const Veiculo(modelo: 'Onix', categoria: 'B', ano: 2022));
    await veiculos.atualizar('u1', criado.copiarCom(modelo: 'Onix Plus', ano: 2023));
    await veiculos.excluir(criado.id!);

    expect(enviadas.map((r) => r.method), ['POST', 'PUT', 'DELETE']);
    expect(jsonDecode(enviadas[0].body)['instructor_id'], 'u1');

    final put = jsonDecode(enviadas[1].body) as Map<String, dynamic>;
    expect(enviadas[1].url.queryParameters['id'], 'eq.v1');
    expect(put, {
      'id': 'v1',
      'instructor_id': 'u1',
      'modelo': 'Onix Plus',
      'categoria': 'B',
      'ano': 2023,
      'detalhes': null,
      'fotos': ['u1/v1/foto.jpg'],
      'criado_em': '2026-11-28T12:00:00Z',
    });

    expect(enviadas[2].url.queryParameters['id'], 'eq.v1');
  });
}
