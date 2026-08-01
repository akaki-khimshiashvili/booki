// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Booki';

  @override
  String get loginWelcome => 'Welcome back';

  @override
  String get signUpTitle => 'Create account';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get logIn => 'Log in';

  @override
  String get signUp => 'Sign up';

  @override
  String get noAccount => 'Don\'t have an account? Sign up';

  @override
  String get haveAccount => 'Already have an account? Log in';

  @override
  String get emailRequired => 'Email is required';

  @override
  String get emailInvalid => 'Enter a valid email';

  @override
  String get passwordRequired => 'Password is required';

  @override
  String get passwordTooShort => 'Password must be at least 6 characters';

  @override
  String get confirmEmailMessage => 'Check your email to confirm your account.';

  @override
  String get settings => 'Settings';

  @override
  String get appearance => 'Appearance';

  @override
  String get lightMode => 'Light';

  @override
  String get darkMode => 'Dark';

  @override
  String get systemMode => 'System';

  @override
  String get language => 'Language';

  @override
  String get logOut => 'Log out';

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
