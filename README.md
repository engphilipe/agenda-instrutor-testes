# Agenda Instrutor — Documentos (Flutter)

Aplicativo **Flutter/Dart** (Android e Web) do sistema **Agenda Instrutor**, para **instrutores de direção
autônomos**. Trabalho final de *Desenvolvimento de Aplicações Móveis e Distribuídas*: API REST real, autenticação
por token, upload de arquivos, notificação local, **testes automatizados** e **documentação técnica**.

## Tema e objetivo

**Tema:** gestão do instrutor de direção — agenda de aulas e entrega de documentos.

**Objetivo:** o instrutor entra com e-mail e senha, organiza a agenda (aulas de 50 minutos, horários abertos,
veículos) e **envia os documentos que comprovam que pode dar aulas** para a plataforma, que os guarda em um
armazenamento privado.

**O que o arquivo enviado representa:** um **documento do instrutor** — por exemplo a CNH com a observação EAR, a
credencial de instrutor emitida pelo Detran, o certificado do curso de instrutor ou o documento do veículo usado nas
aulas. São aceitos **PDF, PNG ou JPG de até 5 MB**. Só o próprio instrutor (e os administradores da plataforma)
consegue ver os arquivos.

Este repositório continua o trabalho das etapas anteriores
([agenda-instrutor-flutter](https://github.com/engphilipe/agenda-instrutor-flutter) → agenda-instrutor-documentos)
e acrescenta os testes de integração, a reorganização dos testes unitários, as correções encontradas pelos testes e
a documentação.

## Funcionalidades

| Tela | O que faz |
| ---- | --------- |
| **Login** | E-mail e senha enviados à API; recebe e guarda o token. Também: cadastro, *Entrar como convidado* (cria uma conta de instrutor de teste na hora) e *Testar com uma conta sem permissão (aluno)*. |
| **Documentos** | Selecionar PDF/PNG/JPG, conferir nome e tamanho, enviar com barra de progresso, notificação local ao concluir; lista dos enviados (abrir e excluir). |
| **Agenda** | Os 23 horários do dia (04:00 a 22:20): aulas, horários abertos e fechados; lançar, cancelar e registrar aula concluída ou falta. |
| **Horários** | Semana padrão: quais horários ficam abertos em cada dia. |
| **Veículos** | Listar, cadastrar, editar e excluir (GET, POST, PUT, DELETE). |
| **Perfil** | Nome, telefone e **Sair** (logout). |

Controle de acesso: sem login só existe a tela de entrar; uma conta de **aluno** autentica, mas vê "Acesso restrito a
instrutores"; só a conta de **instrutor** acessa as telas acima. O servidor aplica as mesmas regras (RLS).

### Requisitos 01–13 × onde estão no código

| Nº | Requisito | Como foi feito | Onde |
| -- | --------- | -------------- | ---- |
| 01 | Tela de login | E-mail e senha com validação | `screens/auth/entrar.dart`, `utils/validadores.dart` |
| 02 | Autenticação por token | `POST /auth/v1/token?grant_type=password` devolve `access_token` (JWT) e `refresh_token` | `services/auth_service.dart` |
| 03 | Armazenamento do token | `flutter_secure_storage` (Keystore no Android, Keychain no iOS, WebCrypto no navegador); nunca em SharedPreferences ou SQLite | `services/token_storage.dart`, `state/sessao.dart` |
| 04 | Requisições autenticadas | `Authorization: Bearer <token>` em toda requisição protegida (http e Dio); token vencido é renovado e a requisição repetida uma vez | `services/api_service.dart`, `services/documentos_service.dart` |
| 05 | Controle de acesso | Telas por estado da sessão e perfil (`instructor`/`student`); RLS no servidor | `app.dart` (`Raiz`) |
| 06 | Seleção de arquivos | `file_picker` filtrado em `pdf`, `png`, `jpg`, `jpeg`; cancelar não é erro | `services/seletor_arquivo.dart` |
| 07 | Informações do arquivo | Nome e tamanho (ex.: `391,0 KB`) antes do envio | `screens/instrutor/documentos_tela.dart`, `utils/formatacao.dart` |
| 08 | Validação | Bloqueia sem arquivo, formato errado, arquivo vazio ou **acima de 5 MB** (mesmo limite do servidor) | `utils/validadores.dart` (`validarArquivo`) |
| 09 | Upload para API | Dio + `FormData`/`MultipartFile`: `POST` `multipart/form-data`, campo `arquivo` | `services/documentos_service.dart` |
| 10 | Progresso do upload | `onSendProgress` → `LinearProgressIndicator` + "45% (180 KB de 391 KB)" | `documentos_tela.dart` |
| 11 | Tratamento de respostas | 200 sucesso; 401 renova ou "sessão expirou"; 403 "sem permissão"; 413, 415, 5xx, timeout e sem internet | `utils/erros.dart` |
| 12 | Notificação | `flutter_local_notifications` (Android e web), só após o 200 da API | `services/notificacao_service.dart` |
| 13 | Logout | Apaga o token do armazenamento seguro e os dados locais, avisa a API e volta ao login | `state/sessao.dart` (`sair`) |

## Tecnologias e versões

| Item | Versão |
| ---- | ------ |
| Flutter | 3.41.6 (stable) |
| Dart | 3.11.4 |
| Backend | Supabase (PostgreSQL + Auth + Storage), API REST |

| Pacote | Versão | Uso |
| ------ | ------ | --- |
| `dio` | 5.11.1 | upload multipart com progresso |
| `http` | 1.6.0 | demais requisições REST |
| `file_picker` | 13.4.1 | seletor de arquivos do aparelho |
| `flutter_local_notifications` | 22.3.3 | notificação local |
| `flutter_secure_storage` | 11.2.0 | token no armazenamento seguro |
| `provider` | 6.1.5+1 | injeção de dependências e estado da sessão |
| `sqflite` / `sqflite_common_ffi_web` | 2.4.2+1 / 1.1.1 | cópia local para uso sem internet |
| `url_launcher` | 6.3.3 | abrir o documento enviado (link temporário) |
| `flutter_test` | SDK | testes unitários |
| `integration_test` / `flutter_driver` | SDK | teste de integração (Android ou Chrome) |
| `sqflite_common_ffi` | 2.4.0+3 | SQLite nos testes unitários |
| `flutter_lints` | 6.0.0 | análise estática |

## Instalação e execução

Pré-requisitos: Flutter 3.41+ (Dart 3.11+). Para Android: Android Studio com SDK e um emulador ou aparelho.

```bash
git clone https://github.com/engphilipe/agenda-instrutor-testes.git
cd agenda-instrutor-testes
flutter pub get
flutter run -d chrome      # navegador
flutter run -d android     # emulador ou aparelho
flutter build apk --release
```

> O Gradle do projeto (8.14) precisa de Java 17 a 24. Se o Java padrão for mais novo:
> `flutter config --jdk-dir="C:\Program Files\Android\Android Studio\jbr"`.

**Para testar sem cadastro:** na tela de login, toque em **Entrar como convidado** (cria uma conta de instrutor de
teste) ou em **Testar com uma conta sem permissão (aluno)**.

### API e configuração

A API já está no ar; não é preciso subir servidor para rodar o app. O endereço e a chave pública ficam em
`lib/config.dart` e podem ser trocados no build, sem alterar o código:

```bash
flutter run --dart-define=SUPABASE_URL=https://<projeto>.supabase.co --dart-define=SUPABASE_KEY=<chave publishable>
```

A chave *publishable* é pública por natureza (vai em qualquer app cliente). Nenhuma senha, token ou chave privada está
no repositório. Endpoints, formatos e códigos de status: **[docs/API.md](docs/API.md)**. Bucket e políticas de acesso
do servidor usados pelo app: [docs/storage_documentos.sql](docs/storage_documentos.sql).

**Android:** o app pede permissão de notificação (Android 13+) no primeiro envio; o manifesto declara `INTERNET` e
`POST_NOTIFICATIONS`. **Web:** o navegador pede a permissão no primeiro envio; no iPhone (Safari) só há notificação
com o site instalado na tela de início — fora disso o app avisa dentro da tela.

## Testes

| Tipo | Comando | Casos |
| ---- | ------- | ----- |
| Unitários | `flutter test` | 65 |
| Integração (Android) | `flutter test integration_test/app_test.dart` | 4 |
| Integração (Chrome) | `chromedriver --port=4444` e depois `flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_test.dart -d chrome` | 4 |
| Análise estática | `flutter analyze` | — |

O teste de integração usa a API real: ele cria dois usuários fictícios (instrutor e aluno) a cada execução e troca só
o seletor de arquivos nativo por um que devolve um PDF gerado em memória. Estratégia, ambiente, tabela com todos os
casos, evidências, falhas encontradas e limitações: **[docs/TESTES.md](docs/TESTES.md)**.

O workflow `.github/workflows/pages.yml` roda `flutter analyze` e `flutter test` e gera o **APK** a cada push na `main`
(aba *Actions* → *Artifacts* → `agenda-instrutor-apk`). A publicação da versão web no GitHub Pages só funciona com o
repositório público e o Pages ativado.

## Organização das pastas

```
lib/
├── main.dart                     ponto de entrada: runApp(criarApp())
├── app.dart                      criarApp(): injeção de dependências (provider) e controle de acesso (Raiz)
├── chaves.dart                   Keys dos componentes usados pelo teste de integração
├── config.dart                   URL e chave pública da API, limite de 5 MB, timeout
├── models/                       documento, aula, perfil, sessão (token), veículo
├── services/
│   ├── api_service.dart          cliente HTTP: cabeçalhos, Bearer, timeout, status, renovação do token
│   ├── auth_service.dart         login, cadastro, convidado, renovação e logout
│   ├── token_storage.dart        token no armazenamento seguro
│   ├── seletor_arquivo.dart      escolha do arquivo (file_picker), substituível nos testes
│   ├── documentos_service.dart   upload multipart com progresso (Dio), listar, abrir e excluir
│   ├── notificacao_service.dart  notificações locais
│   └── …                         agenda, aulas, veículos, perfil, sincronização offline
├── state/sessao.dart             sessão: login, restauração e logout
├── database/, repositories/      SQLite (cópia das consultas e aulas lançadas sem internet)
├── screens/                      auth (login, cadastro), instrutor (agenda, horários, veículos, documentos), perfil
└── widgets/, theme/, utils/      componentes, tema, erros, validadores e formatação
test/                             65 testes unitários (regras de negócio, serviços, upload, token, SQLite)
integration_test/app_test.dart    teste de integração do fluxo principal (API real)
test_driver/                      driver para rodar o teste de integração no Chrome
docs/                             API.md, TESTES.md, storage_documentos.sql e evidências das execuções
```

As telas não montam requisições; os services não desenham nada. Classes e funções públicas principais têm comentários
de documentação (`///`); a documentação HTML pode ser gerada com `dart doc`.

## Segurança

- O token nunca é impresso em logs nem mostrado na tela; erros técnicos vão para o log só com status e corpo.
- No navegador, o armazenamento seguro cifra o token, mas a chave da cifra também fica no navegador: protege contra
  leitura casual, não contra quem controla o computador. No Android a chave fica no Keystore.
- Esconder telas é só organização da interface; quem impede o acesso é o servidor (401 sem token válido, 403 fora da
  própria pasta).
- O logout apaga o token do aparelho e avisa a API; um token já emitido continua válido até expirar (1 hora).

## Autores

<!-- TODO: preencher com os nomes completos dos integrantes do grupo antes da entrega -->
- Philipe Augusto
- *(demais integrantes do grupo)*
