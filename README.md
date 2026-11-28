# Agenda Instrutor — Entrega de Documentos (Flutter) · Etapa 3

Aplicativo **Flutter/Dart** (Android e Web) em que o **instrutor de direção** faz login, envia documentos
(PDF, PNG ou JPG) para a API com barra de progresso e recebe uma **notificação local** quando o envio é concluído.

Este projeto continua o trabalho da Etapa 2 ([agenda-instrutor-flutter](https://github.com/engphilipe/agenda-instrutor-flutter)):
a agenda de aulas, os horários, os veículos e o perfil continuam no app. A Etapa 3 acrescentou a autenticação
por token com armazenamento seguro, o controle de acesso por perfil, o upload de documentos e as notificações.

**Versão web publicada:** https://engphilipe.github.io/agenda-instrutor-documentos/ — gerada a cada push na
`main` pelo workflow `.github/workflows/pages.yml`, que também roda `flutter analyze`, `flutter test` e gera o
**APK do Android** (aba *Actions* → execução mais recente → *Artifacts* → `agenda-instrutor-apk`).

## Como testar (sem cadastro)

1. Na tela de login, toque em **Entrar como convidado**. O app cria uma conta de instrutor de teste na hora e recebe
   o token de acesso.
2. Abra a aba **Documentos**.
3. Toque em **Enviar** sem escolher nada: o envio é bloqueado ("Selecione um documento antes de enviar").
4. Toque em **Selecionar documento**, escolha um PDF, PNG ou JPG e confira o **nome e o tamanho**. Um arquivo acima
   de 5 MB ou de outro formato é recusado na hora.
5. Toque em **Enviar**: a barra mostra o progresso. Ao terminar, aparece a **notificação** "Documento enviado" e o
   arquivo entra na lista **Enviados** (tocar abre o arquivo; a lixeira exclui).
6. **Perfil → Sair**: o token é apagado e as telas protegidas deixam de abrir.
7. Para ver o **controle de acesso**, use **Testar com uma conta sem permissão (aluno)**: a conta entra, mas não
   acessa a agenda nem os documentos.

> **Notificações no navegador:** o navegador pede permissão no primeiro envio. No **iPhone (Safari)** a web só
> exibe notificações se o site for adicionado à tela de início; fora disso, o app avisa o resultado dentro da tela.
> No **Android** (APK ou Chrome) a notificação aparece normalmente.

## Requisitos da Etapa 3 × onde estão no código

| Nº | Requisito                    | Como foi feito                                                                                                                                                                                         | Onde                                                                    |
| -- | ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------- |
| 01 | Tela de login                | E-mail e senha com validação.                                                                                                                                                                         | `screens/auth/entrar.dart`                                              |
| 02 | Autenticação por token       | `POST /auth/v1/token?grant_type=password` → a API devolve `access_token` (JWT), `refresh_token` e validade.                                                                                           | `services/auth_service.dart`                                            |
| 03 | Armazenamento do token       | **flutter_secure_storage**: Keystore no Android, Keychain no iOS, cifrado (AES-GCM/WebCrypto) no navegador. O token não vai para SharedPreferences nem SQLite.                                          | `services/token_storage.dart`, `state/sessao.dart`                      |
| 04 | Requisições autenticadas     | Todas as requisições protegidas levam `Authorization: Bearer <token>` (http e Dio). Token vencido é renovado com o refresh token e a requisição é repetida uma vez.                                     | `services/api_service.dart`, `services/documentos_service.dart`         |
| 05 | Controle de acesso           | Sem login, só a tela de entrar. Logado, só a conta **instrutor** acessa a agenda e os documentos; a conta de aluno vê "Acesso restrito". No servidor, as policies (RLS) deixam cada usuário ler e gravar só na própria pasta. | `main.dart` (`Raiz`), policies do bucket                                |
| 06 | Seleção de arquivos          | **file_picker** com filtro `pdf`, `png`, `jpg`, `jpeg`. Cancelar o seletor não gera erro.                                                                                                             | `screens/instrutor/documentos_tela.dart`                                |
| 07 | Informações do arquivo       | Nome e tamanho (ex.: `391,0 KB`) antes do envio.                                                                                                                                                       | `documentos_tela.dart`, `utils/formatacao.dart`                         |
| 08 | Validação                    | Bloqueia o envio sem arquivo, com formato diferente de PDF/PNG/JPG ou **acima de 5 MB** (limite do grupo, igual ao do servidor). Arquivo grande nem é carregado na memória.                             | `utils/validadores.dart` (`validarArquivo`)                             |
| 09 | Upload para API              | **Dio** + `FormData`/`MultipartFile`: `POST /storage/v1/object/instructor-documents/<usuário>/entregas/<arquivo>` em `multipart/form-data`, campo `arquivo`, com o tipo MIME correto.                  | `services/documentos_service.dart`                                      |
| 10 | Progresso do upload          | `onSendProgress` → `LinearProgressIndicator` + "45% (180 KB de 391 KB)".                                                                                                                               | `documentos_tela.dart`                                                  |
| 11 | Tratamento de respostas      | **200** sucesso; **401** token inválido/vencido → renova e tenta de novo, senão "Sua sessão expirou"; **403** "Sem permissão…"; 413 arquivo grande; 415 tipo não aceito; 5xx, timeout e sem internet com mensagem própria. | `utils/erros.dart` (`statusEfetivo`, `erroDoUpload`)                    |
| 12 | Notificação                  | **flutter_local_notifications** (Android e web): "Documento enviado" só depois da confirmação de sucesso da API. Permissão pedida no toque em "Enviar".                                                 | `services/notificacao_service.dart`                                     |
| 13 | Logout                       | Apaga o token do armazenamento seguro e a cópia local dos dados, avisa a API (`/auth/v1/logout`) e volta para o login.                                                                                  | `state/sessao.dart` (`sair`)                                            |

### Contrato da API de documentos (Supabase Storage)

| Operação | Requisição                                                                                       | Resposta de sucesso                        |
| -------- | ------------------------------------------------------------------------------------------------ | ------------------------------------------ |
| Login    | `POST /auth/v1/token?grant_type=password` · JSON `{email, password}`                             | `200` `{access_token, refresh_token, ...}` |
| Enviar   | `POST /storage/v1/object/instructor-documents/<id>/entregas/<arquivo>` · `multipart/form-data`   | `200` `{Key, Id}`                          |
| Listar   | `POST /storage/v1/object/list/instructor-documents` · `{prefix: "<id>/entregas/"}`               | `200` lista com nome, tamanho e data       |
| Abrir    | `POST /storage/v1/object/sign/instructor-documents/<caminho>` · `{expiresIn: 300}`               | `200` link temporário (5 min)              |
| Excluir  | `DELETE /storage/v1/object/instructor-documents` · `{prefixes: [<caminho>]}`                     | `200` arquivos removidos                   |

Regras do servidor: bucket **privado**, só `application/pdf`, `image/png`, `image/jpeg`, até **5 MB**, e cada usuário
só grava, lê e apaga dentro da pasta com o próprio id (o `sub` do token).

O Storage responde os erros de permissão e de token com HTTP `400` e o código real no corpo, por exemplo
`{"statusCode": "403", "message": "new row violates row-level security policy"}` ou
`{"statusCode": "403", "message": "JWS Protected Header is invalid"}`. O app lê esse código (`statusEfetivo`): token
inválido ou vencido vira **401**, sem permissão continua **403**.

### Fluxo

```
Login (e-mail + senha) ──POST /auth/v1/token──▶ API devolve o token
        │                                              │
        │                         token salvo no armazenamento seguro
        ▼
Documentos: selecionar (file_picker) → nome e tamanho → validação
        │
        └─POST multipart/form-data + Authorization: Bearer──▶ Storage valida token, pasta, tipo e tamanho
                         │ progresso (onSendProgress)                  │
                         ▼                                             ▼
                  barra de progresso                     200 → notificação local "Documento enviado"
                                                         401 → renova o token / volta ao login
                                                         403 → "Sem permissão"
```

## Funcionalidades da Etapa 2 (continuam no app)

| Tela         | O que faz                                                                                                                                         |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Agenda**   | Os 23 horários do dia (aulas de 50 min, de 04:00 a 22:20): aulas, horários abertos e fechados. Lançar aula, cancelar, registrar concluída/falta. |
| **Horários** | Semana padrão: quais horários ficam abertos em cada dia da semana.                                                                               |
| **Veículos** | Listar, cadastrar, editar e excluir veículos (GET, POST, PUT, DELETE).                                                                           |
| **Perfil**   | Nome, telefone e sair.                                                                                                                            |

Persistência local com **SQLite** (cópia das consultas para usar sem internet e aulas lançadas offline, sincronizadas
depois).

## Arquitetura

```
lib/
├── main.dart                     inicialização, injeção de dependências (provider) e controle de acesso
├── config.dart                   URL e chave pública do Supabase, limite de 5 MB
├── models/                       documento.dart, aula.dart, perfil.dart, sessao_auth.dart, veiculo.dart …
├── services/
│   ├── api_service.dart          cliente HTTP (http): cabeçalhos, Bearer, timeout, status, renovação do token
│   ├── auth_service.dart         login, cadastro, convidado, renovação e logout
│   ├── token_storage.dart        token no armazenamento seguro (flutter_secure_storage)
│   ├── documentos_service.dart   upload multipart com progresso (Dio), listar, abrir e excluir
│   ├── notificacao_service.dart  notificações locais (flutter_local_notifications)
│   └── …                         agenda, aulas, veículos, perfil, sincronização
├── database/ e repositories/     SQLite (cache e aulas offline)
├── state/sessao.dart             sessão (ChangeNotifier): login, restauração e logout
├── screens/                      auth, instrutor (agenda, horários, veículos, documentos), perfil
├── widgets/ · theme/ · utils/    componentes, tema, erros, validadores e formatação
test/                             43 testes (upload multipart, 200/401/403/413, validação, token e logout, SQLite…)
```

As telas não montam requisições; os services não desenham nada.

## Como rodar

Pré-requisitos: Flutter 3.41+ (Dart 3.11+). Para Android: Android Studio com SDK e um emulador ou aparelho.

```bash
flutter pub get
flutter run -d chrome      # navegador
flutter run -d android     # emulador ou aparelho
flutter build apk --release
flutter test
flutter analyze
```

> O Gradle do projeto (8.14) precisa de Java 17 a 24. Se o seu Java padrão for mais novo, aponte para o JDK do
> Android Studio: `flutter config --jdk-dir="C:\Program Files\Android\Android Studio\jbr"`.

**Android:** o app pede permissão de notificação (Android 13+) no primeiro envio. O manifesto declara `INTERNET` e
`POST_NOTIFICATIONS`, e o Gradle ativa o *core library desugaring* exigido pelo `flutter_local_notifications`.

**Web:** o `flutter_local_notifications` registra o próprio service worker
(`assets/packages/flutter_local_notifications_web/web/notifications_service_worker.js`). O SQLite web usa
`web/sqflite_sw.js` e `web/sqlite3.wasm` (gerados por `dart run sqflite_common_ffi_web:setup`).

### Backend

O app usa um backend real (Supabase: PostgreSQL + Auth + Storage). A URL e a chave pública podem ser trocadas no
build, sem alterar o código:

```bash
flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_KEY=sb_publishable_xxx
```

A chave *publishable* é pública por natureza (vai dentro do app); não é senha nem token. Quem protege os dados é o
token do usuário somado às policies do banco e do Storage.

## Segurança — o que o app faz e o que fica com o servidor

- O token nunca é impresso em logs nem mostrado na tela.
- No navegador, o armazenamento seguro cifra o token, mas a chave da cifra também fica no próprio navegador: protege
  contra leitura casual, não contra quem controla o computador. No Android, a chave fica no Keystore do sistema.
- Esconder telas no app é só organização da interface. Quem impede o acesso de fato é o servidor: sem token válido
  a API responde 401; fora da própria pasta, 403.
- O logout apaga o token do aparelho e avisa a API; um token já emitido continua válido até expirar (1 hora).
