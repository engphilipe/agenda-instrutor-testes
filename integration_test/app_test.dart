// Teste de integração: abre o app real e executa os fluxos principais como um
// usuário faria, contra a API real (Supabase), sem simular login nem upload.
//
// Dados controlados: antes dos testes, o próprio teste cria pela API dois
// usuários fictícios — um instrutor e um aluno — com e-mail e senha gerados na
// hora. Nenhuma credencial fica gravada no repositório.
//
// O seletor de arquivos nativo é uma janela do sistema que o teste não controla;
// por isso o app recebe um [SeletorArquivoDeTeste], que devolve um PDF pequeno
// gerado em memória. Todo o resto (validação, upload multipart, token, telas) é
// o código de produção.
//
// Executar:
//   Android/emulador: flutter test integration_test/app_test.dart
//   Chrome:           flutter drive --driver=test_driver/integration_test.dart \
//                       --target=integration_test/app_test.dart -d chrome
import 'dart:convert';
import 'dart:math';

import 'package:agenda_instrutor_flutter/app.dart';
import 'package:agenda_instrutor_flutter/chaves.dart';
import 'package:agenda_instrutor_flutter/config.dart';
import 'package:agenda_instrutor_flutter/models/documento.dart';
import 'package:agenda_instrutor_flutter/services/auth_service.dart';
import 'package:agenda_instrutor_flutter/services/seletor_arquivo.dart';
import 'package:agenda_instrutor_flutter/services/token_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late _UsuarioDeTeste instrutor;
  late _UsuarioDeTeste aluno;

  setUpAll(() async {
    instrutor = await _UsuarioDeTeste.criar(aluno: false);
    aluno = await _UsuarioDeTeste.criar(aluno: true);
  });

  // Cada teste começa deslogado: nenhum depende do token deixado por outro.
  setUp(() => TokenStorageSeguro().apagar());

  testWidgets('CT-I01: login com credenciais válidas exibe a área restrita', (tester) async {
    // Preparação
    await _abrirApp(tester);

    // Execução
    await _entrar(tester, instrutor.email, instrutor.senha);

    // Verificação: a área do instrutor aparece e o token foi guardado.
    await _esperar(tester, find.byKey(Chaves.areaRestrita));
    expect(find.byKey(Chaves.telaLogin), findsNothing);
    final salvo = await TokenStorageSeguro().ler();
    expect(salvo?.accessToken, isNotEmpty);
  });

  testWidgets('CT-I02: login com senha incorreta mostra erro e não entra', (tester) async {
    // Preparação
    await _abrirApp(tester);

    // Execução
    await _entrar(tester, instrutor.email, '${instrutor.senha}x');

    // Verificação: mensagem da API (400 invalid_credentials) e continua no login.
    await _esperar(tester, find.text('E-mail ou senha incorretos.'));
    expect(find.byKey(Chaves.telaLogin), findsOneWidget);
    expect(find.byKey(Chaves.areaRestrita), findsNothing);
    expect(await TokenStorageSeguro().ler(), isNull);
  });

  testWidgets('CT-I03: usuário autenticado sem permissão (aluno) não acessa a área restrita', (tester) async {
    // Preparação
    await _abrirApp(tester);

    // Execução
    await _entrar(tester, aluno.email, aluno.senha);

    // Verificação: autenticou (tem token), mas não é autorizado.
    await _esperar(tester, find.byKey(Chaves.acessoNegado));
    expect(find.byKey(Chaves.areaRestrita), findsNothing);
    expect(find.byKey(Chaves.abaDocumentos), findsNothing);
  });

  testWidgets('CT-I04: fluxo completo — enviar sem arquivo, selecionar, enviar, sucesso e logout', (tester) async {
    // Preparação: logado como instrutor, na aba Documentos.
    await _abrirApp(tester);
    await _entrar(tester, instrutor.email, instrutor.senha);
    await _esperar(tester, find.byKey(Chaves.areaRestrita));
    await tester.tap(find.byKey(Chaves.abaDocumentos));
    await _esperar(tester, find.byKey(Chaves.botaoEnviar));

    // Execução 1: tocar em Enviar sem arquivo.
    await _tocar(tester, Chaves.botaoEnviar);
    // Verificação 1: envio bloqueado com mensagem.
    await _esperar(tester, find.text('Selecione um documento antes de enviar.'));

    // Execução 2: selecionar (seletor de teste) e conferir nome e tamanho.
    await _tocar(tester, Chaves.botaoSelecionar);
    await _esperar(tester, find.byKey(Chaves.arquivoNome));
    expect(find.text(SeletorArquivoDeTeste.nome), findsWidgets);
    expect(tester.widget<Text>(find.byKey(Chaves.arquivoTamanho)).data, matches(RegExp(r'^\d+ B$')));

    // Execução 3: enviar para a API (POST multipart/form-data com Bearer).
    await _tocar(tester, Chaves.botaoEnviar);
    // Verificação 3: a API confirmou e a tela mostra o sucesso.
    await _esperar(tester, find.textContaining('enviado com sucesso'), limite: const Duration(seconds: 40));
    final mensagem = tester.widget<Text>(find.byKey(Chaves.mensagemEnvio)).data!;
    expect(mensagem, startsWith('"${SeletorArquivoDeTeste.nome}" enviado com sucesso.'));

    // Execução 4: logout pelo Perfil.
    await tester.tap(find.byKey(Chaves.abaPerfil));
    await _esperar(tester, find.byKey(Chaves.botaoSair));
    await _tocar(tester, Chaves.botaoSair);
    await _esperar(tester, find.widgetWithText(FilledButton, 'Sair'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sair'));

    // Verificação 4: volta ao login e o token foi apagado do armazenamento.
    await _esperar(tester, find.byKey(Chaves.telaLogin));
    expect(find.byKey(Chaves.areaRestrita), findsNothing);
    expect(await TokenStorageSeguro().ler(), isNull);
  });
}

/// Abre o app real, trocando só o seletor de arquivos nativo.
Future<void> _abrirApp(WidgetTester tester) async {
  await tester.pumpWidget(criarApp(seletorArquivo: const SeletorArquivoDeTeste()));
  await _esperar(tester, find.byKey(Chaves.telaLogin));
}

Future<void> _entrar(WidgetTester tester, String email, String senha) async {
  await tester.enterText(find.byKey(Chaves.campoEmail), email);
  await tester.enterText(find.byKey(Chaves.campoSenha), senha);
  await _tocar(tester, Chaves.botaoEntrar);
}

Future<void> _tocar(WidgetTester tester, Key chave) async {
  await tester.ensureVisible(find.byKey(chave));
  await tester.pump();
  await tester.tap(find.byKey(chave));
  await tester.pump();
}

/// Espera o [alvo] aparecer, avançando os quadros aos poucos.
///
/// `pumpAndSettle` não serve aqui: a tela tem indicadores de carregamento
/// animados enquanto a API responde, e ele nunca "assentaria".
Future<void> _esperar(
  WidgetTester tester,
  Finder alvo, {
  Duration limite = const Duration(seconds: 25),
}) async {
  final fim = DateTime.now().add(limite);
  while (DateTime.now().isBefore(fim)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (alvo.evaluate().isNotEmpty) return;
  }
  // Diagnóstico: o que a tela mostrava quando o tempo acabou.
  final mensagens = find.byKey(Chaves.mensagemEnvio).evaluate().map((e) => (e.widget as Text).data);
  final avisos = find.byType(SnackBar).evaluate().length;
  final enviando = find.byKey(Chaves.progressoEnvio).evaluate().isNotEmpty;
  fail('Tempo esgotado esperando: $alvo | mensagem na tela: $mensagens | snackbars: $avisos | enviando: $enviando');
}

/// Seletor usado no teste: devolve sempre o mesmo PDF pequeno, gerado em
/// memória, no lugar da janela nativa de escolha de arquivos.
class SeletorArquivoDeTeste extends SeletorArquivo {
  const SeletorArquivoDeTeste();

  static const nome = 'comprovante-teste.pdf';

  @override
  Future<ArquivoSelecionado?> escolher() async =>
      ArquivoSelecionado.deBytes(nome, Uint8List.fromList(utf8.encode(_pdfMinimo)));

  static const _pdfMinimo =
      '%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n'
      '2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n'
      '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 200]>>endobj\n'
      'trailer<</Root 1 0 R>>\n%%EOF\n';
}

/// Usuário fictício criado pela API só para este teste (`POST /auth/v1/signup`).
/// O e-mail usa o domínio das contas de convidado (descartáveis) e a senha é
/// sorteada a cada execução.
class _UsuarioDeTeste {
  _UsuarioDeTeste(this.email, this.senha);

  final String email;
  final String senha;

  static Future<_UsuarioDeTeste> criar({required bool aluno}) async {
    final sorteio = Random.secure();
    String aleatorio(int n) =>
        List.generate(n, (_) => 'abcdefghijkmnpqrstuvwxyz23456789'[sorteio.nextInt(32)]).join();
    final email = 'teste-integracao-${aluno ? 'aluno' : 'instrutor'}-${aleatorio(8)}@${AuthService.dominioConvidado}';
    final senha = 'Teste${aleatorio(16)}9';

    final resposta = await http.post(
      Uri.parse('${Config.supabaseUrl}/auth/v1/signup'),
      headers: {'apikey': Config.supabaseKey, 'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': senha,
        'data': {
          'nome': aluno ? 'Aluno de teste' : 'Instrutor de teste',
          'role': aluno ? 'student' : 'instructor',
          'consentimento_versao': Config.versaoTermos,
        },
      }),
    );
    if (resposta.statusCode != 200) {
      throw StateError('Não foi possível criar o usuário de teste: HTTP ${resposta.statusCode}');
    }
    return _UsuarioDeTeste(email, senha);
  }
}
