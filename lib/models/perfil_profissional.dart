import 'cidade.dart';

/// Perfil profissional do próprio instrutor (tabela `instructors` + cidades atendidas).
class PerfilProfissional {
  const PerfilProfissional({
    required this.categorias,
    required this.status,
    required this.ativo,
    this.bio,
    this.veiculo,
    this.cidadeId,
    this.pontoEncontro,
    this.ofereceBusca = false,
    this.taxaBuscaCentavos,
    this.cidades = const [],
  });

  factory PerfilProfissional.fromJson(Map<String, dynamic> json) => PerfilProfissional(
        categorias: List<String>.from(json['categorias_cnh'] as List? ?? const []),
        status: json['status_verificacao'] as String,
        ativo: json['ativo'] as bool? ?? true,
        bio: json['bio'] as String?,
        veiculo: json['veiculo'] as String?,
        cidadeId: json['cidade_id'] as int?,
        pontoEncontro: json['ponto_encontro'] as String?,
        ofereceBusca: json['oferece_busca'] as bool? ?? false,
        taxaBuscaCentavos: json['taxa_busca_centavos'] as int?,
        cidades: [
          for (final c in json['instructor_cidades'] as List? ?? const [])
            Cidade.fromJson((c as Map<String, dynamic>)['cidades'] as Map<String, dynamic>),
        ]..sort((a, b) => a.nome.compareTo(b.nome)),
      );

  /// Colunas que o instrutor pode alterar.
  Map<String, dynamic> toJson() => {
        'categorias_cnh': categorias,
        'cidade_id': cidadeId,
        'bio': bio,
        'veiculo': veiculo,
        'ponto_encontro': pontoEncontro,
        'oferece_busca': ofereceBusca,
        'taxa_busca_centavos': ofereceBusca ? taxaBuscaCentavos : null,
        'ativo': ativo,
      };

  final List<String> categorias;

  /// `pendente`, `aprovado` ou `recusado`
  final String status;
  final bool ativo;
  final String? bio;
  final String? veiculo;

  /// Cidade principal (mostrada na vitrine).
  final int? cidadeId;
  final String? pontoEncontro;
  final bool ofereceBusca;
  final int? taxaBuscaCentavos;

  /// Todas as cidades em que o instrutor aparece na busca.
  final List<Cidade> cidades;
}
