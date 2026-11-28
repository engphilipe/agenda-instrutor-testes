import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'repositories/aula_pendente_repository.dart';
import 'repositories/cache_repository.dart';
import 'screens/auth/entrar.dart';
import 'screens/instrutor/inicio_instrutor.dart';
import 'services/agenda_service.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/aulas_service.dart';
import 'services/perfil_service.dart';
import 'services/sincronizacao_service.dart';
import 'services/veiculos_service.dart';
import 'state/sessao.dart';
import 'theme/tema.dart';
import 'widgets/comuns.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Repositórios: dados locais (SQLite).
  final cache = CacheRepository();
  final pendentes = AulaPendenteRepository();

  // Services: comunicação HTTP com a API.
  final api = ApiService(cache: cache);
  final perfis = PerfilService(api);
  final aulas = AulasService(api, pendentes);
  final sessao = Sessao(api, AuthService(api), perfis, cache)..restaurar();

  runApp(MultiProvider(
    providers: [
      Provider.value(value: perfis),
      Provider.value(value: aulas),
      Provider(create: (_) => AgendaService(api)),
      Provider(create: (_) => VeiculosService(api)),
      Provider(create: (_) => SincronizacaoService(aulas, pendentes)),
      ChangeNotifierProvider.value(value: sessao),
    ],
    child: const AgendaInstrutorApp(),
  ));
}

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
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: child,
            ),
          ),
        ),
        home: const Raiz(),
      );
}

/// Escolhe a tela inicial conforme a sessão: login ou agenda do instrutor.
class Raiz extends StatelessWidget {
  const Raiz({super.key});

  @override
  Widget build(BuildContext context) {
    final sessao = context.watch<Sessao>();
    return switch (sessao.estado) {
      EstadoSessao.carregando => const Scaffold(body: Carregando()),
      EstadoSessao.deslogado => const EntrarTela(),
      EstadoSessao.logado => sessao.perfil!.ehInstrutor
          ? const InicioInstrutor()
          : const _SoParaInstrutores(),
    };
  }
}

/// Conta de aluno criada pelo site: este app é só a agenda do instrutor.
class _SoParaInstrutores extends StatelessWidget {
  const _SoParaInstrutores();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Vazio(
                icone: Icons.badge_outlined,
                texto: 'Este app é a agenda do instrutor.\nEntre com uma conta de instrutor.',
              ),
              OutlinedButton(
                onPressed: () => context.read<Sessao>().sair(),
                child: const Text('Sair'),
              ),
            ]),
          ),
        ),
      );
}
