/// Instrutor aprovado, como aparece na busca (view `instrutores_publicos`).
class Instrutor {
  const Instrutor({
    required this.id,
    required this.nome,
    required this.categorias,
    this.bio,
    this.veiculo,
    this.cidade,
    this.regiaoAtuacao,
    this.pontoEncontro,
    this.ofereceBusca = false,
    this.taxaBuscaCentavos,
    this.notaMedia = 0,
    this.totalAvaliacoes = 0,
  });

  factory Instrutor.fromJson(Map<String, dynamic> json) => Instrutor(
        id: json['id'] as String,
        nome: json['nome'] as String? ?? '',
        categorias: List<String>.from(json['categorias_cnh'] as List? ?? const []),
        bio: json['bio'] as String?,
        veiculo: json['veiculo'] as String?,
        cidade: json['cidade_nome'] == null ? null : '${json['cidade_nome']}/${json['cidade_uf']}',
        regiaoAtuacao: json['regiao_atuacao'] as String?,
        pontoEncontro: json['ponto_encontro'] as String?,
        ofereceBusca: json['oferece_busca'] as bool? ?? false,
        taxaBuscaCentavos: json['taxa_busca_centavos'] as int?,
        notaMedia: (json['nota_media'] as num?)?.toDouble() ?? 0,
        totalAvaliacoes: json['total_avaliacoes'] as int? ?? 0,
      );

  final String id;
  final String nome;
  final List<String> categorias;
  final String? bio;
  final String? veiculo;
  final String? cidade;
  final String? regiaoAtuacao;
  final String? pontoEncontro;
  final bool ofereceBusca;
  final int? taxaBuscaCentavos;
  final double notaMedia;
  final int totalAvaliacoes;
}
