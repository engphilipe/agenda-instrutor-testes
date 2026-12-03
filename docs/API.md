# Documentação da API

O app conversa com uma API REST real: um projeto **Supabase** (PostgreSQL + Auth + Storage) hospedado em São Paulo.
Não há API simulada: login, upload e demais operações vão para o servidor.

## Endereço base e configuração

| Item          | Valor                                                                                                  |
| ------------- | ------------------------------------------------------------------------------------------------------ |
| URL base      | `https://qylkbxxsjsassmszxvjo.supabase.co`                                                              |
| Chave pública | chave *publishable* do projeto, definida em `lib/config.dart`                                           |
| Trocar no build | `--dart-define=SUPABASE_URL=...` e `--dart-define=SUPABASE_KEY=...`                                   |
| Timeout       | 15 s por requisição (`Config.timeout`)                                                                  |

A chave *publishable* não é senha nem token: ela vai dentro de qualquer app cliente e só identifica o projeto. O que
protege os dados é o **token do usuário** somado às políticas de acesso (RLS) do banco e do Storage. Nenhuma senha,
token ou chave privada (`service_role`) está neste repositório.

## Cabeçalhos

| Cabeçalho        | Quando                         | Valor                                                     |
| ---------------- | ------------------------------ | --------------------------------------------------------- |
| `apikey`         | todas as requisições           | chave publishable                                         |
| `Authorization`  | endpoints protegidos           | `Bearer <access_token>` recebido no login                 |
| `Content-Type`   | corpo JSON                     | `application/json`                                        |
| `Content-Type`   | upload                         | `multipart/form-data; boundary=...` (definido pelo Dio)   |
| `Prefer`         | PUT/PATCH no `/rest/v1`        | `return=representation` (devolve o registro gravado)      |

## Autenticação (`/auth/v1`)

### Login - `POST /auth/v1/token?grant_type=password`

Requisitos 01 e 02. Não exige token.

```http
POST /auth/v1/token?grant_type=password
apikey: <chave publishable>
Content-Type: application/json

{ "email": "instrutor@exemplo.com", "password": "<senha>" }
```

Resposta `200`:

```json
{
  "access_token": "<JWT>",
  "token_type": "bearer",
  "expires_in": 3600,
  "refresh_token": "<token de renovação>",
  "user": { "id": "f4fc3104-...", "email": "instrutor@exemplo.com" }
}
```

O `access_token` é um JWT (`header.payload.signature`); o `sub` do payload é o id do usuário, usado como nome da
pasta no Storage. O app guarda `access_token`, `refresh_token`, a validade, o id e o e-mail **no armazenamento
seguro** (`flutter_secure_storage`: Keystore no Android, Keychain no iOS, WebCrypto no navegador) - requisito 03.

Erro `400` com credenciais erradas:

```json
{ "code": 400, "error_code": "invalid_credentials", "msg": "Invalid login credentials" }
```

### Renovar o token - `POST /auth/v1/token?grant_type=refresh_token`

Corpo `{ "refresh_token": "<token de renovação>" }`. Mesma resposta do login. O app chama sozinho quando a API
responde 401 ou quando o token salvo já venceu, e repete a requisição original uma vez.

### Cadastro - `POST /auth/v1/signup`

```json
{
  "email": "novo@exemplo.com",
  "password": "<8+ caracteres, letras e números>",
  "data": { "nome": "Nome", "role": "instructor", "consentimento_versao": "2026-10" }
}
```

O banco cria o perfil a partir de `data` (`role`: `instructor` ou `student`). A confirmação de e-mail está desligada,
então a resposta já traz o `access_token`. É o endpoint que o teste de integração usa para criar os usuários
fictícios de cada execução.

### Logout - `POST /auth/v1/logout`

Com `Authorization: Bearer`. Resposta `204`. Requisito 13: o app apaga o token do armazenamento seguro e a cópia local
dos dados mesmo sem internet. Um token já emitido continua válido no servidor até expirar (1 hora).

## Perfil e autorização - `GET /rest/v1/profiles`

```http
GET /rest/v1/profiles?select=id,role,nome,telefone,cidade_id&id=eq.<id do usuário>
Authorization: Bearer <access_token>
```

Resposta `200`: `[{ "id": "...", "role": "instructor", "nome": "...", "telefone": null, "cidade_id": null }]`.

Requisito 05: o `role` decide o que o app mostra. `instructor` acessa agenda, horários, veículos e documentos;
`student` autentica, mas vê "Acesso restrito a instrutores". Quem garante a regra é o servidor (RLS): cada consulta
só devolve linhas que o token pode ver.

## Documentos (Supabase Storage, bucket `instructor-documents`)

Regras do bucket (definidas no servidor): **privado**, até **5 MB** (5.242.880 bytes), tipos `application/pdf`,
`image/png`, `image/jpeg` (o servidor também aceita `image/webp`, mas o app limita a PDF/PNG/JPG). Cada usuário só
lê, grava e apaga dentro da pasta com o próprio id: `<id do usuário>/...`. As políticas estão em
[`docs/storage_documentos.sql`](storage_documentos.sql).

### Enviar - `POST /storage/v1/object/instructor-documents/<id>/entregas/<arquivo>`

Requisito 09. `multipart/form-data`, com `Authorization: Bearer`.

| Parte          | Conteúdo                                                                     |
| -------------- | ---------------------------------------------------------------------------- |
| `arquivo`      | bytes do arquivo, com `filename` e o tipo MIME (`application/pdf`, ...)        |
| `cacheControl` | `3600`                                                                       |

O nome no servidor é `<milissegundos>_<nome sem acentos>` (ex.: `1764772800000_comprovante.pdf`), para não
sobrescrever um envio anterior. Resposta `200`:

```json
{ "Key": "instructor-documents/<id>/entregas/1764772800000_comprovante.pdf", "Id": "2a4fc939-...", "version": "..." }
```

### Listar - `POST /storage/v1/object/list/instructor-documents`

Corpo `{ "prefix": "<id>/entregas/", "limit": 100, "sortBy": { "column": "created_at", "order": "desc" } }`.
Resposta `200`: lista de objetos com `name`, `created_at` e `metadata.size` / `metadata.mimetype`.

### Abrir - `POST /storage/v1/object/sign/instructor-documents/<caminho>`

Corpo `{ "expiresIn": 300 }`. Resposta `200` `{ "signedURL": "/object/sign/..." }`: link temporário de 5 minutos,
porque o bucket é privado.

### Excluir - `DELETE /storage/v1/object/instructor-documents`

Corpo `{ "prefixes": ["<id>/entregas/<arquivo>"] }`. Resposta `200` com os objetos removidos; lista vazia significa
que nada foi apagado (arquivo de outro usuário ou já removido) e o app mostra "Registro não encontrado".

## Demais endpoints usados pelo app

Todos exigem `Authorization: Bearer` e respondem só o que o RLS permite.

| Método | Endpoint                                   | Uso                                         |
| ------ | ------------------------------------------ | ------------------------------------------- |
| GET    | `/rest/v1/bookings`                        | aulas do dia                                |
| GET    | `/rest/v1/availability_rules`              | semana padrão (horários abertos)            |
| GET    | `/rest/v1/availability_exceptions`         | bloqueios e horários extras                 |
| POST   | `/rest/v1/rpc/lancar_aula`                 | instrutor lança uma aula                    |
| POST   | `/rest/v1/rpc/cancelar_aula`               | cancelar aula                               |
| POST   | `/rest/v1/rpc/registrar_desfecho_aula`     | concluída / falta                           |
| GET, POST, PUT, DELETE | `/rest/v1/instructor_vehicles` | veículos do instrutor                       |
| PATCH  | `/rest/v1/profiles`                        | alterar nome e telefone                     |

## Códigos de status e tratamento no app

O tratamento fica em `lib/utils/erros.dart` (`statusEfetivo`, `erroDaResposta`, `erroDoUpload`), com testes em
`test/regras_negocio_test.dart` (CT17-CT22).

| Status        | Significado                                    | O que o app faz                                                                                 |
| ------------- | ---------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| **200**/201/204 | sucesso                                      | segue o fluxo; no upload mostra "enviado com sucesso" e a notificação local                     |
| 400 (Auth)    | `invalid_credentials`, `weak_password`...        | mensagem específica ("E-mail ou senha incorretos.")                                              |
| 400 (Storage) | o Storage põe o código real no corpo (`statusCode`) | lê o corpo: token inválido/vencido conta como **401**, falta de permissão como **403**        |
| **401**       | token ausente, inválido ou vencido             | renova com o refresh token e repete uma vez; se não der, "Sua sessão expirou. Entre novamente." e volta ao login |
| **403**       | autenticado, mas sem permissão (RLS)           | "Sem permissão para enviar este documento (acesso negado pelo servidor)."                       |
| 404           | não encontrado                                 | "Registro não encontrado. Ele pode ter sido removido."                                          |
| 409           | já existe                                      | "Já existe um documento com este nome."                                                         |
| 413           | arquivo grande demais                          | "O arquivo passa do tamanho máximo aceito pelo servidor (5 MB)."                                |
| 415           | tipo não aceito                                | "Tipo de arquivo não aceito. Envie PDF, PNG ou JPG."                                            |
| 429           | muitas tentativas                              | "Muitas tentativas seguidas. Aguarde um minuto e tente de novo."                                |
| 5xx           | falha do servidor                              | "O serviço está indisponível no momento. Tente mais tarde."; status e corpo vão só para o log   |
| sem resposta  | sem internet / timeout                         | "Sem conexão com o servidor..." / "O servidor demorou para responder..."                            |

Exemplo real de 403 do Storage (envio para a pasta de outro usuário):

```json
{ "statusCode": "403", "error": "Unauthorized", "message": "new row violates row-level security policy" }
```

## Autenticação × autorização - o que fica onde

- **Autenticação** (quem é você): login devolve o token; toda requisição protegida leva `Authorization: Bearer`.
- **Autorização** (o que você pode fazer): o servidor valida o token em cada requisição e aplica o RLS. No Storage, a
  política compara a primeira pasta do caminho com o `sub` do token - por isso enviar para a pasta de outro usuário
  devolve 403 mesmo com um token válido.
- Esconder telas no app (conta de aluno) é só organização da interface.
- **Limitação conhecida:** as políticas do bucket conferem a pasta, não o perfil. Uma conta de aluno que chamasse a
  API diretamente conseguiria gravar na *própria* pasta; quem impede o aluno hoje é o app. Fechar isso exige uma
  política nova no servidor (`profiles.role = 'instructor'` no `insert`), registrada como melhoria futura.

## Como acessar a API para testar

1. Use a URL base e a chave publishable acima (já estão no app).
2. Crie um usuário fictício com `POST /auth/v1/signup` (ou toque em **Entrar como convidado** no app).
3. Faça login (`POST /auth/v1/token?grant_type=password`) e use o `access_token` no cabeçalho `Authorization`.

O código do servidor (migrações SQL, políticas e funções) fica no repositório do sistema Agenda Instrutor; o trecho
que este app usa - bucket e políticas de documentos - está copiado em [`docs/storage_documentos.sql`](storage_documentos.sql).
