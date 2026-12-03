import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'chaves.dart';
import 'repositories/aula_pendente_repository.dart';
import 'repositories/cache_repository.dart';
import 'screens/auth/entrar.dart';
import 'screens/instrutor/inicio_instrutor.dart';
import 'services/agenda_service.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/aulas_service.dart';
import 'services/documentos_service.dart';
import 'services/notificacao_service.dart';
import 'services/perfil_service.dart';
import 'services/seletor_arquivo.dart';
import 'services/sincronizacao_service.dart';
import 'services/token_storage.dart';
import 'services/veiculos_service.dart';
import 'state/sessao.dart';
import 'theme/tema.dart';
import 'widgets/comuns.dart';

/// Monta o app com todas as dependências (injeção via `provider`).
///
/// Separado do `main()` para o teste de integração abrir o app real — mesma
/// API, mesmo armazenamento de token, mesmas telas — trocando só o que não pode
/// ser automatizado: o seletor de arquivos nativo ([seletorArquivo]).
Widget criarApp({SeletorArquivo seletorArquivo = const SeletorArquivoNativo()}) {
  // Notificações locais: inicializa uma vez (a permissão é pedida no envio).
  final notificacoes = NotificacaoService()..inicializar();

  // Repositórios: dados locais (SQLite).
  final cache = CacheRepository();
  final pendentes = AulaPendenteRepository();

  // Services: comunicação HTTP com a API.
  final api = ApiService(cache: cache);
  final perfis = PerfilService(api);
  final aulas = AulasService(api, pendentes);
  // O token fica no armazenamento seguro do aparelho.
  final sessao = Sessao(api, AuthService(api), perfis, cache, TokenStorageSeguro())..restaurar();

  return MultiProvider(
    providers: [
      Provider.value(value: perfis),
      Provider.value(value: aulas),
      Provider(create: (_) => AgendaService(api)),
      Provider(create: (_) => VeiculosService(api)),
      Provider(create: (_) => DocumentosService(api)),
      Provider.value(value: notificacoes),
      Provider<SeletorArquivo>.value(value: seletorArquivo),
      Provider(create: (_) => SincronizacaoService(aulas, pendentes)),
      ChangeNotifierProvider.value(value: sessao),
    ],
    child: const AgendaInstrutorApp(),
  );
}

/// Raiz visual: tema, título e largura máxima no navegador.
class AgendaInstrutorApp extends StatelessWidget {
  const AgendaInstrutorApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Agenda Instrutor',
    debugShowCheckedModeBanner: false,
    theme: criarTema(),
    // No navegador, o conteúdo fica centralizado com largura de celular/tablet.
    builder: (context, child) => ColoredBox(
      color: Cores.fundo,
      child: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: child),
      ),
    ),
    home: const Raiz(),
  );
}

/// Controle de acesso: sem login só existe a tela de entrar; logado, só a conta
/// de instrutor vê a agenda e os documentos. O servidor aplica as mesmas regras
/// (RLS), então esconder as telas é só a parte visível da proteção.
class Raiz extends StatelessWidget {
  const Raiz({super.key});

  @override
  Widget build(BuildContext context) {
    final sessao = context.watch<Sessao>();
    return switch (sessao.estado) {
      EstadoSessao.carregando => const Scaffold(body: Carregando()),
      EstadoSessao.deslogado => const EntrarTela(key: Chaves.telaLogin),
      EstadoSessao.logado =>
        sessao.perfil!.ehInstrutor ? const InicioInstrutor(key: Chaves.areaRestrita) : const SoParaInstrutores(),
    };
  }
}

/// Conta autenticada mas sem permissão (aluno): não acessa as telas do instrutor.
class SoParaInstrutores extends StatelessWidget {
  const SoParaInstrutores({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    key: Chaves.acessoNegado,
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Vazio(
              icone: Icons.lock_outline,
              texto:
                  'Acesso restrito a instrutores.\n'
                  'Sua conta é de aluno e não tem permissão para a agenda e o envio de documentos.',
            ),
            OutlinedButton(
              key: Chaves.botaoSairSemPermissao,
              onPressed: () => context.read<Sessao>().sair(),
              child: const Text('Sair'),
            ),
          ],
        ),
      ),
    ),
  );
}
