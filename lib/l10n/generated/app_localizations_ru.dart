// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Booki';

  @override
  String get loginWelcome => 'С возвращением';

  @override
  String get signUpTitle => 'Создать аккаунт';

  @override
  String get email => 'Электронная почта';

  @override
  String get password => 'Пароль';

  @override
  String get logIn => 'Войти';

  @override
  String get signUp => 'Зарегистрироваться';

  @override
  String get noAccount => 'Нет аккаунта? Зарегистрироваться';

  @override
  String get haveAccount => 'Уже есть аккаунт? Войти';

  @override
  String get emailRequired => 'Введите email';

  @override
  String get emailInvalid => 'Введите корректный email';

  @override
  String get passwordRequired => 'Введите пароль';

  @override
  String get passwordTooShort => 'Пароль должен содержать минимум 6 символов';

  @override
  String get confirmEmailMessage =>
      'Проверьте почту для подтверждения аккаунта.';

  @override
  String get settings => 'Настройки';

  @override
  String get appearance => 'Внешний вид';

  @override
  String get lightMode => 'Светлая';

  @override
  String get darkMode => 'Тёмная';

  @override
  String get systemMode => 'Системная';

  @override
  String get language => 'Язык';

  @override
  String get logOut => 'Выйти';

  @override
  String get aiGreeting =>
      'Hi! I\'m Booki\'s assistant. Tell me what you\'re in the mood for — cuisine, budget, party size, neighborhood — and I\'ll find the best spots for you.';

  @override
  String get aiInputHint => 'e.g. \"party of 3, good burgers in Saburtalo\"';

  @override
  String get aiHomeInputPlaceholder => 'Ask Booki AI anything...';

  @override
  String get aiHomeTip => 'Tap to start chatting';

  @override
  String get deleteChat => 'Delete chat';

  @override
  String get deleteChatConfirmTitle => 'Delete this chat?';

  @override
  String get deleteChatConfirmMessage =>
      'This will permanently delete this conversation. This cannot be undone.';

  @override
  String get chatDeleted => 'Chat deleted';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get aiHomeDescription =>
      'Tell Booki AI what you\'re craving, your budget, or who you\'re with — we\'ll find the perfect spot for you.';

  @override
  String get aiTryAsking => 'Try asking';

  @override
  String get aiSamplePrompt1 => 'Best burgers nearby';

  @override
  String get aiSamplePrompt2 => 'Romantic dinner in Vake';

  @override
  String get aiSamplePrompt3 => 'Cheap lunch for 2';

  @override
  String get aiSamplePrompt4 => 'Best sushi in town';
}
