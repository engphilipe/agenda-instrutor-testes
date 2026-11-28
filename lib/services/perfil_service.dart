import '../models/modelos.dart';
import '../utils/formatacao.dart';
import 'api_service.dart';

/// Perfil do usuário, busca de cidades e endereço do aluno.
class PerfilService {
  PerfilService(this._api);

  final ApiService _api;
  final _cidades = <int, Cidade>{};

  /// GET /cidades — busca por digitação, sem acento ("sao paulo" acha "São Paulo").
  Future<List<Cidade>> buscarCidades(String termo) async {
    final t = semAcento(termo.trim()).replaceAll(RegExp(r'[*,()]'), '');
    if (t.length < 2) return const [];
    final json = await _api.get('/rest/v1/cidades', query: {
      'select': 'id,nome,uf,slug',
      'busca': 'ilike.$t*',
      'order': 'nome',
      'limit': '20',
    });
    final cidades = ApiService.lista(json, Cidade.fromJson);
    for (final c in cidades) {
      _cidades[c.id] = c;
    }
    return cidades;
  }

  /// GET /cidades?id=eq.X (guarda em memória: o nome não muda).
  Future<Cidade?> cidade(int? id) async {
    if (id == null) return null;
    if (_cidades.containsKey(id)) return _cidades[id];
    final consulta = await _api.getComCache('/rest/v1/cidades', query: {
      'select': 'id,nome,uf,slug',
      'id': 'eq.$id',
    });
    final lista = ApiService.lista(consulta.dados, Cidade.fromJson);
    return lista.isEmpty ? null : _cidades[id] = lista.single;
  }

  /// GET /profiles — sem internet, usa a última cópia salva no aparelho.
  Future<Perfil> meuPerfil(String id) async {
    final consulta = await _api.getComCache('/rest/v1/profiles', query: {
      'select': 'id,role,nome,telefone,cidade_id',
      'id': 'eq.$id',
    });
    return ApiService.converter(() => ApiService.lista(consulta.dados, Perfil.fromJson).single);
  }

  /// PATCH /profiles — altera nome, telefone e cidade.
  Future<Perfil> atualizar(Perfil perfil) async {
    final json = await _api.patch(
      '/rest/v1/profiles',
      query: {'id': 'eq.${perfil.id}', 'select': 'id,role,nome,telefone,cidade_id'},
      corpo: perfil.toJson(),
    );
    return ApiService.converter(() => ApiService.lista(json, Perfil.fromJson).single);
  }

  /// GET /student_addresses (com a cidade embutida).
  Future<Endereco?> endereco(String alunoId) async {
    final consulta = await _api.getComCache('/rest/v1/student_addresses', query: {
      'select': '*,cidades(id,nome,uf,slug)',
      'profile_id': 'eq.$alunoId',
    });
    final lista = ApiService.lista(consulta.dados, Endereco.fromJson);
    return lista.isEmpty ? null : lista.single;
  }

  /// PUT /student_addresses?profile_id=eq.X — grava o endereço inteiro:
  /// cria na primeira vez e substitui nas seguintes.
  Future<void> salvarEndereco(String alunoId, Endereco endereco) => _api.put(
        '/rest/v1/student_addresses',
        query: {'profile_id': 'eq.$alunoId'},
        corpo: endereco.toJson(alunoId),
      );

  /// DELETE /student_addresses?profile_id=eq.X
  Future<void> excluirEndereco(String alunoId) =>
      _api.delete('/rest/v1/student_addresses', query: {'profile_id': 'eq.$alunoId'});
}
