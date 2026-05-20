import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class TelegramBotConfig {
  final String botToken;
  final String chatId;
  final bool enabled;

  const TelegramBotConfig({
    required this.botToken,
    required this.chatId,
    required this.enabled,
  });

  String get cleanToken => botToken.trim();
  String get cleanChatId => chatId.trim();

  bool get isConfigured => cleanToken.isNotEmpty && cleanChatId.isNotEmpty;

  bool get hasValidTokenShape {
    // الشكل الشائع لتوكن تيليجرام: أرقام:نص طويل.
    // لا نمنع الإرسال لو كان مختلفًا قليلًا، لكن نستخدمه للتحذير فقط.
    final parts = cleanToken.split(':');
    return parts.length == 2 && parts.first.isNotEmpty && parts.last.length >= 20;
  }
}

class TelegramSettings {
  final TelegramBotConfig notificationBot;
  final TelegramBotConfig commandBot;

  const TelegramSettings({
    required this.notificationBot,
    required this.commandBot,
  });
}

class TelegramNetworkCheck {
  final bool dnsOk;
  final bool httpsOk;
  final String message;

  const TelegramNetworkCheck({
    required this.dnsOk,
    required this.httpsOk,
    required this.message,
  });

  bool get ok => dnsOk && httpsOk;
}

class TelegramService {
  // Bot 1: إشعارات فقط
  static const _notifyTokenKey = 'telegram_notify_bot_token';
  static const _notifyChatIdKey = 'telegram_notify_chat_id';
  static const _notifyEnabledKey = 'telegram_notify_enabled';

  // Bot 2: أوامر وتقارير
  static const _commandTokenKey = 'telegram_command_bot_token';
  static const _commandChatIdKey = 'telegram_command_chat_id';
  static const _commandEnabledKey = 'telegram_command_enabled';

  // مفاتيح قديمة من النسخة السابقة لدعم الترقية بدون ضياع الإعدادات.
  static const _oldTokenKey = 'telegram_bot_token';
  static const _oldChatIdKey = 'telegram_chat_id';
  static const _oldEnabledKey = 'telegram_enabled';

  static const Duration _networkTimeout = Duration(seconds: 15);
  static const Duration _shortNetworkTimeout = Duration(seconds: 8);

  static Future<TelegramSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    final oldToken = prefs.getString(_oldTokenKey) ?? '';
    final oldChat = prefs.getString(_oldChatIdKey) ?? '';
    final oldEnabled = prefs.getBool(_oldEnabledKey) ?? false;

    return TelegramSettings(
      notificationBot: TelegramBotConfig(
        botToken: prefs.getString(_notifyTokenKey) ?? oldToken,
        chatId: prefs.getString(_notifyChatIdKey) ?? oldChat,
        enabled: prefs.getBool(_notifyEnabledKey) ?? oldEnabled,
      ),
      commandBot: TelegramBotConfig(
        botToken: prefs.getString(_commandTokenKey) ?? '',
        chatId: prefs.getString(_commandChatIdKey) ?? '',
        enabled: prefs.getBool(_commandEnabledKey) ?? false,
      ),
    );
  }

  static Future<void> saveSettings({
    required String notificationBotToken,
    required String notificationChatId,
    required bool notificationEnabled,
    required String commandBotToken,
    required String commandChatId,
    required bool commandEnabled,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_notifyTokenKey, notificationBotToken.trim());
    await prefs.setString(_notifyChatIdKey, notificationChatId.trim());
    await prefs.setBool(_notifyEnabledKey, notificationEnabled);
    await prefs.setString(_commandTokenKey, commandBotToken.trim());
    await prefs.setString(_commandChatIdKey, commandChatId.trim());
    await prefs.setBool(_commandEnabledKey, commandEnabled);
  }

  static Future<String> sendNotification(String message) async {
    final settings = await loadSettings();
    return _sendWithConfig(settings.notificationBot, message, 'بوت الإشعارات');
  }

  static Future<String> sendCommandBotMessage(String message) async {
    final settings = await loadSettings();
    return _sendWithConfig(settings.commandBot, message, 'بوت الأوامر');
  }

  // توافق مع كود النسخة السابقة: أي sendMessage يرسل عبر بوت الإشعارات.
  static Future<String> sendMessage(String message) => sendNotification(message);

  static Future<String> _sendWithConfig(TelegramBotConfig config, String message, String label) async {
    if (!config.enabled) {
      return '$label غير مفعل.';
    }

    if (!config.isConfigured) {
      return 'أدخل Bot Token و Chat ID لـ $label أولًا.';
    }

    if (!config.hasValidTokenShape) {
      return 'صيغة Bot Token لـ $label غير صحيحة. تأكد من نسخه كاملًا من BotFather.';
    }

    final network = await checkTelegramNetwork();
    if (!network.ok) {
      return 'تعذر الوصول إلى تيليجرام قبل الإرسال: ${network.message}';
    }

    final uri = Uri.https('api.telegram.org', '/bot${config.cleanToken}/sendMessage');

    try {
      final response = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'chat_id': config.cleanChatId,
              'text': message,
              'parse_mode': 'HTML',
              'disable_web_page_preview': true,
            }),
          )
          .timeout(_networkTimeout);

      if (response.statusCode == 200) {
        return 'تم الإرسال عبر $label بنجاح.';
      }

      final telegramMessage = _extractTelegramError(response.body);
      if (response.statusCode == 401 || telegramMessage.toLowerCase().contains('unauthorized')) {
        return 'فشل الإرسال عبر $label: التوكن غير صحيح أو تم إلغاؤه من BotFather.';
      }
      if (response.statusCode == 400 && telegramMessage.toLowerCase().contains('chat not found')) {
        return 'فشل الإرسال عبر $label: Chat ID غير صحيح أو لم تضغط Start داخل البوت.';
      }

      return 'فشل الإرسال عبر $label: ${response.statusCode} - $telegramMessage';
    } on SocketException {
      return 'تعذر الاتصال بـ $label: لا يوجد اتصال إنترنت أو DNS لا يستطيع الوصول إلى api.telegram.org.';
    } on TimeoutException {
      return 'تعذر الاتصال بـ $label: انتهت مهلة الاتصال. جرّب شبكة أخرى أو VPN.';
    } on http.ClientException {
      return 'تعذر الاتصال بـ $label: مشكلة اتصال بالشبكة. تأكد من الإنترنت وصلاحية التطبيق.';
    } catch (_) {
      // لا نعرض نص الاستثناء حتى لا يظهر التوكن داخل الرسالة.
      return 'تعذر الاتصال بـ $label: حدث خطأ غير متوقع أثناء الإرسال.';
    }
  }

  static Future<bool> canReachTelegram() async => (await checkTelegramNetwork()).ok;

  static Future<TelegramNetworkCheck> checkTelegramNetwork() async {
    try {
      final result = await InternetAddress.lookup('api.telegram.org').timeout(_shortNetworkTimeout);
      if (result.isEmpty || result.first.rawAddress.isEmpty) {
        return const TelegramNetworkCheck(
          dnsOk: false,
          httpsOk: false,
          message: 'فشل فحص DNS. تأكد من الإنترنت أو جرّب DNS/VPN آخر.',
        );
      }
    } on TimeoutException {
      return const TelegramNetworkCheck(
        dnsOk: false,
        httpsOk: false,
        message: 'انتهت مهلة فحص DNS. الشبكة بطيئة أو تيليجرام محجوب.',
      );
    } on SocketException {
      return const TelegramNetworkCheck(
        dnsOk: false,
        httpsOk: false,
        message: 'لا يوجد اتصال إنترنت أو لا يمكن حل عنوان api.telegram.org.',
      );
    } catch (_) {
      return const TelegramNetworkCheck(
        dnsOk: false,
        httpsOk: false,
        message: 'تعذر فحص DNS بسبب خطأ غير متوقع.',
      );
    }

    try {
      final response = await http.get(Uri.https('api.telegram.org', '/')).timeout(_shortNetworkTimeout);
      // أي رد HTTP من خادم تيليجرام يعني أن HTTPS والشبكة يعملان، حتى لو كان الرد 404.
      if (response.statusCode >= 100 && response.statusCode < 600) {
        return const TelegramNetworkCheck(
          dnsOk: true,
          httpsOk: true,
          message: 'الاتصال بـ api.telegram.org يعمل بنجاح.',
        );
      }
      return TelegramNetworkCheck(
        dnsOk: true,
        httpsOk: false,
        message: 'وصلنا إلى DNS لكن رد HTTPS غير متوقع: ${response.statusCode}.',
      );
    } on TimeoutException {
      return const TelegramNetworkCheck(
        dnsOk: true,
        httpsOk: false,
        message: 'DNS يعمل لكن اتصال HTTPS انتهت مهلته. جرّب شبكة أخرى أو VPN.',
      );
    } on SocketException {
      return const TelegramNetworkCheck(
        dnsOk: true,
        httpsOk: false,
        message: 'DNS يعمل لكن اتصال HTTPS فشل. قد تكون الشبكة تمنع تيليجرام.',
      );
    } on http.ClientException {
      return const TelegramNetworkCheck(
        dnsOk: true,
        httpsOk: false,
        message: 'DNS يعمل لكن حصلت مشكلة في اتصال HTTP/HTTPS.',
      );
    } catch (_) {
      return const TelegramNetworkCheck(
        dnsOk: true,
        httpsOk: false,
        message: 'DNS يعمل لكن فحص HTTPS فشل بخطأ غير متوقع.',
      );
    }
  }

  static String _extractTelegramError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['description'] != null) {
        return decoded['description'].toString();
      }
    } catch (_) {
      // تجاهل؛ سنعيد نصًا عامًا بالأسفل.
    }
    return body.length > 200 ? '${body.substring(0, 200)}...' : body;
  }
}
