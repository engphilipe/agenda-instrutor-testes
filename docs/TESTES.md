# Documentação de testes

Projeto **Agenda Instrutor — Documentos** (Flutter). Este documento descreve como o app foi testado: o que é coberto
por testes unitários, o que é coberto pelo teste de integração, o ambiente, todos os casos de teste, as evidências
de execução, as falhas encontradas e o que não pôde ser automatizado.

## 1. Resumo

| Tipo                    | Onde                                  | Casos | Resultado          |
| ----------------------- | ------------------------------------- | ----- | ------------------ |
| Unitário — regras de negócio | `test/regras_negocio_test.dart`  | 22    | 22 passaram        |
| Unitário — serviços, upload, token, SQLite | `test/api_test.dart`, `test/documentos_test.dart`, `test/core_test.dart`, `test/persistencia_test.dart` | 43 | 43 passaram |
| Integração (API real)   | `integration_test/app_test.dart`      | 4     | 4 passaram         |
| **Total automatizado**  |                                       | **69** | **69 passaram**   |
| Verificação manual (seletor, notificação, 6 MB, 403 real) | seção 7 | 4 | 4 passaram |

Defeitos encontrados pelos testes e corrigidos: **5** (seção 6).

## 2. Estratégia de testes

**Testes unitários** (`flutter_test`, pasta `test/`) cobrem tudo que é regra e não precisa de tela nem de rede: as
regras ficam em funções puras ou classes com dependências injetáveis, então o teste chama a função com um dado
conhecido e confere a saída. Foram escolhidas quatro regras de negócio do envio de documentos e do login, cada uma
com cenários **válido, limite e inválido**:

| Regra | Função testada | Por que é regra de negócio |
| ----- | -------------- | -------------------------- |
| 1. Validação do arquivo (req. 08) | `validarArquivo` | decide se o envio é bloqueado (sem arquivo, formato, vazio, acima de 5 MB) |
| 2. Tamanho para exibição (req. 07) | `formatarTamanho` | o usuário confere o tamanho antes de enviar; trocas de unidade são limites naturais |
| 3. Campos do login (req. 01) | `validarEmail`, `validarSenhaLogin` | impede requisição de login com dado mal formado |
| 4. Códigos HTTP em mensagens (req. 11) | `statusEfetivo`, `erroDoUpload` | 200/401/403 e outros viram ação e mensagem; o Storage põe o código real no corpo |

Os demais 43 testes unitários (Etapas 2 e 3) testam os serviços com um **cliente HTTP falso** (`MockClient` do
`http` e um adaptador falso do Dio): conferem que o upload sai como `POST multipart/form-data` com
`Authorization: Bearer`, o progresso, a renovação do token no 401, o 403, o 413, a falta de internet, o
armazenamento e a remoção do token, e o SQLite offline. São rápidos e não dependem da rede.

**Teste de integração** (`integration_test`, pasta `integration_test/`) abre o **app real** e faz o que o usuário
faz — digitar, tocar, esperar a resposta — contra a **API real**. Ele cobre o que os unitários não pegam: as telas
ligadas aos serviços, o controle de acesso visto pelo usuário, o token realmente salvo e apagado no armazenamento
seguro do navegador e o upload aceito pelo servidor de verdade. Foi esse teste que encontrou o defeito D1.

Princípios seguidos:

- **Preparação → Execução → Verificação** (Arrange, Act, Assert), marcadas com comentários em cada teste.
- Testes **independentes**: cada unitário monta os próprios dados; cada teste de integração começa deslogado
  (`setUp` apaga o token) e abre o app do zero.
- **Dados conhecidos**: arquivos de tamanho exato (ex.: 5.242.880 bytes), e-mails fixos, corpos de resposta reais do
  Supabase copiados para os testes.
- Valor esperado **não foi alterado para o teste passar**: nos três casos em que o teste falhou na primeira execução
  (D2, D3, D4), a regra foi conferida e o código estava errado — o código foi corrigido.
- **Keys** nos componentes principais (`lib/chaves.dart`): o teste de integração localiza campos e botões por chave,
  não pelo texto.

### Como o seletor de arquivos nativo foi isolado

O `file_picker` abre uma janela do sistema operacional que o teste não consegue controlar. A tela de documentos não
chama o `file_picker` diretamente: ela pede o arquivo a uma interface, `SeletorArquivo`
(`lib/services/seletor_arquivo.dart`), recebida por injeção de dependência (`provider`).

- No app, `criarApp()` usa o `SeletorArquivoNativo`, que chama `FilePicker.pickFile` com filtro PDF/PNG/JPG.
- No teste, `criarApp(seletorArquivo: SeletorArquivoDeTeste())` usa uma implementação que devolve sempre o mesmo
  PDF pequeno (`comprovante-teste.pdf`), gerado em memória.

Só a escolha do arquivo é substituída. A validação, a exibição de nome e tamanho, o upload multipart com token, o
tratamento da resposta e a tela de sucesso são o código de produção. O `SeletorArquivoNativo` é verificado
manualmente (seção 7).

## 3. Ambiente

| Item                | Valor                                                                    |
| ------------------- | ------------------------------------------------------------------------ |
| Flutter             | 3.41.6 (stable)                                                          |
| Dart                | 3.11.4                                                                   |
| Sistema             | Windows 11 Pro 25H2                                                      |
| Dispositivo (integração) | Google Chrome 158.0.8127.38 com ChromeDriver 158.0.8127.38 (`flutter drive -d chrome`) |
| Testes unitários    | `flutter test` (VM do Dart, sem dispositivo)                             |
| API                 | Supabase do próprio sistema (`https://qylkbxxsjsassmszxvjo.supabase.co`), Auth + Storage |

**Como a API foi disponibilizada para os testes.** Os unitários não usam rede (cliente HTTP falso). O teste de
integração usa a API do próprio sistema — não uma API pública de terceiros — com **dados controlados**: no
`setUpAll`, o teste cria pela própria API dois usuários fictícios novos (um instrutor e um aluno), com e-mail
`teste-integracao-…@convidado.agendainstrutor.app` e senha sorteados a cada execução. Assim cada execução parte de
um estado conhecido (usuário sem nenhum documento), não depende de dados de outras pessoas e não grava credenciais no
repositório. O isolamento entre usuários é garantido pelo servidor (RLS: cada token só enxerga a própria pasta).

Por que Chrome: nesta máquina não há Android SDK nem Visual Studio, então o único dispositivo compatível disponível
foi o navegador. O mesmo arquivo roda no Android sem mudança (`flutter test integration_test/app_test.dart` com o
emulador aberto); a pasta `test_driver/` existe só para o `flutter drive` no Chrome.

## 4. Como executar

```bash
flutter pub get

# Unitários (65 casos)
flutter test

# Integração — Android (emulador ou aparelho conectado)
flutter test integration_test/app_test.dart

# Integração — Chrome (precisa do ChromeDriver da mesma versão do Chrome rodando na porta 4444)
chromedriver --port=4444
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart -d chrome
```

Para apontar os testes de integração para outro projeto Supabase (por exemplo, um local com `supabase start`):
`--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...`.

## 5. Casos de teste

Legenda: **Obtido** = resultado da última execução (03/12/2026, evidências na seção 8).

### 5.1 Regras de negócio — `test/regras_negocio_test.dart`

| ID   | Req.   | Tipo     | Descrição | Resultado esperado | Obtido | Status |
| ---- | ------ | -------- | --------- | ------------------ | ------ | ------ |
| CT01 | 08     | Unitário | Válido: PDF de 1 MB | Arquivo aceito (`null`) | Aceito | ✅ Passou |
| CT02 | 08     | Unitário | Limite: arquivo com exatamente 5 MB (5.242.880 bytes) | Arquivo aceito | Aceito | ✅ Passou |
| CT03 | 08     | Unitário | Inválido: 5 MB + 1 byte | Envio bloqueado com "O limite é 5 MB" | Bloqueado com a mensagem | ✅ Passou |
| CT04 | 08     | Unitário | Inválido: nenhum arquivo selecionado | "Selecione um documento antes de enviar." | Mensagem exibida | ✅ Passou |
| CT05 | 06, 08 | Unitário | Inválido: `planilha.xlsx` | "Formato não aceito. Envie PDF, PNG ou JPG." | Mensagem exibida | ✅ Passou |
| CT06 | 06     | Unitário | Limite: `FOTO.JPG` (extensão maiúscula) | Aceito, tipo `image/jpeg` | Aceito, `image/jpeg` | ✅ Passou |
| CT07 | 08     | Unitário | Limite: arquivo de 0 byte | "O arquivo está vazio." | Mensagem exibida | ✅ Passou |
| CT08 | 07     | Unitário | Válido: 532 B, 1.536 B e 2.516.582 B | `532 B`, `1,5 KB`, `2,4 MB` | Igual | ✅ Passou |
| CT09 | 07     | Unitário | Limite: 1.023 B, 1.024 B e 1.048.576 B | `1023 B`, `1,0 KB`, `1 MB` | Igual | ✅ Passou |
| CT10 | 07     | Unitário | Limite: 1.048.575 B (1 byte abaixo de 1 MB) | `1,0 MB` | `1,0 MB` (antes da correção: `1024,0 KB` — D2) | ✅ Passou |
| CT11 | 07     | Unitário | Limite: 0 byte | `0 B` | `0 B` | ✅ Passou |
| CT12 | 07     | Unitário | Inválido: tamanho negativo (−1) | `ArgumentError` | `ArgumentError` (antes: `-1 B` — D3) | ✅ Passou |
| CT13 | 01     | Unitário | Válido: `instrutor@exemplo.com` e senha preenchida | Sem erro nos dois campos | Sem erro | ✅ Passou |
| CT14 | 01     | Unitário | Limite: e-mail com espaços nas pontas; domínio de 2 letras (`a@b.co`) | Aceitos | Aceitos | ✅ Passou |
| CT15 | 01     | Unitário | Limite: domínio de 1 letra (`a@b.c`); senha só com espaços | "E-mail inválido"; "Informe a senha" | Igual (antes: "Senha obrigatório" — D4) | ✅ Passou |
| CT16 | 01     | Unitário | Inválido: e-mail vazio, sem `@`, sem domínio; senha vazia | "Informe o e-mail", "E-mail inválido" ×2; "Informe a senha" | Igual | ✅ Passou |
| CT17 | 11     | Unitário | Válido: resposta 200 do upload | Tratada como sucesso | 200 | ✅ Passou |
| CT18 | 11, 05 | Unitário | Válido: 401 e 403 no upload | 401 → "Sua sessão expirou…"; 403 → "Sem permissão…" | Igual | ✅ Passou |
| CT19 | 11     | Unitário | Limite: Storage responde 400 com o código real no corpo | Token vencido → 401; RLS → 403 | 401 e 403 | ✅ Passou |
| CT20 | 11     | Unitário | Limite: 499 e 500 | 499 → erro genérico; 500 → "serviço indisponível" | Igual | ✅ Passou |
| CT21 | 11     | Unitário | Inválido: 413 e 415 | Mensagens de tamanho máximo e de tipo não aceito | Igual | ✅ Passou |
| CT22 | 11     | Unitário | Inválido: corpo HTML (502) em vez de JSON | Não quebra; erro de serviço | `TipoErro.servico` | ✅ Passou |

### 5.2 Integração — `integration_test/app_test.dart` (API real)

| ID   | Req. | Tipo | Descrição | Resultado esperado | Obtido | Status |
| ---- | ---- | ---- | --------- | ------------------ | ------ | ------ |
| CT23 | 01, 02, 03, 05 | Integração | Abrir o app, preencher e-mail e senha do instrutor fictício, tocar em Entrar | Área restrita exibida; token salvo no armazenamento seguro | Área restrita exibida; token salvo | ✅ Passou |
| CT24 | 01, 02, 11 | Integração | Login com senha incorreta | "E-mail ou senha incorretos."; continua no login; nenhum token salvo | Igual | ✅ Passou |
| CT25 | 05 | Integração | Login com o aluno fictício (autenticado, sem permissão) | Tela "Acesso restrito"; sem abas de agenda/documentos | Igual | ✅ Passou |
| CT26 | 04, 06–11, 13 | Integração | Fluxo completo: Enviar sem arquivo → selecionar → conferir nome e tamanho → enviar → sucesso → sair | Envio bloqueado com mensagem; nome e tamanho na tela; upload aceito pela API e "enviado com sucesso"; após sair, tela de login e token apagado | Igual (antes da correção D1: "Algo deu errado") | ✅ Passou |

### 5.3 Serviços, upload, token e SQLite (Etapas 2 e 3)

| ID   | Req. | Tipo | Descrição (arquivo: teste) | Resultado esperado | Obtido | Status |
| ---- | ---- | ---- | -------------------------- | ------------------ | ------ | ------ |
| CT27 | 06, 08 | Unitário | documentos: sem arquivo selecionado | Mensagem de seleção obrigatória | Conforme esperado | ✅ Passou |
| CT28 | 06 | Unitário | documentos: formato fora de PDF/PNG/JPG | Recusado | Conforme esperado | ✅ Passou |
| CT29 | 08 | Unitário | documentos: acima de 5 MB sem carregar o conteúdo | Recusado sem ler os bytes | Conforme esperado | ✅ Passou |
| CT30 | 06, 08 | Unitário | documentos: PDF, PNG e JPG dentro do limite | Aceitos | Conforme esperado | ✅ Passou |
| CT31 | 07 | Unitário | documentos: nome e tamanho exibidos | Nome e tamanho formatados | Conforme esperado | ✅ Passou |
| CT32 | 04, 09, 10 | Unitário | upload 200: POST multipart com `Authorization: Bearer` e progresso | Método POST, `multipart/form-data`, campo `arquivo`, Bearer, progresso até 100% | Conforme esperado | ✅ Passou |
| CT33 | 08 | Unitário | upload: não envia nada sem arquivo válido | Nenhuma requisição | Conforme esperado | ✅ Passou |
| CT34 | 04, 11 | Unitário | upload 401: renova o token e envia de novo | 2ª tentativa com o token novo | Conforme esperado | ✅ Passou |
| CT35 | 11 | Unitário | upload 401 sem renovação | "Sua sessão expirou" | Conforme esperado | ✅ Passou |
| CT36 | 05, 11 | Unitário | upload 403: pasta de outro usuário | "Sem permissão" | Conforme esperado | ✅ Passou |
| CT37 | 11 | Unitário | upload 413: arquivo grande para o servidor | Mensagem de tamanho | Conforme esperado | ✅ Passou |
| CT38 | 11 | Unitário | upload sem internet | Erro de conexão | Conforme esperado | ✅ Passou |
| CT39 | 04 | Unitário | listar documentos enviados (pasta do usuário) | Lista com nome, tamanho e data | Conforme esperado | ✅ Passou |
| CT40 | — | Unitário | excluir: DELETE com o caminho no corpo | Requisição correta | Conforme esperado | ✅ Passou |
| CT41 | 11 | Unitário | Storage: token inválido no corpo conta como 401; 403 continua 403 | 401 / 403 | Conforme esperado | ✅ Passou |
| CT42 | 02, 03, 04, 13 | Unitário | login guarda o token, requisições usam Bearer e logout apaga | Token salvo, enviado e apagado | Conforme esperado | ✅ Passou |
| CT43 | 03 | Unitário | ao abrir o app, restaura a sessão salva | Sessão restaurada | Conforme esperado | ✅ Passou |
| CT44 | 04 | Unitário | api: envia apikey e token e converte o JSON em objeto Dart | Cabeçalhos e objeto corretos | Conforme esperado | ✅ Passou |
| CT45 | 04, 11 | Unitário | api: renova o token vencido e repete a requisição | Repetida com token novo | Conforme esperado | ✅ Passou |
| CT46 | 11 | Unitário | api: falha de rede vira erro de conexão | Erro de conexão | Conforme esperado | ✅ Passou |
| CT47 | 11 | Unitário | api: status 404 e 500 viram mensagens | Mensagens em português | Conforme esperado | ✅ Passou |
| CT48 | 11 | Unitário | api: JSON fora do formato não derruba o app | Erro de resposta inesperada | Conforme esperado | ✅ Passou |
| CT49 | — | Unitário | api: veículos POST, PUT e DELETE | Requisições corretas | Conforme esperado | ✅ Passou |
| CT50 | 01 | Unitário | core: validador de e-mail | Aceita/recusa corretamente | Conforme esperado | ✅ Passou |
| CT51 | — | Unitário | core: senha do cadastro exige 8 caracteres com letras e números | Regra aplicada | Conforme esperado | ✅ Passou |
| CT52 | — | Unitário | core: telefone com DDD | Regra aplicada | Conforme esperado | ✅ Passou |
| CT53 | — | Unitário | core: veículo (modelo e ano) | Regra aplicada | Conforme esperado | ✅ Passou |
| CT54 | — | Unitário | core: moeda, telefone e aula formatados | Textos em pt-BR | Conforme esperado | ✅ Passou |
| CT55 | 11 | Unitário | core: código de regra do banco vira mensagem | Mensagem em português | Conforme esperado | ✅ Passou |
| CT56 | 11 | Unitário | core: erros do Auth, de formato e do servidor | Mensagens corretas | Conforme esperado | ✅ Passou |
| CT57 | — | Unitário | core: hora local vira instante UTC (São Paulo) | Conversão correta | Conforme esperado | ✅ Passou |
| CT58 | — | Unitário | core: instante perto da meia-noite UTC cai no dia anterior em SP | Dia correto | Conforme esperado | ✅ Passou |
| CT59 | — | Unitário | core: datas e horas em texto | Formato correto | Conforme esperado | ✅ Passou |
| CT60 | — | Unitário | core: grade de 50 em 50 minutos, de 04:00 a 22:20 | 23 horários | Conforme esperado | ✅ Passou |
| CT61 | — | Unitário | core: regra semanal abre; bloqueio fecha; extra abre; aula ocupa | Grade correta | Conforme esperado | ✅ Passou |
| CT62 | — | Unitário | core: horário que já começou não é agendável | Não agendável | Conforme esperado | ✅ Passou |
| CT63 | — | Unitário | core: semana padrão ↔ regras agrupa horários consecutivos | Agrupamento correto | Conforme esperado | ✅ Passou |
| CT64 | — | Unitário | core: última aula do dia fecha a regra em 23:10 | 23:10 | Conforme esperado | ✅ Passou |
| CT65 | — | Unitário | SQLite: inserir, listar, marcar como sincronizada e excluir | CRUD local correto | Conforme esperado | ✅ Passou |
| CT66 | — | Unitário | cópia offline: com rede salva; sem rede devolve a cópia | Cópia usada | Conforme esperado | ✅ Passou |
| CT67 | 11 | Unitário | cópia offline: sem rede e sem cópia, o erro chega à tela | Erro de conexão | Conforme esperado | ✅ Passou |
| CT68 | — | Unitário | aula lançada sem internet é enviada quando a rede volta | Sincronizada | Conforme esperado | ✅ Passou |
| CT69 | — | Unitário | aula recusada pelo servidor guarda o motivo | Não reenvia sozinha | Conforme esperado | ✅ Passou |

"—" = funcionalidade do tema (agenda, veículos, offline) sem requisito numerado neste enunciado.

## 6. Falhas encontradas e corrigidas

| ID | Encontrada por | Defeito | Correção | Commit |
| -- | -------------- | ------- | -------- | ------ |
| D1 | CT26 (integração) | Depois de um upload **aceito pela API (200)**, a tela mostrava "Algo deu errado. Tente novamente." em modo debug. `Carregador.recarregar()` chamava `setState(() => _futuro = futuro)`: a *arrow* devolve o `Future`, e o Flutter recusa callbacks de `setState` que retornam `Future`. Os unitários não pegavam porque testam o serviço, não a tela. | `setState(() { _futuro = futuro; })` em `lib/widgets/comuns.dart` | `e3cf1e8` |
| D2 | CT10 (unitário) | 1.048.575 bytes apareciam como "1024,0 KB" (o arredondamento passava do limite da unidade). | `formatarTamanho` arredonda o KB antes de escolher a unidade → "1,0 MB" | `f9ff173` |
| D3 | CT12 (unitário) | Tamanho negativo era formatado ("-1 B") em vez de rejeitado. | `ArgumentError` para valor negativo | `f9ff173` |
| D4 | CT15/CT16 (unitário) | A tela de login mostrava "Senha obrigatório" (concordância errada; a função genérica `obrigatorio()` sempre usava o masculino). | `validarSenhaLogin` com "Informe a senha", no mesmo padrão de "Informe o e-mail"; a função genérica, sem outro uso, foi removida. O teste continua exigindo a mesma regra (senha preenchida); só o texto esperado acompanhou a mensagem corrigida. | `f9ff173` |
| D5 | `flutter analyze` | Ao remover um diagnóstico temporário do teste de integração, o `fail()` do tempo esgotado foi apagado junto: a espera passava a terminar em silêncio. | `fail()` restaurado; teste de integração executado de novo (4/4) | `f4cc826` |

Para investigar D1, o teste de integração ganhou um diagnóstico: quando o tempo de espera acaba, a falha informa a
mensagem que estava na tela, se havia aviso (SnackBar) e se o envio ainda estava em andamento.

## 7. O que não foi testado automaticamente e como foi verificado

Executados em 03/12/2026 com o **build de release para web** (`flutter build web --release`, servido em
`http://localhost:8090`) e a API real, com contas de convidado (instrutor) criadas na hora.

| ID | O quê | Por que não é automatizável | Como foi verificado | Resultado | Status |
| -- | ----- | --------------------------- | ------------------- | --------- | ------ |
| CT-M01 | Seletor de arquivos real (`SeletorArquivoNativo` / `file_picker`) e upload de um PDF real | A janela de escolha é do sistema operacional | Na web, o `file_picker` cria um `<input type=file>` e lê o arquivo no evento `change`. Só a escolha na janela foi substituída (um script entrega o arquivo `CNH-instrutor.pdf`, 123.075 bytes, ao input); o resto é o código de produção. Também foi testado o cancelamento (evento `cancel`, sem arquivo). | Filtro do input: `.pdf, .png, .jpg, .jpeg`, um arquivo por vez. Cancelar: tela inalterada, sem erro. PDF: nome e `120,2 KB` exibidos, upload aceito pela API, arquivo listado em "Enviados" | ✅ Passou |
| CT-M02 | Notificação local "Documento enviado" | A notificação é desenhada pelo sistema/navegador, fora da árvore de widgets | **Permissão negada** (painel do navegador do Claude, que bloqueia notificações): enviar e conferir o aviso na tela. **Permissão concedida** (Chrome separado, perfil temporário, permissão `notifications` concedida à origem): enviar e consultar `registration.getNotifications()` do service worker do plugin | Negada: upload concluído e "(As notificações estão bloqueadas neste aparelho/navegador.)" na tela. Concedida: sucesso sem o aviso e notificação registrada com título **"Documento enviado"** e corpo **"CNH-instrutor.pdf" foi recebido pelo servidor com sucesso.** | ✅ Passou |
| CT-M03 | Arquivo real acima de 5 MB pelo seletor | Depende do seletor | Mesmo procedimento do CT-M01 com `documento-grande-6MB.pdf` (6.291.651 bytes); depois tocar em Enviar e conferir as requisições de rede | "O arquivo tem 6,0 MB. O limite é 5 MB." e **nenhuma** requisição de upload enviada | ✅ Passou |
| CT-M04 | 403 real do servidor | O app nunca monta um caminho fora da pasta do usuário | Script [`ct-m04_403_servidor.py`](evidencias/ct-m04_403_servidor.py) contra a API real: dois instrutores fictícios A e B | A na própria pasta: **200**. A na pasta de B: 400 com `statusCode` **403** (RLS). Sem token: 403. Token adulterado: 403 "signature verification failed" (o app trata como **401**). Pasta de B continua vazia | ✅ Passou |

Observações:

- No CT-M02 com permissão concedida, o Windows não exibiu o balão na tela para o Chrome controlado por automação; a
  existência da notificação foi confirmada pelo próprio navegador (`getNotifications()`). Em um aparelho Android ou
  num Chrome comum ela aparece como balão do sistema.
- O CT-M01 não exercita a janela do Windows/Android em si (ela é do sistema operacional), e sim tudo o que o app faz
  com o arquivo escolhido nela.

Limitações conhecidas:

- O teste de integração roda no Chrome (único dispositivo disponível na máquina de desenvolvimento). Não foi executado
  em emulador Android nesta entrega.
- Cada execução do teste de integração cria dois usuários fictícios e um documento de teste no projeto Supabase; eles
  usam o domínio das contas de convidado e não são apagados automaticamente pelo teste.
- O servidor confere a **pasta** do usuário no Storage, não o **perfil**: o bloqueio do aluno para enviar documentos é
  feito pelo app (detalhes em [`API.md`](API.md#autenticação--autorização--o-que-fica-onde)).

## 8. Evidências

Saídas completas do terminal, da última execução:

- [`evidencias/flutter_test.txt`](evidencias/flutter_test.txt) — `flutter test --reporter expanded`: **65 testes, todos passaram**.
- [`evidencias/integration_test.txt`](evidencias/integration_test.txt) — `flutter drive … -d chrome`: **4 testes, todos passaram**.
- Verificação manual (seção 7):
  - [`ct-m01_seletor_cancelado.jpg`](evidencias/ct-m01_seletor_cancelado.jpg) — seletor cancelado, tela inalterada
  - [`ct-m01_pdf_enviado_notificacao_negada.jpg`](evidencias/ct-m01_pdf_enviado_notificacao_negada.jpg) — PDF real enviado; aviso de notificação bloqueada
  - [`ct-m02_pdf_selecionado.png`](evidencias/ct-m02_pdf_selecionado.png) — nome e tamanho antes do envio
  - [`ct-m02_enviado_notificacao_permitida.png`](evidencias/ct-m02_enviado_notificacao_permitida.png) — sucesso com notificação permitida
  - [`ct-m03_arquivo_6mb_bloqueado.jpg`](evidencias/ct-m03_arquivo_6mb_bloqueado.jpg) — arquivo de 6 MB bloqueado
  - [`ct-m04_403_servidor.txt`](evidencias/ct-m04_403_servidor.txt) — respostas reais do Storage (200, 403, 403, 401)
  - [`ct25_aluno_acesso_restrito.png`](evidencias/ct25_aluno_acesso_restrito.png) — conta de aluno sem acesso

Trecho final de cada uma:

```text
$ flutter test --reporter expanded
...
00:00 +64: test/regras_negocio_test.dart: Regra 4 — códigos HTTP da API em mensagens (req. 11: 200, 401, 403 e outros) CT22 inválido: corpo que não é JSON não derruba a conversão
00:00 +65: All tests passed!
```

```text
$ flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart -d chrome
...
00:00 +1: CT23: login com credenciais válidas exibe a área restrita
00:02 +2: CT24: login com senha incorreta mostra erro e não entra
00:03 +3: CT25: usuário autenticado sem permissão (aluno) não acessa a área restrita
00:04 +4: CT26: fluxo completo — enviar sem arquivo, selecionar, enviar, sucesso e logout
All tests passed.
```

Execução que revelou o defeito D1 (antes da correção):

```text
00:04 +4: CT-I04: fluxo completo — enviar sem arquivo, selecionar, enviar, sucesso e logout
Tempo esgotado esperando: Found 0 widgets with text containing enviado com sucesso: [] | mensagem na
tela: (Algo deu errado. Tente novamente.) | snackbars: 0 | enviando: false
00:46 +5 -1: Some tests failed.
```

Primeira execução dos testes de regras de negócio (antes das correções D2–D4):

```text
CT10 limite: 1 byte abaixo de 1 MB não aparece como "1024,0 KB" [E]
  Expected: '1,0 MB'
    Actual: '1024,0 KB'
CT12 inválido: tamanho negativo é rejeitado [E]
  Expected: throws <Instance of 'ArgumentError'>
    Actual: <Closure: () => String>
CT15 limite: domínio de 1 letra e senha só com espaços são recusados [E]
  Expected: 'Senha obrigatória'
    Actual: 'Senha obrigatório'
00:00 +18 -4: Some tests failed.
```
