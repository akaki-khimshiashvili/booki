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
  String get haptics => 'ვიბრაცია';

  @override
  String get hapticFeedback => 'შეხებაზე ვიბრაცია';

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
  String get aiSamplePrompt1 =>
      'მომიძებნე საუკეთესო ბურგერების რესტორანი ჩემთან ახლოს, სულ 3-ნი ვართ.';

  @override
  String get forgotPassword => 'დაგავიწყდათ პაროლი?';

  @override
  String get forgotPasswordTitle => 'პაროლის აღდგენა';

  @override
  String get forgotPasswordDescription =>
      'შეიყვანეთ თქვენი ელფოსტა და გამოგიგზავნით კოდს პაროლის აღსადგენად.';

  @override
  String get sendResetCode => 'კოდის გაგზავნა';

  @override
  String get resetCodeSentMessage => 'კოდი გამოგზავნილია თქვენს ელფოსტაზე.';

  @override
  String get resetPasswordTitle => 'ახალი პაროლი';

  @override
  String resetPasswordDescription(String email) {
    return 'შეიყვანეთ კოდი, რომელიც გამოვუგზავნეთ $email-ს და აირჩიეთ ახალი პაროლი.';
  }

  @override
  String get verificationCode => 'დამადასტურებელი კოდი';

  @override
  String get verificationCodeRequired =>
      'შეიყვანეთ კოდი, რომელიც გამოგიგზავნეთ';

  @override
  String get verificationCodeInvalid => 'შეიყვანეთ 6-ნიშნა კოდი';

  @override
  String get newPassword => 'ახალი პაროლი';

  @override
  String get confirmPassword => 'გაიმეორეთ პაროლი';

  @override
  String get confirmPasswordRequired => 'გაიმეორეთ პაროლი';

  @override
  String get passwordsDoNotMatch => 'პაროლები არ ემთხვევა';

  @override
  String get resetPasswordButton => 'პაროლის განახლება';

  @override
  String get resendCode => 'კოდის ხელახლა გაგზავნა';

  @override
  String get passwordResetSuccess =>
      'პაროლი განახლდა. გთხოვთ გაიაროთ ავტორიზაცია.';

  @override
  String get backToLogin => 'დაბრუნება შესვლაზე';

  @override
  String get chatHelpTitle => 'როგორ გამოვიყენო Booki AI';

  @override
  String get chatHelpBody =>
      'უბრალოდ მითხარით რას ეძებთ — სამზარეულოს ტიპი, ბიუჯეტი, რამდენი ხართ, ან რომელ უბანში ხართ.\n\nსცადეთ მაგალითად:\n• „საუკეთესო ბურგერები 3 კაცისთვის ახლოს“\n• „იაფი სუში ვაკეში“\n• „რომანტიული ვახშამი 2 კაცისთვის“\n\nდააჭირეთ ნებისმიერ შემოთავაზებულ ადგილს დეტალების სანახავად, მარშრუტის ასაღებად ან იმის გასაგებად, რამდენად შორს არის თქვენგან.';

  @override
  String get gotIt => 'გასაგებია';
}
