/// Configuração do backend (Supabase).
///
/// A chave "publishable" é pública por natureza: vai no bundle do app e só
/// permite o que as policies RLS do banco autorizam. Pode ser trocada em tempo
/// de build com --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...
class Config {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://qylkbxxsjsassmszxvjo.supabase.co',
  );

  static const supabaseKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: 'sb_publishable_La4JToN_sUwjUqa1t8lGTA_s1CT9sg8',
  );

  /// Tempo máximo de espera de cada requisição HTTP.
  static const timeout = Duration(seconds: 15);

  /// Tamanho máximo de documento (o mesmo limite do bucket no servidor).
  static const tamanhoMaximoDocumento = 5 * 1024 * 1024;

  /// Versão dos termos aceitos no cadastro (exigida pelo banco).
  static const versaoTermos = '2026-10';
}
