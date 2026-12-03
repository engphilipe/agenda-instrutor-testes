// Testes unitários das regras de negócio do envio de documentos e do login.
//
// Cada regra tem ao menos um cenário válido, um de limite e um inválido.
// Os testes seguem Preparação → Execução → Verificação (Arrange, Act, Assert),
// usam só dados conhecidos e não dependem uns dos outros nem de rede.
// Os IDs (CTxx) são os mesmos da tabela em docs/TESTES.md.
import 'dart:typed_data';

import 'package:agenda_instrutor_flutter/config.dart';
import 'package:agenda_instrutor_flutter/models/documento.dart';
import 'package:agenda_instrutor_flutter/utils/erros.dart';
import 'package:agenda_instrutor_flutter/utils/formatacao.dart';
import 'package:agenda_instrutor_flutter/utils/validadores.dart';
import 'package:flutter_test/flutter_test.dart';

const _kb = 1024;
const _mb = 1024 * 1024;

/// Arquivo com [tamanho] bytes de conteúdo (zeros).
ArquivoSelecionado _arquivo(String nome, int tamanho) =>
    ArquivoSelecionado(nome: nome, tamanho: tamanho, bytes: Uint8List(tamanho));

void main() {
  group('Regra 1 — validação do arquivo (req. 08: PDF/PNG/JPG até 5 MB)', () {
    test('CT01 válido: PDF de 1 MB é aceito', () {
      // Preparação
      final arquivo = _arquivo('contrato.pdf', 1 * _mb);
      // Execução
      final erro = validarArquivo(arquivo);
      // Verificação
      expect(erro, isNull);
    });

    test('CT02 limite: arquivo com exatamente 5 MB é aceito', () {
      // Preparação
      final arquivo = _arquivo('cnh.png', Config.tamanhoMaximoDocumento);
      expect(Config.tamanhoMaximoDocumento, 5 * _mb);
      // Execução
      final erro = validarArquivo(arquivo);
      // Verificação
      expect(erro, isNull);
    });

    test('CT03 inválido: 1 byte acima do limite bloqueia o envio com mensagem', () {
      // Preparação: arquivo grande não chega a ser lido (bytes nulos), como no app.
      const arquivo = ArquivoSelecionado(nome: 'video.pdf', tamanho: 5 * _mb + 1);
      // Execução
      final erro = validarArquivo(arquivo);
      // Verificação
      expect(erro, contains('O limite é 5 MB'));
    });

    test('CT04 inválido: nenhum arquivo selecionado bloqueia o envio', () {
      // Preparação
      const ArquivoSelecionado? arquivo = null;
      // Execução
      final erro = validarArquivo(arquivo);
      // Verificação
      expect(erro, 'Selecione um documento antes de enviar.');
    });

    test('CT05 inválido: formato fora de PDF/PNG/JPG é recusado', () {
      // Preparação
      final arquivo = _arquivo('planilha.xlsx', 10 * _kb);
      // Execução
      final erro = validarArquivo(arquivo);
      // Verificação
      expect(erro, 'Formato não aceito. Envie PDF, PNG ou JPG.');
    });

    test('CT06 limite: extensão em maiúsculas (FOTO.JPG) é aceita', () {
      // Preparação
      final arquivo = _arquivo('FOTO.JPG', 200 * _kb);
      // Execução
      final erro = validarArquivo(arquivo);
      // Verificação
      expect(erro, isNull);
      expect(arquivo.tipoMime, 'image/jpeg');
    });

    test('CT07 limite: arquivo vazio (0 byte) é recusado', () {
      // Preparação
      final arquivo = _arquivo('vazio.pdf', 0);
      // Execução
      final erro = validarArquivo(arquivo);
      // Verificação
      expect(erro, 'O arquivo está vazio.');
    });
  });

  group('Regra 2 — tamanho do arquivo para exibição (req. 07: B, KB, MB)', () {
    test('CT08 válido: bytes, KB e MB com vírgula decimal', () {
      // Preparação
      const entradas = [532, 1536, 2516582];
      // Execução
      final textos = entradas.map(formatarTamanho).toList();
      // Verificação
      expect(textos, ['532 B', '1,5 KB', '2,4 MB']);
    });

    test('CT09 limite: troca de unidade em 1023/1024 bytes e em 1 MB', () {
      // Preparação
      const entradas = [1023, 1024, _mb];
      // Execução
      final textos = entradas.map(formatarTamanho).toList();
      // Verificação
      expect(textos, ['1023 B', '1,0 KB', '1 MB']);
    });

    test('CT10 limite: 1 byte abaixo de 1 MB não aparece como "1024,0 KB"', () {
      // Preparação
      const bytes = _mb - 1;
      // Execução
      final texto = formatarTamanho(bytes);
      // Verificação: o arredondamento leva para a unidade seguinte.
      expect(texto, '1,0 MB');
    });

    test('CT11 limite: 0 byte', () {
      // Preparação
      const bytes = 0;
      // Execução
      final texto = formatarTamanho(bytes);
      // Verificação
      expect(texto, '0 B');
    });

    test('CT12 inválido: tamanho negativo é rejeitado', () {
      // Preparação
      const bytes = -1;
      // Execução e Verificação
      expect(() => formatarTamanho(bytes), throwsArgumentError);
    });
  });

  group('Regra 3 — campos do login (req. 01: e-mail válido e senha obrigatória)', () {
    test('CT13 válido: e-mail bem formado e senha preenchida', () {
      // Preparação
      const email = 'instrutor@exemplo.com';
      const senha = 'qualquerSenha1';
      // Execução
      final erroEmail = validarEmail(email);
      final erroSenha = validarSenhaLogin(senha);
      // Verificação
      expect(erroEmail, isNull);
      expect(erroSenha, isNull);
    });

    test('CT14 limite: espaços em volta do e-mail e domínio de 2 letras são aceitos', () {
      // Preparação
      const comEspacos = '  instrutor@exemplo.com  ';
      const dominioCurto = 'a@b.co';
      // Execução
      final erros = [validarEmail(comEspacos), validarEmail(dominioCurto)];
      // Verificação
      expect(erros, [isNull, isNull]);
    });

    test('CT15 limite: domínio de 1 letra e senha só com espaços são recusados', () {
      // Preparação
      const dominio1Letra = 'a@b.c';
      const senhaEmBranco = '   ';
      // Execução
      final erroEmail = validarEmail(dominio1Letra);
      final erroSenha = validarSenhaLogin(senhaEmBranco);
      // Verificação
      expect(erroEmail, 'E-mail inválido');
      expect(erroSenha, 'Informe a senha');
    });

    test('CT16 inválido: e-mail vazio, sem @ ou sem domínio; senha vazia', () {
      // Preparação
      const emails = ['', 'instrutor.exemplo.com', 'instrutor@exemplo'];
      // Execução
      final erros = emails.map(validarEmail).toList();
      final erroSenha = validarSenhaLogin('');
      // Verificação
      expect(erros, ['Informe o e-mail', 'E-mail inválido', 'E-mail inválido']);
      expect(erroSenha, 'Informe a senha');
    });
  });

  group('Regra 4 — códigos HTTP da API em mensagens (req. 11: 200, 401, 403 e outros)', () {
    test('CT17 válido: 200 é sucesso e não vira erro', () {
      // Preparação
      const corpo = {'Key': 'instructor-documents/u1/entregas/1_a.pdf', 'Id': 'x'};
      // Execução
      final status = statusEfetivo(200, corpo);
      // Verificação
      expect(status, inInclusiveRange(200, 299));
    });

    test('CT18 válido: 401 pede novo login; 403 informa falta de permissão', () {
      // Preparação / Execução
      final e401 = erroDoUpload(401, const {'message': 'Unauthorized'});
      final e403 = erroDoUpload(403, const {'message': 'new row violates row-level security policy'});
      // Verificação
      expect(e401.mensagem, 'Sua sessão expirou. Entre novamente.');
      expect(e401.tipo, TipoErro.autenticacao);
      expect(e403.mensagem, contains('Sem permissão'));
      expect(e403.tipo, TipoErro.permissao);
    });

    test('CT19 limite: Storage responde 400 com o código real no corpo', () {
      // Preparação: formato real do Supabase Storage.
      const tokenVencido = {'statusCode': '403', 'error': 'Unauthorized', 'message': '"exp" claim timestamp check failed'};
      const semPermissao = {'statusCode': '403', 'error': 'Unauthorized', 'message': 'new row violates row-level security policy'};
      // Execução
      final s1 = statusEfetivo(400, tokenVencido);
      final s2 = statusEfetivo(400, semPermissao);
      // Verificação: token ruim conta como 401; sem permissão continua 403.
      expect(s1, 401);
      expect(s2, 403);
    });

    test('CT20 limite: 499 é erro genérico; 500 é serviço indisponível', () {
      // Preparação / Execução
      final e499 = erroDoUpload(499, null);
      final e500 = erroDoUpload(500, null);
      // Verificação
      expect(e499.mensagem, 'Algo deu errado. Tente novamente.');
      expect(e500.mensagem, 'O serviço está indisponível no momento. Tente mais tarde.');
    });

    test('CT21 inválido: 413 e 415 explicam o motivo da recusa', () {
      // Preparação / Execução
      final e413 = erroDoUpload(413, const {'message': 'Payload too large'});
      final e415 = erroDoUpload(415, const {'message': 'mime type application/zip is not supported'});
      // Verificação
      expect(e413.mensagem, contains('tamanho máximo'));
      expect(e415.mensagem, 'Tipo de arquivo não aceito. Envie PDF, PNG ou JPG.');
    });

    test('CT22 inválido: corpo que não é JSON não derruba a conversão', () {
      // Preparação
      const corpoTexto = '<html>Bad Gateway</html>';
      // Execução
      final erro = erroDoUpload(502, corpoTexto);
      // Verificação
      expect(erro.tipo, TipoErro.servico);
    });
  });
}
