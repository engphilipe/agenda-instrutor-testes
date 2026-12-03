/// Validações dos formulários. Cada função devolve a mensagem de erro ou `null`
/// (formato esperado por `TextFormField.validator`).
library;

import '../config.dart';
import '../models/documento.dart';
import 'formatacao.dart';

/// Tira máscara de telefone e afins: `(11) 98765-4321` → `11987654321`.
String somenteDigitos(String texto) => texto.replaceAll(RegExp(r'\D'), '');

/// Senha na tela de login: só precisa estar preenchida. As regras de força
/// (8+ caracteres, letras e números) valem no cadastro ([validarSenha]); no
/// login quem decide se a senha confere é a API.
String? validarSenhaLogin(String? valor) =>
    (valor == null || valor.trim().isEmpty) ? 'Informe a senha' : null;

/// Nome de 2 a 120 caracteres.
String? validarNome(String? valor) {
  final v = valor?.trim() ?? '';
  if (v.isEmpty) return 'Informe o nome';
  if (v.length < 2) return 'Nome muito curto';
  if (v.length > 120) return 'Máximo de 120 caracteres';
  return null;
}

final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

/// E-mail com usuário, `@`, domínio e terminação de 2+ letras. Espaços nas
/// pontas são ignorados (o login também envia o e-mail com `trim()`).
String? validarEmail(String? valor) {
  final v = valor?.trim() ?? '';
  if (v.isEmpty) return 'Informe o e-mail';
  if (!_email.hasMatch(v)) return 'E-mail inválido';
  return null;
}

/// Senha do cadastro: 8+ caracteres, com letras e números.
String? validarSenha(String? valor) {
  final v = valor ?? '';
  if (v.isEmpty) return 'Informe a senha';
  if (v.length < 8) return 'Mínimo de 8 caracteres';
  if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
    return 'Use letras e números';
  }
  return null;
}

/// Telefone com DDD (10 ou 11 dígitos). Vazio é aceito quando opcional.
String? validarTelefone(String? valor, {bool opcional = true}) {
  final d = somenteDigitos(valor ?? '');
  if (d.isEmpty) return opcional ? null : 'Informe o telefone';
  if (d.length < 10 || d.length > 11) return 'Telefone com DDD (10 ou 11 dígitos)';
  return null;
}

String? Function(String?) limiteDeTexto(int maximo, {bool obrigatorio = false}) => (valor) {
  final v = valor?.trim() ?? '';
  if (obrigatorio && v.isEmpty) return 'Campo obrigatório';
  if (v.length > maximo) return 'Máximo de $maximo caracteres';
  return null;
};

/// Modelo do veículo: 2 a 80 caracteres (mesma regra da tabela).
String? validarModelo(String? valor) {
  final v = valor?.trim() ?? '';
  if (v.length < 2) return 'Informe o modelo';
  if (v.length > 80) return 'Máximo de 80 caracteres';
  return null;
}

/// Ano do veículo (opcional): 1980 até o ano que vem.
String? validarAno(String? valor) {
  final v = valor?.trim() ?? '';
  if (v.isEmpty) return null;
  final ano = int.tryParse(v);
  final maximo = DateTime.now().year + 1;
  if (ano == null || ano < 1980 || ano > maximo) return 'Ano entre 1980 e $maximo';
  return null;
}

/// Documento a enviar (requisito 08): obrigatório, PDF/PNG/JPG, não vazio e
/// até [Config.tamanhoMaximoDocumento] (5 MB, inclusive — o mesmo limite do
/// bucket no servidor). Devolve a mensagem para a tela ou `null` se válido.
///
/// O tamanho é conferido antes dos bytes porque arquivos acima do limite nem
/// chegam a ser lidos ([ArquivoSelecionado.bytes] fica nulo).
String? validarArquivo(ArquivoSelecionado? arquivo) {
  if (arquivo == null) return 'Selecione um documento antes de enviar.';
  if (arquivo.tipoMime == null) return 'Formato não aceito. Envie PDF, PNG ou JPG.';
  if (arquivo.tamanho == 0) return 'O arquivo está vazio.';
  if (arquivo.tamanho > Config.tamanhoMaximoDocumento) {
    return 'O arquivo tem ${formatarTamanho(arquivo.tamanho)}. '
        'O limite é ${formatarTamanho(Config.tamanhoMaximoDocumento)}.';
  }
  if (arquivo.bytes == null) return 'Não foi possível ler o arquivo. Selecione de novo.';
  return null;
}
