import '../models/modelos.dart';
import '../utils/grade.dart';
import '../utils/tempo.dart';
import 'api_service.dart';

/// Agenda, perfil profissional e cidades atendidas do instrutor logado.
class AgendaService {
  AgendaService(this._api);

  final ApiService _api;

  /// GET /availability_rules — semana padrão.
  Future<Consulta<List<Regra>>> regras(String instrutorId) async {
    final consulta = await _api.getComCache('/rest/v1/availability_rules', query: {
      'select': 'dia_semana,hora_inicio,hora_fim',
      'instructor_id': 'eq.$instrutorId',
    });
    return consulta.map((json) => ApiService.lista(json, Regra.fromJson));
  }

  /// GET /availability_exceptions — dias com horário aberto ou fechado fora da semana padrão.
  Future<Consulta<List<Excecao>>> excecoes(String instrutorId, DateTime de, DateTime ate) async {
    final consulta = await _api.getComCache('/rest/v1/availability_exceptions', query: {
      'select': 'data,hora_inicio,hora_fim,tipo',
      'instructor_id': 'eq.$instrutorId',
      'and': '(data.gte.${dataIso(de)},data.lte.${dataIso(ate)})',
    });
    return consulta.map((json) => ApiService.lista(json, Excecao.fromJson));
  }

  /// POST /rpc/definir_regras_semanais — substitui a semana padrão inteira em
  /// uma transação no banco.
  Future<void> salvarSemana(Map<int, Set<int>> semana) => _api.rpc('definir_regras_semanais', {
        'p_regras': regrasDaSemana(semana).map((r) => r.toJson()).toList(),
      });

  /// GET /instructors com as cidades atendidas embutidas.
  Future<Consulta<PerfilProfissional>> perfilProfissional(String instrutorId) async {
    final consulta = await _api.getComCache('/rest/v1/instructors', query: {
      'select': '*,instructor_cidades(cidades(id,nome,uf,slug))',
      'profile_id': 'eq.$instrutorId',
    });
    return consulta.map(
      (json) => ApiService.converter(() => ApiService.lista(json, PerfilProfissional.fromJson).single),
    );
  }

  /// PATCH /instructors — altera os dados profissionais.
  Future<void> salvarPerfilProfissional(String instrutorId, PerfilProfissional perfil) async {
    await _api.patch(
      '/rest/v1/instructors',
      query: {'profile_id': 'eq.$instrutorId'},
      corpo: perfil.toJson(),
    );
    // A busca do aluno procura nas cidades atendidas: a principal também precisa estar lá.
    if (perfil.cidadeId != null) await adicionarCidade(instrutorId, perfil.cidadeId!);
  }

  /// POST /instructor_cidades — passa a atender mais uma cidade (repetida é ignorada).
  Future<void> adicionarCidade(String instrutorId, int cidadeId) => _api.post(
        '/rest/v1/instructor_cidades',
        query: {'on_conflict': 'instructor_id,cidade_id'},
        cabecalhos: const {'Prefer': 'resolution=ignore-duplicates'},
        corpo: {'instructor_id': instrutorId, 'cidade_id': cidadeId},
      );

  /// DELETE /instructor_cidades — deixa de atender uma cidade.
  Future<void> removerCidade(String instrutorId, int cidadeId) => _api.delete(
        '/rest/v1/instructor_cidades',
        query: {'instructor_id': 'eq.$instrutorId', 'cidade_id': 'eq.$cidadeId'},
      );
}
