import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../chaves.dart';
import '../../models/modelos.dart';
import '../../services/perfil_service.dart';
import '../../state/sessao.dart';
import '../../utils/formatacao.dart';
import '../../utils/validadores.dart';
import '../../widgets/comuns.dart';

/// Dados pessoais do instrutor (nome e telefone) e saída da conta.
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
            cidadeId: _perfil.cidadeId,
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
              subtitle: Text(sessao.convidado ? 'Conta de convidado (teste)' : 'Conta de instrutor'),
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
            const SizedBox(height: 16),
            BotaoAcao(texto: 'Salvar', ocupado: _ocupado, aoPressionar: _salvar),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                key: Chaves.botaoSair,
                leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
                title: const Text('Sair'),
                onTap: _sair,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
