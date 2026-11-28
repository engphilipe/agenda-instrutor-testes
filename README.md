# Agenda Instrutor (Flutter)

Aplicativo multiplataforma (**Android** e **Web**) feito em **Flutter/Dart** para agendar aulas de direção entre
**instrutores autônomos** e **alunos**. O instrutor define os horários em que atende; o aluno encontra o
instrutor, vê os horários livres e agenda.

- **Banco remoto:** PostgreSQL real (Supabase), acessado por **requisições HTTP** à API REST (PostgREST) e à API de
  autenticação — `GET`, `POST`, `PUT`, `PATCH` e `DELETE`.
- **Persistência local:** **SharedPreferences** (sessão) e **SQLite** (cópia das consultas para usar sem internet
  e aulas lançadas offline, sincronizadas depois). Funciona no Android (sqflite) e no navegador (SQLite em
  WebAssembly).

Nada é simulado nem fica só na memória: fechar e abrir o app mantém os dados e a sessão.

## Testar sem cadastro: entrar como convidado

Na tela de login, em **"ou entre como convidado"**, toque em **Aluno** ou **Instrutor**. O app cria na hora uma
conta de teste (e-mail e senha aleatórios gerados pelo próprio app) e já entra nela. É uma conta real no banco:
tudo o que for cadastrado fica salvo e continua lá ao fechar e abrir o app. Ao **sair** da conta de convidado,
ela não pode ser acessada de novo.

Roteiro sugerido:

- **Instrutor:** Horários → abrir alguns horários de hoje → Salvar; Agenda → tocar num horário aberto → lançar
  aula; tocar na aula → cancelar; Perfil → Meus veículos → cadastrar, editar e excluir; Perfil profissional →
  cidades atendidas.
- **Aluno:** Buscar (carro/moto, cidade, nome) → abrir um instrutor → horários livres; Perfil → Meu endereço →
  salvar (PUT) e remover (DELETE).
- **Offline:** ver "Testando o modo offline" mais abaixo.

> Um instrutor convidado fica "em análise" e não aparece na busca dos alunos (só instrutores aprovados por um
> administrador aparecem). Por isso o agendamento pelo aluno depende de um instrutor aprovado com horários
> abertos.

## Requisitos da prova × onde estão no app

| Requisito                    | Onde está                                                                                                                                                                  |
| ---------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Consulta (GET)**           | Busca de instrutores, horários livres, minhas aulas, agenda do dia, veículos, perfil, cidades.                                                                            |
| **Cadastro (POST)**          | Criar conta, agendar aula, lançar aula, cadastrar veículo, adicionar cidade atendida.                                                                                     |
| **Atualização (PUT / PATCH)** | `PUT` no endereço do aluno (grava o registro inteiro); `PATCH` no perfil, perfil profissional e veículos.                                                                |
| **Remoção (DELETE)**         | Excluir veículo, remover endereço, remover cidade atendida; descartar aula pendente no SQLite.                                                                            |
| **Persistência**             | Banco remoto + SQLite + SharedPreferences: dados e sessão continuam após fechar e abrir o app.                                                                            |
| **Atualização da interface** | Telas recarregam do banco após cada alteração; puxar para baixo recarrega; trocar de aba busca os dados de novo.                                                         |
| **Tratamento de erros**      | Campos inválidos, sem conexão, tempo esgotado, 401/403/404/409/500, JSON inesperado e regras do banco (ex.: horário ocupado), sempre com mensagem em português.          |
| **Carregamento**             | Indicador enquanto carrega; botões desabilitados durante o envio (evita clique repetido); tela de erro com "Tentar de novo".                                             |
| **Modo offline**             | Sem internet, as telas mostram a última cópia salva no SQLite (com aviso). O instrutor pode lançar aula offline; ela fica "aguardando envio" e é sincronizada depois. |
| **Validação**                | Todos os formulários: e-mail, senha, nome, telefone, CEP, cidade, taxa, modelo e ano do veículo, limites de texto.                                                       |

## Funcionalidades

### Aluno

- **Buscar**: carro (B) ou moto (A), cidade (busca por digitação entre os 5.571 municípios) e nome → lista de
  instrutores aprovados.
- **Instrutor**: dados e horários livres das próximas 2 semanas → toca no horário → confirma (ponto de encontro ou
  busca em casa com taxa) → aula criada já confirmada.
- **Minhas aulas**: próximas e histórico; cancelamento até **2 h** antes. Sem internet, mostra a última cópia.
- **Perfil**: nome, telefone, cidade e endereço (salvar = `PUT`, remover = `DELETE`).

### Instrutor

- **Agenda**: os 23 horários do dia (aulas de 50 min, uma depois da outra, de 04:00 a 22:20) com aulas, horários
  abertos e fechados. Toca num horário vazio → lança aula; toca numa aula → cancela ou registra concluída/falta.
  Sem internet, a aula lançada vai para o SQLite e aparece como **aguardando envio**; ao voltar a conexão ela é
  enviada (automático ao abrir a agenda ou pelo botão **Enviar agora**). Se o servidor recusar (ex.: horário já
  ocupado), o motivo aparece e o instrutor pode tentar de novo ou descartar.
- **Horários**: semana padrão (quais horários ficam abertos em cada dia da semana).
- **Perfil profissional**: categorias, cidade principal e outras cidades atendidas, apresentação, ponto de encontro,
  taxa de busca e pausa da agenda.
- **Meus veículos**: CRUD completo (listar, cadastrar, editar, excluir).

> Um instrutor recém-cadastrado fica **em análise** e só aparece na busca dos alunos depois de aprovado por um
> administrador. A agenda dele já funciona antes disso.

## Arquitetura (Model / Service / Repository / Screen)

```
lib/
├── main.dart                  inicialização e injeção de dependências (provider)
├── config.dart                URL e chave pública do Supabase
├── models/                    classes de dados — fromJson/toJson (API) e fromMap/toMap (SQLite)
│   ├── aula.dart, aula_pendente.dart, cidade.dart, endereco.dart, instrutor.dart
│   └── perfil.dart, perfil_profissional.dart, sessao_auth.dart, veiculo.dart
├── services/                  comunicação HTTP com a API
│   ├── api_service.dart       cliente HTTP: GET/POST/PUT/PATCH/DELETE, headers, timeout, status, token, cópia offline
│   ├── auth_service.dart      cadastro, login, renovação de sessão
│   ├── perfil_service.dart    perfil, cidades, endereço
│   ├── busca_service.dart     busca de instrutores, horários livres, agendamento
│   ├── aulas_service.dart     aulas do aluno/instrutor, cancelar, lançar (offline-first)
│   ├── agenda_service.dart    semana padrão, perfil profissional, cidades atendidas
│   ├── veiculos_service.dart  CRUD de veículos
│   └── sincronizacao_service.dart  envia as aulas pendentes do SQLite
├── database/
│   └── app_database.dart      SQLite: abre o banco e cria as tabelas
├── repositories/              CRUD local (SQLite)
│   ├── cache_repository.dart          última resposta de cada consulta
│   └── aula_pendente_repository.dart  aulas lançadas sem internet
├── state/sessao.dart          sessão (ChangeNotifier) persistida com SharedPreferences
├── screens/                   telas (auth, aluno, instrutor, perfil)
├── widgets/                   componentes (carregando, erro, aviso offline, seletor de cidade)
├── theme/tema.dart            cores e tema
└── utils/                     erros, validadores, formatação, fuso horário e grade de horários
test/                          testes de regras, validação, HTTP (MockClient) e SQLite (banco em memória)
```

Fluxo: **Screen → Service → ApiService (HTTP) → API REST → banco remoto**, com **Repository → SQLite** para os
dados locais. As telas nunca montam requisições; os services nunca desenham nada.

### Banco local (SQLite)

| Tabela             | Uso                                                                                       |
| ------------------ | ----------------------------------------------------------------------------------------- |
| `respostas_cache`  | Última resposta de cada consulta (por usuário), usada quando não há internet.             |
| `aulas_pendentes`  | Aulas lançadas sem internet. `sincronizado` 0 = pendente, 1 = enviada; `erro` = recusa. |

Estratégia (offline-first): **salva no SQLite → tenta enviar à API → marca como sincronizada** (ou guarda o
motivo da recusa).

## Regras de negócio (garantidas pelo banco)

- Aulas de 50 min, uma logo depois da outra: 04:00, 04:50, 05:40 … 22:20 (horário de Brasília).
- O aluno só agenda horário aberto pelo instrutor e livre; dois alunos não pegam o mesmo horário, nem o aluno fica
  em duas aulas ao mesmo tempo.
- O aluno cancela até 2 h antes; o instrutor cancela a qualquer momento antes do início.
- Cada usuário só lê e altera os próprios dados (Row Level Security). Gravações de aula passam por funções do
  banco (`agendar_aula`, `cancelar_aula`, `lancar_aula`, `registrar_desfecho_aula`, `definir_regras_semanais`).

Quando o banco recusa algo, ele devolve um código (ex.: `HORARIO_INDISPONIVEL`) que o app converte em mensagem em
português.

## Como rodar

Pré-requisitos: Flutter 3.41+ (Dart 3.11+). Para Android: Android Studio com SDK e um emulador ou aparelho.

```bash
flutter pub get
```

**Navegador**

```bash
flutter run -d chrome
```

**Android** (emulador aberto ou aparelho com depuração USB)

```bash
flutter run -d android
```

Gerar APK:

```bash
flutter build apk --release
```

> O Gradle do projeto (8.14) precisa de Java 17 a 24. Se o seu Java padrão for mais novo, aponte para o JDK do
> Android Studio: `flutter config --jdk-dir="C:\Program Files\Android\Android Studio\jbr"`.

**Testes e análise**

```bash
flutter test
flutter analyze
```

### Testando o modo offline

1. Entre como instrutor e abra a **Agenda** (os dados ficam salvos no SQLite).
2. Desligue a internet (modo avião no Android; no Chrome, DevTools → Network → *Offline*).
3. Reabra o app: a agenda aparece com o aviso **Sem conexão**.
4. Toque num horário vazio e lance uma aula: ela aparece como **aguardando envio**.
5. Religue a internet e toque em **Enviar agora** (ou reabra a agenda): a aula vai para o servidor.

### Arquivos do SQLite no navegador

`web/sqflite_sw.js` e `web/sqlite3.wasm` são gerados por `dart run sqflite_common_ffi_web:setup` e já estão no
repositório.

### Outro backend Supabase

A URL e a chave pública podem ser trocadas no build, sem alterar o código:

```bash
flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_KEY=sb_publishable_xxx
```

A chave *publishable* é pública por natureza (vai dentro do app); não é senha nem token privado. A segurança dos
dados é feita pelas policies RLS do banco.
