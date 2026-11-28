import '../models/veiculo.dart';
import '../utils/erros.dart';
import 'api_service.dart';

/// CRUD dos veículos do instrutor na API (tabela `instructor_vehicles`):
/// GET lista, POST cadastra, PUT atualiza e DELETE remove.
class VeiculosService {
  VeiculosService(this._api);

  final ApiService _api;

  static const _colunas = 'id,modelo,categoria,ano,detalhes,fotos,criado_em';

  /// GET — lista os veículos (com cópia no aparelho para ver sem internet).
  Future<Consulta<List<Veiculo>>> listar(String instrutorId) async {
    final consulta = await _api.getComCache('/rest/v1/instructor_vehicles', query: {
      'select': _colunas,
      'instructor_id': 'eq.$instrutorId',
      'order': 'criado_em',
    });
    return consulta.map((json) => ApiService.lista(json, Veiculo.fromJson));
  }

  /// POST — cadastra um veículo e devolve o registro criado (201 Created).
  Future<Veiculo> criar(String instrutorId, Veiculo veiculo) async {
    final json = await _api.post(
      '/rest/v1/instructor_vehicles',
      query: {'select': _colunas},
      cabecalhos: const {'Prefer': 'return=representation'},
      corpo: {...veiculo.toJson(), 'instructor_id': instrutorId},
    );
    return ApiService.converter(() => ApiService.lista(json, Veiculo.fromJson).single);
  }

  /// PUT — grava o veículo inteiro no lugar do anterior.
  Future<Veiculo> atualizar(String instrutorId, Veiculo veiculo) async {
    final json = await _api.put(
      '/rest/v1/instructor_vehicles',
      query: {'id': 'eq.${veiculo.id}', 'select': _colunas},
      corpo: veiculo.toJsonCompleto(instrutorId),
    );
    final lista = ApiService.lista(json, Veiculo.fromJson);
    if (lista.isEmpty) throw ErroApp.naoEncontrado;
    return lista.single;
  }

  /// DELETE — remove um veículo.
  Future<void> excluir(String veiculoId) =>
      _api.delete('/rest/v1/instructor_vehicles', query: {'id': 'eq.$veiculoId'});
}
