import 'dart:convert';

import 'package:agenda_instrutor_flutter/config.dart';
import 'package:agenda_instrutor_flutter/services/api_service.dart';
import 'package:agenda_instrutor_flutter/utils/erros.dart';
import 'package:agenda_instrutor_flutter/models/modelos.dart';
import 'package:agenda_instrutor_flutter/services/busca_service.dart';
import 'package:agenda_instrutor_flutter/services/perfil_service.dart';
import 'package:agenda_instrutor_flutter/services/veiculos_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('envia apikey e token, e filtra instrutores pela categoria', () async {
    late http.Request enviada;
    final api = ApiService(
      cliente: MockClient((req) async {
        enviada = req;
        return http.Response.bytes(
          utf8.encode(jsonEncode([
            {'id': 'i1', 'nome': 'João', 'categorias_cnh': ['B'], 'nota_media': 4.5},
          ])),
          200,
        );
      }),
    )..token = (() => 'tok');

    final lista = await BuscaService(api).instrutores(categoria: 'B', nome: 'jo');

    expect(lista.single.nome, 'João');
    expect(enviada.url.path, '/rest/v1/instrutores_publicos');
    expect(enviada.url.queryParameters['categorias_cnh'], 'cs.{B}');
    expect(enviada.url.queryParameters['nome'], 'ilike.*jo*');
    expect(enviada.url.queryParameters.containsKey('cidades_slugs'), isFalse);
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
      () => api.get('/rest/v1/cidades'),
      throwsA(isA<ErroApp>().having((e) => e.tipo, 'tipo', TipoErro.conexao)),
    );
  });

  test('status 404 e 500 viram mensagens para o usuário', () async {
    for (final (status, tipo) in [(404, TipoErro.servico), (500, TipoErro.servico)]) {
      final api = ApiService(cliente: MockClient((_) async => http.Response('', status)));
      await expectLater(
        api.get('/rest/v1/cidades'),
        throwsA(isA<ErroApp>().having((e) => e.tipo, 'tipo', tipo)),
      );
    }
  });

  test('JSON fora do formato esperado não derruba o app', () async {
    final api = ApiService(
      cliente: MockClient((_) async => http.Response('[{"id":"texto-no-lugar-de-numero"}]', 200)),
    );
    await expectLater(
      PerfilService(api).buscarCidades('sao'),
      throwsA(same(ErroApp.respostaInesperada)),
    );
  });

  test('endereço: PUT grava o registro inteiro e DELETE remove', () async {
    final enviadas = <http.Request>[];
    final api = ApiService(
      cliente: MockClient((req) async {
        enviadas.add(req);
        return http.Response('[]', 200);
      }),
    );
    final perfis = PerfilService(api);
    const cidade = Cidade(id: 1, nome: 'São Paulo', uf: 'SP', slug: 'sao-paulo-sp');

    await perfis.salvarEndereco(
      'u1',
      const Endereco(cep: '01310100', logradouro: 'Av. Paulista', numero: '1000', bairro: 'Bela Vista', cidade: cidade),
    );
    await perfis.excluirEndereco('u1');

    final (put, delete) = (enviadas[0], enviadas[1]);
    expect(put.method, 'PUT');
    expect(put.url.queryParameters['profile_id'], 'eq.u1');
    final corpo = jsonDecode(put.body) as Map<String, dynamic>;
    expect(corpo.keys, containsAll(['profile_id', 'cep', 'logradouro', 'numero', 'complemento', 'bairro', 'cidade_id']));
    expect(delete.method, 'DELETE');
    expect(delete.url.path, '/rest/v1/student_addresses');
  });

  test('veículos: POST cria, PATCH altera e DELETE remove', () async {
    final enviadas = <http.Request>[];
    final api = ApiService(
      cliente: MockClient((req) async {
        enviadas.add(req);
        return http.Response.bytes(
          utf8.encode(jsonEncode([
            {'id': 'v1', 'modelo': 'Onix', 'categoria': 'B', 'ano': 2022, 'detalhes': null},
          ])),
          req.method == 'POST' ? 201 : 200,
        );
      }),
    );
    final veiculos = VeiculosService(api);

    final criado = await veiculos.criar('u1', const Veiculo(modelo: 'Onix', categoria: 'B', ano: 2022));
    await veiculos.atualizar(Veiculo(id: criado.id, modelo: 'Onix Plus', categoria: 'B'));
    await veiculos.excluir(criado.id!);

    expect(enviadas.map((r) => r.method), ['POST', 'PATCH', 'DELETE']);
    expect(jsonDecode(enviadas[0].body)['instructor_id'], 'u1');
    expect(enviadas[2].url.queryParameters['id'], 'eq.v1');
  });
}
