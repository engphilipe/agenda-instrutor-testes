import 'package:flutter/widgets.dart';

/// Keys dos componentes principais.
///
/// Ficam num só lugar porque são um contrato com o teste de integração
/// (`integration_test/app_test.dart`): o teste localiza campos e botões por
/// estas chaves, e não pelo texto, que pode mudar sem quebrar o fluxo.
abstract final class Chaves {
  // Login
  static const campoEmail = Key('login_campo_email');
  static const campoSenha = Key('login_campo_senha');
  static const botaoEntrar = Key('login_botao_entrar');
  static const telaLogin = Key('login_tela');

  // Área restrita
  static const areaRestrita = Key('area_restrita');
  static const acessoNegado = Key('acesso_negado');
  static const abaDocumentos = Key('aba_documentos');
  static const abaPerfil = Key('aba_perfil');
  static const botaoSair = Key('perfil_botao_sair');
  static const botaoSairSemPermissao = Key('acesso_negado_botao_sair');

  // Documentos
  static const botaoSelecionar = Key('documentos_botao_selecionar');
  static const arquivoNome = Key('documentos_arquivo_nome');
  static const arquivoTamanho = Key('documentos_arquivo_tamanho');
  static const botaoEnviar = Key('documentos_botao_enviar');
  static const progressoEnvio = Key('documentos_progresso');
  static const mensagemEnvio = Key('documentos_mensagem');
}
