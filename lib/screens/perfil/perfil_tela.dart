import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/formatacao.dart';
import '../../utils/validadores.dart';
import '../../models/modelos.dart';
import '../../services/perfil_service.dart';
import '../../state/sessao.dart';
import '../../widgets/comuns.dart';
import '../../widgets/seletor_cidade.dart';
import '../instrutor/perfil_profissional_tela.dart';
import '../instrutor/veiculos_tela.dart';
import 'endereco_tela.dart';

/// Dados pessoais (nome, telefone, cidade) de aluno e instrutor, e saída da conta.
class PerfilTela extends StatefulWidget {
  const PerfilTela({super.key});

  @override
  State<PerfilTela> createState() => _PerfilTelaState();
}

class _PerfilTelaState extends State<PerfilTela> {
  final _form = GlobalKey<FormState>();
  late final Perfil _perfil = context.read<Sessao>().perfil!;
  late final _nome = TextEditingController(text: _perfil.nome);
  late final _telefone = TextEditingController(text: formatarTelefone(_perfil.telefone));
  late int? _cidadeId = _perfil.cidadeId;
  late final Future<Cidade?> _cidadeInicial = context.read<PerfilService>().cidade(_perfil.cidadeId);
  bool _ocupado = false;

  @override
  void dispose() {
    _nome.dispose();
    _telefone.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _ocupado = true);
    try {
      final telefone = somenteDigitos(_telefone.text);
      final perfil = await context.read<PerfilService>().atualizar(Perfil(
            id: _perfil.id,
            papel: _perfil.papel,
            nome: _nome.text.trim(),
            telefone: telefone.isEmpty ? null : telefone,
            cidadeId: _cidadeId,
          ));
      if (!mounted) return;
      context.read<Sessao>().perfilAtualizado(perfil);
      mostrarMensagem(context, 'Perfil salvo.');
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _sair() async {
    final convidado = context.read<Sessao>().convidado;
    final ok = await confirmar(
      context,
      titulo: 'Sair da conta?',
      mensagem: convidado
          ? 'Esta é uma conta de convidado: depois de sair, não dá para entrar nela de novo.'
          : 'Você precisará entrar de novo.',
      confirmarTexto: 'Sair',
    );
    if (ok && mounted) await context.read<Sessao>().sair();
  }

  @override
  Widget build(BuildContext context) {
    final sessao = context.read<Sessao>();
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.account_circle, size: 40),
              title: Text(sessao.convidado ? _perfil.nome : sessao.email),
              subtitle: Text([
                _perfil.ehInstrutor ? 'Conta de instrutor' : 'Conta de aluno',
                if (sessao.convidado) 'convidado (teste)',
              ].join(' · ')),
            ),
            const Secao('Dados pessoais'),
            TextFormField(
              controller: _nome,
              decoration: const InputDecoration(labelText: 'Nome'),
              textCapitalization: TextCapitalization.words,
              validator: validarNome,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _telefone,
              decoration: const InputDecoration(
                labelText: 'Telefone com DDD (opcional)',
                hintText: '(11) 98765-4321',
              ),
              keyboardType: TextInputType.phone,
              validator: validarTelefone,
            ),
            const SizedBox(height: 12),
            FutureBuilder<Cidade?>(
              future: _cidadeInicial,
              builder: (context, snap) => snap.connectionState != ConnectionState.done
                  ? const LinearProgressIndicator()
                  : SeletorCidade(
                      inicial: snap.data,
                      rotulo: 'Cidade (opcional)',
                      aoEscolher: (c) => _cidadeId = c?.id,
                    ),
            ),
            const SizedBox(height: 16),
            BotaoAcao(texto: 'Salvar', ocupado: _ocupado, aoPressionar: _salvar),
            const Secao('Mais'),
            Card(
              child: Column(children: [
                if (_perfil.ehInstrutor) ...[
                  ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: const Text('Perfil profissional'),
                    subtitle: const Text('Categorias, cidades atendidas e taxa de busca'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PerfilProfissionalTela()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.directions_car_outlined),
                    title: const Text('Meus veículos'),
                    subtitle: const Text('Carros e motos usados nas aulas'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const VeiculosTela()),
                    ),
                  ),
                ] else
                  ListTile(
                    leading: const Icon(Icons.home_outlined),
                    title: const Text('Meu endereço'),
                    subtitle: const Text('Usado quando você pede para ser buscado'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const EnderecoTela()),
                    ),
                  ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
                  title: const Text('Sair'),
                  onTap: _sair,
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
