import 'cidade.dart';

/// Endereço do aluno (tabela `student_addresses`, chave = id do aluno).
class Endereco {
  const Endereco({
    required this.cep,
    required this.logradouro,
    required this.numero,
    required this.bairro,
    required this.cidade,
    this.complemento,
  });

  /// Espera a cidade embutida: `select=*,cidades(id,nome,uf,slug)`.
  factory Endereco.fromJson(Map<String, dynamic> json) => Endereco(
        cep: json['cep'] as String,
        logradouro: json['logradouro'] as String,
        numero: json['numero'] as String,
        bairro: json['bairro'] as String,
        cidade: Cidade.fromJson(json['cidades'] as Map<String, dynamic>),
        complemento: json['complemento'] as String?,
      );

  final String cep;
  final String logradouro;
  final String numero;
  final String? complemento;
  final String bairro;
  final Cidade cidade;

  /// Linha completa, como o PUT exige (todas as colunas da tabela).
  Map<String, dynamic> toJson(String alunoId) => {
        'profile_id': alunoId,
        'cep': cep,
        'logradouro': logradouro,
        'numero': numero,
        'complemento': complemento,
        'bairro': bairro,
        'cidade_id': cidade.id,
        'atualizado_em': DateTime.now().toUtc().toIso8601String(),
      };
}
