import '../models/perfil.dart';
import 'api_service.dart';

/// Dados pessoais do usuário (tabela `profiles`).
class PerfilService {
  PerfilService(this._api);

  final ApiService _api;

  static const _colunas = 'id,role,nome,telefone,cidade_id';

  /// GET /profiles — sem internet, usa a última cópia salva no aparelho.
  Future<Perfil> meuPerfil(String id) async {
    final consulta = await _api.getComCache('/rest/v1/profiles', query: {
      'select': _colunas,
      'id': 'eq.$id',
    });
    return ApiService.converter(() => ApiService.lista(consulta.dados, Perfil.fromJson).single);
  }

  /// PATCH /profiles — altera nome e telefone.
  Future<Perfil> atualizar(Perfil perfil) async {
    final json = await _api.patch(
      '/rest/v1/profiles',
      query: {'id': 'eq.${perfil.id}', 'select': _colunas},
      corpo: perfil.toJson(),
    );
    return ApiService.converter(() => ApiService.lista(json, Perfil.fromJson).single);
  }
}
