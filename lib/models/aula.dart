import '../utils/tempo.dart';
import 'perfil.dart';

enum StatusAula { pendente, confirmada, cancelada, concluida, faltou }

const nomesStatus = {
  StatusAula.pendente: 'Pendente',
  StatusAula.confirmada: 'Confirmada',
  StatusAula.cancelada: 'Cancelada',
  StatusAula.concluida: 'Concluída',
  StatusAula.faltou: 'Aluno faltou',
};

/// Aula marcada (tabela `bookings`). Só é criada e alterada por funções do banco.
class Aula {
  const Aula({
    required this.id,
    required this.instrutorId,
    required this.inicio,
    required this.status,
    required this.origem,
    required this.localTipo,
    this.alunoId,
    this.alunoAvulsoNome,
    this.alunoAvulsoTelefone,
    this.enderecoBusca,
    this.taxaBuscaCentavos,
    this.observacaoAluno,
    this.motivoCancelamento,
    this.contraparte,
  });

  factory Aula.fromJson(Map<String, dynamic> json) => Aula(
        id: json['id'] as String,
        instrutorId: json['instructor_id'] as String,
        alunoId: json['student_id'] as String?,
        alunoAvulsoNome: json['aluno_avulso_nome'] as String?,
        alunoAvulsoTelefone: json['aluno_avulso_telefone'] as String?,
        inicio: DateTime.parse(json['inicio'] as String).toUtc(),
        status: StatusAula.values.byName(json['status'] as String),
        origem: json['origem'] as String,
        localTipo: json['local_tipo'] as String,
        enderecoBusca: json['endereco_busca'] as String?,
        taxaBuscaCentavos: json['taxa_busca_centavos'] as int?,
        observacaoAluno: json['observacao_aluno'] as String?,
        motivoCancelamento: json['motivo_cancelamento'] as String?,
      );

  final String id;
  final String instrutorId;
  final String? alunoId;
  final String? alunoAvulsoNome;
  final String? alunoAvulsoTelefone;
  final DateTime inicio;
  final StatusAula status;

  /// `aluno` (agendada pelo aluno) ou `instrutor` (lançada manualmente)
  final String origem;

  /// `ponto_encontro` ou `busca`
  final String localTipo;
  final String? enderecoBusca;
  final int? taxaBuscaCentavos;
  final String? observacaoAluno;
  final String? motivoCancelamento;

  /// Nome e telefone da outra parte (instrutor para o aluno, aluno para o instrutor).
  final Perfil? contraparte;

  DateTime get fim => inicio.add(duracaoAula);

  bool get ativa => status == StatusAula.confirmada || status == StatusAula.pendente;

  String get nomeAluno => contraparte?.nome ?? alunoAvulsoNome ?? 'Aluno';

  String? get telefoneAluno => contraparte?.telefone ?? alunoAvulsoTelefone;

  Aula comContraparte(Perfil? perfil) => Aula(
        id: id,
        instrutorId: instrutorId,
        alunoId: alunoId,
        alunoAvulsoNome: alunoAvulsoNome,
        alunoAvulsoTelefone: alunoAvulsoTelefone,
        inicio: inicio,
        status: status,
        origem: origem,
        localTipo: localTipo,
        enderecoBusca: enderecoBusca,
        taxaBuscaCentavos: taxaBuscaCentavos,
        observacaoAluno: observacaoAluno,
        motivoCancelamento: motivoCancelamento,
        contraparte: perfil,
      );
}
