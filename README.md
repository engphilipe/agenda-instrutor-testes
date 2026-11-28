# Agenda Instrutor (Flutter)

Aplicativo multiplataforma (**Android** e **Web**) feito em **Flutter/Dart** para o **instrutor de direção
organizar a agenda de aulas**: definir os horários em que atende, lançar e cancelar aulas e cadastrar os veículos.

**Versão web publicada:** https://engphilipe.github.io/agenda-instrutor-flutter/ — gerada e publicada
automaticamente a cada push na `main` pelo workflow `.github/workflows/pages.yml` (que também roda
`flutter analyze` e `flutter test`).

- **Banco remoto:** PostgreSQL real (Supabase), acessado por **requisições HTTP** à API REST (PostgREST) e à API de
  autenticação — `GET`, `POST`, `PUT`, `PATCH` e `DELETE`.
- **Persistência local:** **SharedPreferences** (sessão) e **SQLite** (cópia das consultas para usar sem internet
  e aulas lançadas offline, sincronizadas depois). Funciona no Android (sqflite) e no navegador (SQLite em
  WebAssembly).

Nada é simulado nem fica só na memória: fechar e abrir o app mantém os dados e a sessão.

## Testar sem cadastro: entrar como convidado

Na tela de login, toque em **Entrar como convidado**. O app cria na hora uma conta de teste (e-mail e senha
aleatórios gerados pelo próprio app) e já entra nela. É uma conta real no banco: tudo o que for cadastrado fica
salvo e continua lá ao fechar e abrir o app. Ao **sair** da conta de convidado, ela não pode ser acessada de novo.

Roteiro sugerido:

1. **Horários** → escolha o dia da semana de hoje → marque alguns horários → **Salvar alterações**.
2. **Agenda** → os horários marcados aparecem como "Aberto" → toque em um → informe o aluno → **Lançar aula**.
3. Toque na aula lançada → **Cancelar aula**.
4. **Veículos** → **+ Veículo** → cadastrar; tocar no veículo → editar; lixeira → excluir.
5. **Perfil** → alterar nome/telefone → **Salvar**.
6. Feche e abra o app: continua logado e com os dados.
7. Modo offline: ver "Testando o modo offline" abaixo.

## Requisitos da prova × onde estão no app

| Requisito                    | Onde está                                                                                                                                                                  |
| ---------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Consulta (GET)**           | Agenda do dia (aulas, horários abertos), horários da semana, veículos, perfil.                                                                                            |
| **Cadastro (POST)**          | Criar conta, lançar aula, salvar horários da semana, cadastrar veículo.                                                                                                    |
| **Atualização (PUT / PATCH)** | `PUT` na edição de veículo (grava o registro inteiro); `PATCH` no perfil.                                                                                                |
| **Remoção (DELETE)**         | Excluir veículo; descartar aula pendente no SQLite.                                                                                                                        |
| **Persistência**             | Banco remoto + SQLite + SharedPreferences: dados e sessão continuam após fechar e abrir o app.                                                                            |
| **Atualização da interface** | Telas recarregam do banco após cada alteração; puxar para baixo recarrega; trocar de aba busca os dados de novo.                                                         |
| **Tratamento de erros**      | Campos inválidos, sem conexão, tempo esgotado, 401/403/404/409/500, JSON inesperado e regras do banco (ex.: horário ocupado), sempre com mensagem em português.          |
| **Carregamento**             | Indicador enquanto carrega; botões desabilitados durante o envio (evita clique repetido); tela de erro com "Tentar de novo".                                             |
| **Modo offline**             | Sem internet, as telas mostram a última cópia salva no SQLite (com aviso). A aula lançada offline fica "aguardando envio" e é sincronizada quando a internet volta.     |
| **Validação**                | E-mail, senha, confirmação de senha, nome, telefone, nome do aluno, modelo e ano do veículo, limites de texto.                                                           |

## Telas

| Tela         | O que faz                                                                                                                                         |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| Login        | Entrar com e-mail e senha, criar conta ou entrar como convidado.                                                                                  |
| **Agenda**   | Os 23 horários do dia (aulas de 50 min, de 04:00 a 22:20): aulas, horários abertos e fechados. Lançar aula, cancelar, registrar concluída/falta. |
| **Horários** | Semana padrão: quais horários ficam abertos em cada dia da semana.                                                                               |
| **Veículos** | Listar, cadastrar, editar e excluir veículos (carro ou moto).                                                                                    |
| **Perfil**   | Nome, telefone e sair.                                                                                                                            |

## Arquitetura (Model / Service / Repository / Screen)

```
lib/
├── main.dart                  inicialização e injeção de dependências (provider)
├── config.dart                URL e chave pública do Supabase
├── models/                    classes de dados — fromJson/toJson (API) e fromMap/toMap (SQLite)
│   └── aula.dart, aula_pendente.dart, perfil.dart, sessao_auth.dart, veiculo.dart
├── services/                  comunicação HTTP com a API
│   ├── api_service.dart       cliente HTTP: GET/POST/PUT/PATCH/DELETE, headers, timeout, status, token, cópia offline
│   ├── auth_service.dart      cadastro, login, convidado, renovação de sessão
│   ├── perfil_service.dart    perfil do usuário
│   ├── agenda_service.dart    horários da semana
│   ├── aulas_service.dart     aulas do dia, lançar (offline-first), cancelar, concluir
│   ├── veiculos_service.dart  CRUD de veículos
│   └── sincronizacao_service.dart  envia as aulas pendentes do SQLite
├── database/
│   └── app_database.dart      SQLite: abre o banco e cria as tabelas
├── repositories/              CRUD local (SQLite)
│   ├── cache_repository.dart          última resposta de cada consulta
│   └── aula_pendente_repository.dart  aulas lançadas sem internet
├── state/sessao.dart          sessão (ChangeNotifier) persistida com SharedPreferences
├── screens/                   telas (auth, instrutor, perfil)
├── widgets/comuns.dart        carregando, erro com "Tentar de novo", aviso offline, botões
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
motivo da recusa, e o instrutor pode tentar de novo ou descartar).

### Regras de negócio (garantidas pelo banco)

- Aulas de 50 min, uma logo depois da outra: 04:00, 04:50, 05:40 … 22:20 (horário de Brasília).
- Duas aulas não podem ocupar o mesmo horário.
- Cada usuário só lê e altera os próprios dados (Row Level Security). Aulas são gravadas por funções do banco
  (`lancar_aula`, `cancelar_aula`, `registrar_desfecho_aula`, `definir_regras_semanais`).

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

1. Entre e abra a **Agenda** (os dados ficam salvos no SQLite).
2. Desligue a internet (modo avião no Android; no Chrome, DevTools → Network → *Offline*).
3. Volte para a agenda: ela aparece com o aviso **Sem conexão**, mostrando os dados salvos.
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
