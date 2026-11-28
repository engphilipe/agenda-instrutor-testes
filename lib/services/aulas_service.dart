import '../models/modelos.dart';
import '../repositories/aula_pendente_repository.dart';
import '../utils/erros.dart';
import 'api_service.dart';

/// Resultado de lançar uma aula: enviada ao servidor ou guardada no aparelho.
enum Lancamento { enviada, guardadaNoAparelho }

/// Aulas do usuário logado. Escrita só por funções do banco (RPC), que aplicam
/// as regras: grade, disponibilidade, conflito e prazo de 2 h.
class AulasService {
  AulasService(this._api, this._pendentes);

  final ApiService _api;
  final AulaPendenteRepository _pendentes;

  /// GET /bookings do aluno (com cópia no aparelho para ver sem internet).
  Future<Consulta<List<Aula>>> doAluno(String alunoId) async {
    final consulta = await _api.getComCache('/rest/v1/bookings', query: {
      'select': '*',
      'student_id': 'eq.$alunoId',
      'order': 'inicio.desc',
      'limit': '100',
    });
    final aulas = ApiService.lista(consulta.dados, Aula.fromJson);
    return Consulta(
      await _comContrapartes(aulas, (a) => a.instrutorId),
      salvoEm: consulta.salvoEm,
    );
  }

  /// GET /bookings do instrutor entre dois instantes (inclusive canceladas).
  Future<Consulta<List<Aula>>> doInstrutor(String instrutorId, DateTime de, DateTime ate) async {
    final consulta = await _api.getComCache('/rest/v1/bookings', query: {
      'select': '*',
      'instructor_id': 'eq.$instrutorId',
      'and': '(inicio.gte.${de.toUtc().toIso8601String()},'
          'inicio.lt.${ate.toUtc().toIso8601String()})',
      'order': 'inicio',
    });
    final aulas = ApiService.lista(consulta.dados, Aula.fromJson);
    return Consulta(
      await _comContrapartes(aulas, (a) => a.alunoId),
      salvoEm: consulta.salvoEm,
    );
  }

  /// Nome/telefone da outra parte (o banco libera o perfil de quem tem aula em comum).
  Future<List<Aula>> _comContrapartes(List<Aula> aulas, String? Function(Aula) idDe) async {
    final ids = aulas.map(idDe).whereType<String>().toSet();
    if (ids.isEmpty) return aulas;
    final List<Perfil> perfis;
    try {
      final consulta = await _api.getComCache('/rest/v1/profiles', query: {
        'select': 'id,role,nome,telefone,cidade_id',
        'id': 'in.(${(ids.toList()..sort()).join(',')})',
      });
      perfis = ApiService.lista(consulta.dados, Perfil.fromJson);
    } on ErroApp catch (e) {
      // Sem internet e sem cópia dos nomes: mostra as aulas mesmo assim.
      if (e.tipo == TipoErro.conexao) return aulas;
      rethrow;
    }
    final porId = {for (final p in perfis) p.id: p};
    return [for (final a in aulas) a.comContraparte(porId[idDe(a)])];
  }

  /// POST /rpc/cancelar_aula
  Future<void> cancelar(String aulaId, {String? motivo}) => _api.rpc('cancelar_aula', {
        'p_booking': aulaId,
        if (motivo != null && motivo.trim().isNotEmpty) 'p_motivo': motivo.trim(),
      });

  /// POST /rpc/lancar_aula — instrutor lança uma aula na própria agenda.
  /// Sem internet, a aula fica guardada no SQLite e é enviada depois
  /// (ver SincronizacaoService).
  Future<Lancamento> lancar({
    required String instrutorId,
    required DateTime inicio,
    required String alunoNome,
    String? alunoTelefone,
  }) async {
    try {
      await enviarLancamento(inicio: inicio, alunoNome: alunoNome, alunoTelefone: alunoTelefone);
      return Lancamento.enviada;
    } on ErroApp catch (e) {
      if (e.tipo != TipoErro.conexao) rethrow;
      await _pendentes.inserir(AulaPendente(
        usuarioId: instrutorId,
        inicio: inicio,
        alunoNome: alunoNome.trim(),
        alunoTelefone: alunoTelefone == null || alunoTelefone.isEmpty ? null : alunoTelefone,
      ));
      return Lancamento.guardadaNoAparelho;
    }
  }

  Future<void> enviarLancamento({
    required DateTime inicio,
    required String alunoNome,
    String? alunoTelefone,
  }) =>
      _api.rpc('lancar_aula', {
        'p_inicio': inicio.toUtc().toIso8601String(),
        'p_aluno_nome': alunoNome.trim(),
        if (alunoTelefone != null && alunoTelefone.isNotEmpty) 'p_aluno_telefone': alunoTelefone,
      });

  /// POST /rpc/registrar_desfecho_aula
  Future<void> registrarDesfecho(String aulaId, StatusAula status) =>
      _api.rpc('registrar_desfecho_aula', {'p_booking': aulaId, 'p_status': status.name});
}
