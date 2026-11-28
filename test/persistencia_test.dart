import 'package:agenda_instrutor_flutter/database/app_database.dart';
import 'package:agenda_instrutor_flutter/models/aula_pendente.dart';
import 'package:agenda_instrutor_flutter/repositories/aula_pendente_repository.dart';
import 'package:agenda_instrutor_flutter/repositories/cache_repository.dart';
import 'package:agenda_instrutor_flutter/services/api_service.dart';
import 'package:agenda_instrutor_flutter/services/aulas_service.dart';
import 'package:agenda_instrutor_flutter/services/sincronizacao_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Servidor falso: `online` decide se a rede "funciona".
class ServidorFalso {
  bool online = true;
  final recebidas = <http.Request>[];
  http.Response Function(http.Request) responder = (_) => http.Response('[]', 200);

  MockClient get cliente => MockClient((req) async {
        if (!online) throw http.ClientException('sem rede');
        recebidas.add(req);
        return responder(req);
      });
}

void main() {
  sqfliteFfiInit();

  setUp(() async {
    AppDatabase.fabricaDeTeste = databaseFactoryFfi;
    await AppDatabase.fechar();
  });

  group('SQLite: aulas pendentes (CRUD local)', () {
    final repo = AulaPendenteRepository();
    final aula = AulaPendente(
      usuarioId: 'u1',
      inicio: DateTime.utc(2030, 3, 4, 12),
      alunoNome: 'Ana',
    );

    test('inserir, listar, marcar como sincronizada e excluir', () async {
      final id = await repo.inserir(aula);
      expect(id, greaterThan(0));

      var pendentes = await repo.listarPendentes('u1');
      expect(pendentes.single.alunoNome, 'Ana');
      expect(pendentes.single.sincronizado, isFalse);
      expect(await repo.listarPendentes('outro'), isEmpty);

      await repo.marcarSincronizado(id);
      expect(await repo.listarPendentes('u1'), isEmpty);

      final id2 = await repo.inserir(aula);
      await repo.excluir(id2);
      expect(await repo.listarPendentes('u1'), isEmpty);
    });
  });

  group('cópia das consultas para usar sem internet', () {
    test('com rede salva no SQLite; sem rede devolve a cópia', () async {
      final servidor = ServidorFalso()..responder = (_) => http.Response('[{"id":1}]', 200);
      final api = ApiService(cliente: servidor.cliente, cache: CacheRepository())..usuarioId = () => 'u1';

      final online = await api.getComCache('/rest/v1/bookings', query: {'student_id': 'eq.u1'});
      expect(online.doAparelho, isFalse);

      servidor.online = false;
      final offline = await api.getComCache('/rest/v1/bookings', query: {'student_id': 'eq.u1'});
      expect(offline.doAparelho, isTrue);
      expect(offline.dados, [
        {'id': 1},
      ]);
    });

    test('sem rede e sem cópia, o erro de conexão chega à tela', () async {
      final servidor = ServidorFalso()..online = false;
      final api = ApiService(cliente: servidor.cliente, cache: CacheRepository())..usuarioId = () => 'u1';
      expect(() => api.getComCache('/rest/v1/cidades'), throwsA(isA<Exception>()));
    });
  });

  group('aula lançada sem internet (offline-first)', () {
    test('fica no aparelho e é enviada quando a rede volta', () async {
      final servidor = ServidorFalso()..online = false;
      final pendentes = AulaPendenteRepository();
      final aulas = AulasService(ApiService(cliente: servidor.cliente), pendentes);
      final sincronizacao = SincronizacaoService(aulas, pendentes);

      final resultado = await aulas.lancar(
        instrutorId: 'u1',
        inicio: DateTime.utc(2030, 3, 4, 12),
        alunoNome: 'Bruno',
      );
      expect(resultado, Lancamento.guardadaNoAparelho);
      expect(await sincronizacao.pendentes('u1'), hasLength(1));

      // Ainda sem rede: continua pendente.
      expect((await sincronizacao.sincronizar('u1')).semConexao, isTrue);
      expect(await sincronizacao.pendentes('u1'), hasLength(1));

      servidor.online = true;
      final envio = await sincronizacao.sincronizar('u1');
      expect(envio.enviadas, 1);
      expect(await sincronizacao.pendentes('u1'), isEmpty);
      expect(servidor.recebidas.single.url.path, '/rest/v1/rpc/lancar_aula');
    });

    test('recusada pelo servidor guarda o motivo e não é reenviada sozinha', () async {
      final servidor = ServidorFalso()
        ..online = false
        ..responder = (_) => http.Response('{"code":"P0001","message":"HORARIO_INDISPONIVEL"}', 400);
      final pendentes = AulaPendenteRepository();
      final aulas = AulasService(ApiService(cliente: servidor.cliente), pendentes);
      final sincronizacao = SincronizacaoService(aulas, pendentes);

      await aulas.lancar(instrutorId: 'u1', inicio: DateTime.utc(2030, 3, 4, 12), alunoNome: 'Caio');
      servidor.online = true;

      expect((await sincronizacao.sincronizar('u1')).recusadas, 1);
      final recusada = (await sincronizacao.pendentes('u1')).single;
      expect(recusada.erro, contains('não está mais disponível'));

      // Próxima sincronização não insiste na recusada.
      expect((await sincronizacao.sincronizar('u1')).recusadas, 0);
      await sincronizacao.descartar(recusada);
      expect(await sincronizacao.pendentes('u1'), isEmpty);
    });
  });
}
