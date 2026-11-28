import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notificações locais (geradas pelo próprio app, sem servidor de push).
///
/// - Android: canal `documentos`; a permissão é pedida em tempo de execução
///   (Android 13+).
/// - Navegador: Notification API + service worker do plugin. A permissão só
///   pode ser pedida a partir de um toque do usuário, por isso
///   [solicitarPermissao] é chamada ao tocar em "Enviar", e não na abertura do app.
///
/// Se o sistema não permitir (permissão negada ou navegador sem suporte, como
/// o Safari do iPhone fora de um app instalado), [mostrar] devolve `false` e a
/// tela avisa o usuário dentro do próprio app.
class NotificacaoService {
  NotificacaoService([FlutterLocalNotificationsPlugin? plugin]) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _pronto = false;
  int _proximoId = 1;

  static const _canal = AndroidNotificationDetails(
    'documentos',
    'Documentos',
    channelDescription: 'Avisos sobre o envio de documentos',
    importance: Importance.high,
    priority: Priority.high,
  );

  Future<void> inicializar() async {
    try {
      _pronto =
          await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('@mipmap/ic_launcher'),
              iOS: DarwinInitializationSettings(
                requestAlertPermission: false,
                requestBadgePermission: false,
                requestSoundPermission: false,
              ),
            ),
          ) ??
          false;
    } catch (e) {
      debugPrint('Notificações indisponíveis: $e');
      _pronto = false;
    }
  }

  /// Pede permissão ao sistema. Devolve `true` se as notificações estão liberadas.
  Future<bool> solicitarPermissao() async {
    if (!_pronto) return false;
    try {
      if (kIsWeb) {
        final web = _plugin.resolvePlatformSpecificImplementation<WebFlutterLocalNotificationsPlugin>();
        return await web?.requestNotificationsPermission() ?? false;
      }
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
      }
      return true;
    } catch (e) {
      debugPrint('Permissão de notificação: $e');
      return false;
    }
  }

  /// Exibe a notificação. Devolve `false` se não foi possível exibir.
  Future<bool> mostrar({required String titulo, required String corpo}) async {
    if (!_pronto) return false;
    try {
      await _plugin.show(
        id: _proximoId++,
        title: titulo,
        body: corpo,
        notificationDetails: const NotificationDetails(
          android: _canal,
          iOS: DarwinNotificationDetails(),
          web: WebNotificationDetails(),
        ),
      );
      return true;
    } catch (e) {
      // Ex.: permissão negada no navegador.
      debugPrint('Falha ao exibir notificação: $e');
      return false;
    }
  }

  Future<bool> documentoEnviado(String nomeArquivo) =>
      mostrar(titulo: 'Documento enviado', corpo: '"$nomeArquivo" foi recebido pelo servidor com sucesso.');
}
