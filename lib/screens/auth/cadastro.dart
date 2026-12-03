import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/validadores.dart';
import '../../state/sessao.dart';
import '../../widgets/comuns.dart';

/// Cadastro de instrutor. A conta é criada pela API (`/auth/v1/signup`) com o
/// perfil `instructor`; como a confirmação de e-mail está desligada, a resposta
/// já traz o token e o usuário entra direto.
class CadastroTela extends StatefulWidget {
  const CadastroTela({super.key});

  @override
  State<CadastroTela> createState() => _CadastroTelaState();
}

class _CadastroTelaState extends State<CadastroTela> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _email = TextEditingController();
  final _senha = TextEditingController();
  final _confirmacao = TextEditingController();
  bool _aceitouTermos = false;
  bool _tentouEnviar = false;
  bool _ocupado = false;

  @override
  void dispose() {
    for (final c in [_nome, _email, _senha, _confirmacao]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cadastrar() async {
    setState(() => _tentouEnviar = true);
    if (!_form.currentState!.validate() || !_aceitouTermos) return;
    setState(() => _ocupado = true);
    try {
      await context.read<Sessao>().cadastrar(
            nome: _nome.text,
            email: _email.text,
            senha: _senha.text,
          );
      // Logado: volta para a raiz, que agora mostra a área do usuário.
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } catch (e) {
      if (mounted) mostrarErro(context, e);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Criar conta')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nome,
                  decoration: const InputDecoration(labelText: 'Nome completo'),
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: validarNome,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  decoration: const InputDecoration(labelText: 'E-mail'),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: validarEmail,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _senha,
                  decoration: const InputDecoration(
                    labelText: 'Senha',
                    helperText: 'Mínimo de 8 caracteres, com letras e números',
                  ),
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  validator: validarSenha,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmacao,
                  decoration: const InputDecoration(labelText: 'Confirme a senha'),
                  obscureText: true,
                  validator: (v) =>
                      v != _senha.text ? 'As senhas não conferem' : null,
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  value: _aceitouTermos,
                  onChanged: (v) => setState(() => _aceitouTermos = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Li e aceito os Termos de Uso e a Política de Privacidade'),
                  subtitle: _tentouEnviar && !_aceitouTermos
                      ? Text(
                          'É preciso aceitar os termos para continuar',
                          style: TextStyle(color: cores.error),
                        )
                      : null,
                ),
                const SizedBox(height: 8),
                BotaoAcao(
                  texto: 'Criar conta',
                  ocupado: _ocupado,
                  aoPressionar: _cadastrar,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
