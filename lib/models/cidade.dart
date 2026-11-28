/// Município (tabela `cidades`, com os 5.571 municípios do IBGE).
class Cidade {
  const Cidade({required this.id, required this.nome, required this.uf, required this.slug});

  factory Cidade.fromJson(Map<String, dynamic> json) => Cidade(
        id: json['id'] as int,
        nome: json['nome'] as String,
        uf: json['uf'] as String,
        slug: json['slug'] as String,
      );

  final int id;
  final String nome;
  final String uf;

  /// Ex.: `sao-paulo-sp`. Usado na busca de instrutores por cidade.
  final String slug;

  @override
  bool operator ==(Object other) => other is Cidade && other.id == id;

  @override
  int get hashCode => id;

  @override
  String toString() => '$nome/$uf';
}
