import '../utils/grade.dart';
import '../utils/tempo.dart';
import 'api_service.dart';

/// Horários de atendimento do instrutor logado.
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
}
