import '../models/aula_pendente.dart';
import '../repositories/aula_pendente_repository.dart';
import '../utils/erros.dart';
import 'aulas_service.dart';

/// Resumo de uma rodada de envio das aulas lançadas sem internet, usado para
/// avisar o usuário quantas subiram e quantas o servidor recusou.
class ResultadoSincronizacao {
  const ResultadoSincronizacao({this.enviadas = 0, this.recusadas = 0, this.semConexao = false});

  final int enviadas;

  /// O servidor não aceitou (ex.: horário já ocupado). Ficam com o motivo salvo.
  final int recusadas;

  /// Parou no meio porque a internet ainda não voltou.
  final bool semConexao;
}

/// Envia ao servidor as aulas lançadas sem internet (offline-first):
/// salva primeiro no SQLite → tenta enviar → marca como sincronizada.
class SincronizacaoService {
  SincronizacaoService(this._aulas, this._pendentes);

  final AulasService _aulas;
  final AulaPendenteRepository _pendentes;
  bool _rodando = false;

  Future<List<AulaPendente>> pendentes(String usuarioId) => _pendentes.listarPendentes(usuarioId);

  Future<void> descartar(AulaPendente aula) => _pendentes.excluir(aula.id!);

  Future<ResultadoSincronizacao> sincronizar(String usuarioId) async {
    if (_rodando) return const ResultadoSincronizacao();
    _rodando = true;
    var enviadas = 0;
    var recusadas = 0;
    try {
      for (final aula in await _pendentes.listarPendentes(usuarioId)) {
        // Recusada antes: só tenta de novo se o instrutor pedir (descartando ou reenviando).
        if (aula.erro != null) continue;
        try {
          await _aulas.enviarLancamento(
            inicio: aula.inicio,
            alunoNome: aula.alunoNome,
            alunoTelefone: aula.alunoTelefone,
          );
          await _pendentes.marcarSincronizado(aula.id!);
          enviadas++;
        } on ErroApp catch (e) {
          if (e.tipo == TipoErro.conexao) {
            return ResultadoSincronizacao(enviadas: enviadas, recusadas: recusadas, semConexao: true);
          }
          await _pendentes.registrarErro(aula.id!, e.mensagem);
          recusadas++;
        }
      }
      return ResultadoSincronizacao(enviadas: enviadas, recusadas: recusadas);
    } finally {
      _rodando = false;
    }
  }

  /// Tenta de novo uma aula recusada (ex.: depois de liberar o horário).
  Future<ResultadoSincronizacao> reenviar(AulaPendente aula) async {
    await _pendentes.registrarErroLimpo(aula.id!);
    return sincronizar(aula.usuarioId);
  }
}
