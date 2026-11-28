import '../models/veiculo.dart';
import '../utils/erros.dart';
import 'api_service.dart';

/// CRUD dos veículos do instrutor na API (tabela `instructor_vehicles`).
class VeiculosService {
  VeiculosService(this._api);

  final ApiService _api;

  /// GET — lista os veículos do instrutor.
  Future<Consulta<List<Veiculo>>> listar(String instrutorId) async {
    final consulta = await _api.getComCache('/rest/v1/instructor_vehicles', query: {
      'select': 'id,modelo,categoria,ano,detalhes',
      'instructor_id': 'eq.$instrutorId',
      'order': 'criado_em',
    });
    return consulta.map((json) => ApiService.lista(json, Veiculo.fromJson));
  }

  /// POST — cadastra um veículo e devolve o registro criado (201 Created).
  Future<Veiculo> criar(String instrutorId, Veiculo veiculo) async {
    final json = await _api.post(
      '/rest/v1/instructor_vehicles',
      query: {'select': 'id,modelo,categoria,ano,detalhes'},
      cabecalhos: const {'Prefer': 'return=representation'},
      corpo: {...veiculo.toJson(), 'instructor_id': instrutorId},
    );
    return ApiService.converter(() => ApiService.lista(json, Veiculo.fromJson).single);
  }

  /// PATCH — altera um veículo.
  Future<Veiculo> atualizar(Veiculo veiculo) async {
    final json = await _api.patch(
      '/rest/v1/instructor_vehicles',
      query: {'id': 'eq.${veiculo.id}', 'select': 'id,modelo,categoria,ano,detalhes'},
      corpo: veiculo.toJson(),
    );
    final lista = ApiService.lista(json, Veiculo.fromJson);
    // Nenhuma linha alterada: o veículo foi removido em outro aparelho.
    if (lista.isEmpty) throw ErroApp.naoEncontrado;
    return lista.single;
  }

  /// DELETE — remove um veículo.
  Future<void> excluir(String veiculoId) =>
      _api.delete('/rest/v1/instructor_vehicles', query: {'id': 'eq.$veiculoId'});
}
