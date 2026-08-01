// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Georgian (`ka`).
class AppLocalizationsKa extends AppLocalizations {
  AppLocalizationsKa([String locale = 'ka']) : super(locale);

  @override
  String get appTitle => 'Booki';

  @override
  String get loginWelcome => 'კეთილი იყოს თქვენი დაბრუნება';

  @override
  String get signUpTitle => 'შექმენი ანგარიში';

  @override
  String get email => 'ელფოსტა';

  @override
  String get password => 'პაროლი';

  @override
  String get logIn => 'შესვლა';

  @override
  String get signUp => 'რეგისტრაცია';

  @override
  String get noAccount => 'არ გაქვს ექაუნთი? დარეგისტრირდი';

  @override
  String get haveAccount => 'უკვე გაქვს ექაუნთი? შედი';

  @override
  String get emailRequired => 'ელფოსტა სავალდებულოა';

  @override
  String get emailInvalid => 'შეიყვანე სწორი ელფოსტა';

  @override
  String get passwordRequired => 'პაროლი სავალდებულოა';

  @override
  String get passwordTooShort => 'პაროლი უნდა შეიცავდეს მინიმუმ 6 სიმბოლოს';

  @override
  String get confirmEmailMessage =>
      'დაადასტურე ანგარიში ელფოსტაზე გამოგზავნილი ბმულით.';

  @override
  String get settings => 'პარამეტრები';

  @override
  String get appearance => 'გარეგნობა';

  @override
  String get lightMode => 'ღია';

  @override
  String get darkMode => 'მუქი';

  @override
  String get systemMode => 'სისტემური';

  @override
  String get language => 'ენა';

  @override
  String get logOut => 'გასვლა';

  @override
  String get aiGreeting =>
      'გამარჯობა! მე ვარ Booki-ს ასისტენტი. მითხარით რას ეძებთ — სამზარეულოს ტიპი, ბიუჯეტი, კომპანიის ზომა, უბანი — და მოგიძებნით საუკეთესო ადგილებს.';

  @override
  String get aiInputHint => 'მაგ. \"3 კაცი, კარგი ბურგერები საბურთალოზე\"';

  @override
  String get aiHomeInputPlaceholder =>
      'მისწერე Booki AI-ს ნებისმიერი კითხვა...';

  @override
  String get aiHomeTip => 'დააჭირე საუბრის დასაწყებად';

  @override
  String get deleteChat => 'საუბრის წაშლა';

  @override
  String get deleteChatConfirmTitle => 'წავშალო ეს ჩათი?';

  @override
  String get deleteChatConfirmMessage =>
      'ეს სამუდამოდ წაშლის ჩათი. მოქმედების გაუქმება შეუძლებელია.';

  @override
  String get chatDeleted => 'ჩათი წაიშალა';

  @override
  String get cancel => 'გაუქმება';

  @override
  String get delete => 'წაშლა';

  @override
  String get aiHomeDescription =>
      'უთხარი Booki AI-ს რაც გსურს, რა ბიუჯეტი გაქვს ან ვისთან ერთად ხარ — და მოგიძებნით შენთვის საუკეთესო ადგილს.';

  @override
  String get aiTryAsking => 'სცადე მაგალითად';

  @override
  String get aiSamplePrompt1 => 'საუკეთესო ბურგერები ახლოს';

  @override
  String get aiSamplePrompt2 => 'რომანტიული ვახშამი ვაკეში';

  @override
  String get aiSamplePrompt3 => 'იაფი სადილი 2 კაცისთვის';

  @override
  String get aiSamplePrompt4 => 'საუკეთესო სუში ქალაქში';
}
