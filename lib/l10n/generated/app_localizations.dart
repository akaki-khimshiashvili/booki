import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ka.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ka'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Booki'**
  String get appTitle;

  /// No description provided for @loginWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginWelcome;

  /// No description provided for @signUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get signUpTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reserve tables at the city\'s best restaurants. BookiAI takes care of the details.'**
  String get loginSubtitle;

  /// No description provided for @signUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Just an email and a password. That\'s all it takes.'**
  String get signUpSubtitle;

  /// No description provided for @orContinueWith.
  ///
  /// In en, this message translates to:
  /// **'or continue with'**
  String get orContinueWith;

  /// No description provided for @orDivider.
  ///
  /// In en, this message translates to:
  /// **'Or'**
  String get orDivider;

  /// No description provided for @rememberMe.
  ///
  /// In en, this message translates to:
  /// **'Remember me'**
  String get rememberMe;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @continueWithFacebook.
  ///
  /// In en, this message translates to:
  /// **'Continue with Facebook'**
  String get continueWithFacebook;

  /// No description provided for @interestsTitle.
  ///
  /// In en, this message translates to:
  /// **'What do you love to eat?'**
  String get interestsTitle;

  /// No description provided for @interestsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a few and we\'ll tailor your home feed and BookiAI\'s picks. You can always change this later.'**
  String get interestsSubtitle;

  /// No description provided for @interestsSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get interestsSkip;

  /// No description provided for @interestsContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get interestsContinue;

  /// No description provided for @interestsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get interestsSave;

  /// No description provided for @interestsSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String interestsSelectedCount(int count);

  /// No description provided for @changeInterests.
  ///
  /// In en, this message translates to:
  /// **'Edit your taste'**
  String get changeInterests;

  /// No description provided for @homeForYouTitle.
  ///
  /// In en, this message translates to:
  /// **'For you'**
  String get homeForYouTitle;

  /// No description provided for @homeTryNewTitle.
  ///
  /// In en, this message translates to:
  /// **'Try something new'**
  String get homeTryNewTitle;

  /// No description provided for @homeTryNewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A little outside your usual picks, but worth a shot.'**
  String get homeTryNewSubtitle;

  /// No description provided for @homePickInterestsPrompt.
  ///
  /// In en, this message translates to:
  /// **'Tell us what you like'**
  String get homePickInterestsPrompt;

  /// No description provided for @homePickInterestsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pick a few cuisines so we can tailor what shows up here.'**
  String get homePickInterestsSubtitle;

  /// No description provided for @addToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get addToFavorites;

  /// No description provided for @removeFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get removeFromFavorites;

  /// No description provided for @favoritesTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favoritesTitle;

  /// No description provided for @favoritesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get favoritesEmptyTitle;

  /// No description provided for @favoritesEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Save venues you love and they\'ll show up here.'**
  String get favoritesEmptyMessage;

  /// No description provided for @favoritesCardClosedLabel.
  ///
  /// In en, this message translates to:
  /// **'Currently closed'**
  String get favoritesCardClosedLabel;

  /// No description provided for @bookingsPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookings'**
  String get bookingsPageTitle;

  /// No description provided for @currentBookingsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Currently booked'**
  String get currentBookingsSectionTitle;

  /// No description provided for @noCurrentBookingMessage.
  ///
  /// In en, this message translates to:
  /// **'No active reservation right now.'**
  String get noCurrentBookingMessage;

  /// No description provided for @pastBookingsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Previous bookings'**
  String get pastBookingsSectionTitle;

  /// No description provided for @noPastBookingsMessage.
  ///
  /// In en, this message translates to:
  /// **'Your past reservations will show up here.'**
  String get noPastBookingsMessage;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @logIn.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get logIn;

  /// No description provided for @sessionExpiredMessage.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Please log in again.'**
  String get sessionExpiredMessage;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUp;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? Sign up'**
  String get noAccount;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Log in'**
  String get haveAccount;

  /// No description provided for @emailRequired.
  ///
  /// In en, this message translates to:
  /// **'Email is required'**
  String get emailRequired;

  /// No description provided for @emailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get emailInvalid;

  /// No description provided for @firstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get firstName;

  /// No description provided for @lastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get lastName;

  /// No description provided for @firstNameRequired.
  ///
  /// In en, this message translates to:
  /// **'First name is required'**
  String get firstNameRequired;

  /// No description provided for @lastNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Last name is required'**
  String get lastNameRequired;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Mobile phone'**
  String get phoneNumber;

  /// No description provided for @phoneHint.
  ///
  /// In en, this message translates to:
  /// **'5XX XXX XXX'**
  String get phoneHint;

  /// No description provided for @phoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Mobile phone is required'**
  String get phoneRequired;

  /// No description provided for @phoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid mobile number'**
  String get phoneInvalid;

  /// No description provided for @authPromptCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get authPromptCreateAccount;

  /// No description provided for @authPromptNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get authPromptNotNow;

  /// No description provided for @authPromptBookTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to book a table'**
  String get authPromptBookTitle;

  /// No description provided for @authPromptBookBody.
  ///
  /// In en, this message translates to:
  /// **'Create a free account to reserve tables, pre-order food and get a reminder before you go.'**
  String get authPromptBookBody;

  /// No description provided for @authPromptAiTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to chat with Booki AI'**
  String get authPromptAiTitle;

  /// No description provided for @authPromptAiBody.
  ///
  /// In en, this message translates to:
  /// **'Booki AI remembers your conversations and can book the table it finds for you.'**
  String get authPromptAiBody;

  /// No description provided for @authPromptFavoriteTitle.
  ///
  /// In en, this message translates to:
  /// **'Save places you love'**
  String get authPromptFavoriteTitle;

  /// No description provided for @authPromptFavoriteBody.
  ///
  /// In en, this message translates to:
  /// **'Create an account to keep your favorite restaurants in one place, on any device.'**
  String get authPromptFavoriteBody;

  /// No description provided for @authPromptReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to write a review'**
  String get authPromptReviewTitle;

  /// No description provided for @authPromptReviewBody.
  ///
  /// In en, this message translates to:
  /// **'Share your experience so other diners know what to expect.'**
  String get authPromptReviewBody;

  /// No description provided for @authPromptInterestsTitle.
  ///
  /// In en, this message translates to:
  /// **'Personalize your picks'**
  String get authPromptInterestsTitle;

  /// No description provided for @authPromptInterestsBody.
  ///
  /// In en, this message translates to:
  /// **'Tell us what you like to eat and we\'ll show those places first.'**
  String get authPromptInterestsBody;

  /// No description provided for @authPromptBookingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your bookings live here'**
  String get authPromptBookingsTitle;

  /// No description provided for @authPromptBookingsBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see upcoming reservations, get reminders and manage changes.'**
  String get authPromptBookingsBody;

  /// No description provided for @authPromptFavoritesTabTitle.
  ///
  /// In en, this message translates to:
  /// **'Your favorites live here'**
  String get authPromptFavoritesTabTitle;

  /// No description provided for @authPromptFavoritesTabBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to save restaurants and find them again in one tap.'**
  String get authPromptFavoritesTabBody;

  /// No description provided for @authPromptAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Booki account'**
  String get authPromptAccountTitle;

  /// No description provided for @authPromptAccountBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to manage your profile, name and phone number.'**
  String get authPromptAccountBody;

  /// No description provided for @homeGuestTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Booki'**
  String get homeGuestTitle;

  /// No description provided for @homeGuestBody.
  ///
  /// In en, this message translates to:
  /// **'Sign in to book tables, save favorites and chat with Booki AI.'**
  String get homeGuestBody;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get passwordRequired;

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get passwordTooShort;

  /// No description provided for @confirmEmailMessage.
  ///
  /// In en, this message translates to:
  /// **'Check your email to confirm your account.'**
  String get confirmEmailMessage;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @lightMode.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get lightMode;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get darkMode;

  /// No description provided for @systemMode.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get systemMode;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @haptics.
  ///
  /// In en, this message translates to:
  /// **'Haptics'**
  String get haptics;

  /// No description provided for @hapticFeedback.
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get hapticFeedback;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logOut;

  /// No description provided for @aiGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hi! I\'m Booki\'s assistant. Tell me what you\'re in the mood for (cuisine, budget, party size, neighborhood), and I\'ll find the best spots, then help you book a table right here in chat.'**
  String get aiGreeting;

  /// No description provided for @aiInputHint.
  ///
  /// In en, this message translates to:
  /// **'Message Booki AI'**
  String get aiInputHint;

  /// No description provided for @aiHomeInputPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Ask Booki AI anything...'**
  String get aiHomeInputPlaceholder;

  /// No description provided for @aiHomeTip.
  ///
  /// In en, this message translates to:
  /// **'Tap to start chatting'**
  String get aiHomeTip;

  /// No description provided for @aiChatLauncherPrompt.
  ///
  /// In en, this message translates to:
  /// **'Need help? Ask Booki AI whenever you\'re stuck.'**
  String get aiChatLauncherPrompt;

  /// No description provided for @deleteChat.
  ///
  /// In en, this message translates to:
  /// **'Delete chat'**
  String get deleteChat;

  /// No description provided for @deleteChatConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this chat?'**
  String get deleteChatConfirmTitle;

  /// No description provided for @deleteChatConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'This will permanently delete this conversation. This cannot be undone.'**
  String get deleteChatConfirmMessage;

  /// No description provided for @chatDeleted.
  ///
  /// In en, this message translates to:
  /// **'Chat deleted'**
  String get chatDeleted;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @chatHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get chatHistoryTitle;

  /// No description provided for @newChat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get newChat;

  /// No description provided for @noChatsYet.
  ///
  /// In en, this message translates to:
  /// **'No previous chats yet'**
  String get noChatsYet;

  /// No description provided for @noChatsYetHint.
  ///
  /// In en, this message translates to:
  /// **'Start a conversation with Booki AI and it\'ll show up here.'**
  String get noChatsYetHint;

  /// No description provided for @chatTimeJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get chatTimeJustNow;

  /// No description provided for @chatTimeMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String chatTimeMinutesAgo(int minutes);

  /// No description provided for @chatTimeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String chatTimeHoursAgo(int hours);

  /// No description provided for @chatTimeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String chatTimeDaysAgo(int days);

  /// No description provided for @aiHomeDescription.
  ///
  /// In en, this message translates to:
  /// **'Tell Booki AI what you\'re craving, your budget, or who you\'re with, and we\'ll find the perfect spot for you.'**
  String get aiHomeDescription;

  /// No description provided for @aiTryAsking.
  ///
  /// In en, this message translates to:
  /// **'Try asking'**
  String get aiTryAsking;

  /// No description provided for @aiSamplePrompt1.
  ///
  /// In en, this message translates to:
  /// **'Find me the best place nearby for burgers, we have a company of 3'**
  String get aiSamplePrompt1;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @forgotPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Forgot password'**
  String get forgotPasswordTitle;

  /// No description provided for @forgotPasswordDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and we\'ll send you a code to reset your password.'**
  String get forgotPasswordDescription;

  /// No description provided for @sendResetCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendResetCode;

  /// No description provided for @resetCodeSentMessage.
  ///
  /// In en, this message translates to:
  /// **'We\'ve sent a code to your email.'**
  String get resetCodeSentMessage;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetPasswordTitle;

  /// No description provided for @resetPasswordDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter the code we sent to {email} and choose a new password.'**
  String resetPasswordDescription(String email);

  /// No description provided for @verificationCode.
  ///
  /// In en, this message translates to:
  /// **'Verification code'**
  String get verificationCode;

  /// No description provided for @verificationCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the code we sent you'**
  String get verificationCodeRequired;

  /// No description provided for @verificationCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get verificationCodeInvalid;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// No description provided for @confirmPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your password'**
  String get confirmPasswordRequired;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @resetPasswordButton.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetPasswordButton;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get resendCode;

  /// No description provided for @passwordResetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password updated. Please log in.'**
  String get passwordResetSuccess;

  /// No description provided for @backToLogin.
  ///
  /// In en, this message translates to:
  /// **'Back to login'**
  String get backToLogin;

  /// No description provided for @chatHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'How to use Booki AI'**
  String get chatHelpTitle;

  /// No description provided for @chatHelpIntro.
  ///
  /// In en, this message translates to:
  /// **'Just tell me what you\'re looking for: cuisine, budget, how many people, or the neighborhood you\'re in.'**
  String get chatHelpIntro;

  /// No description provided for @chatHelpExamplesLabel.
  ///
  /// In en, this message translates to:
  /// **'Try tapping one to get started'**
  String get chatHelpExamplesLabel;

  /// No description provided for @chatHelpExample1.
  ///
  /// In en, this message translates to:
  /// **'Best burgers nearby for 3 people'**
  String get chatHelpExample1;

  /// No description provided for @chatHelpExample2.
  ///
  /// In en, this message translates to:
  /// **'Best sushi place in Vake'**
  String get chatHelpExample2;

  /// No description provided for @chatHelpExample3.
  ///
  /// In en, this message translates to:
  /// **'Romantic dinner with my partner'**
  String get chatHelpExample3;

  /// No description provided for @chatHelpOutro.
  ///
  /// In en, this message translates to:
  /// **'Tap any suggested place to see more details, get directions, or check how far it is from you. You can keep chatting anytime to refine your search.'**
  String get chatHelpOutro;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @directionsDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Get directions'**
  String get directionsDialogTitle;

  /// No description provided for @directionsDialogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a maps app'**
  String get directionsDialogSubtitle;

  /// No description provided for @googleMapsLabel.
  ///
  /// In en, this message translates to:
  /// **'Google Maps'**
  String get googleMapsLabel;

  /// No description provided for @appleMapsLabel.
  ///
  /// In en, this message translates to:
  /// **'Apple Maps'**
  String get appleMapsLabel;

  /// No description provided for @directionsLaunchError.
  ///
  /// In en, this message translates to:
  /// **'Could not open navigation: {error}'**
  String directionsLaunchError(String error);

  /// No description provided for @venueSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search venues or dishes...'**
  String get venueSearchHint;

  /// No description provided for @venueEmptyResults.
  ///
  /// In en, this message translates to:
  /// **'No venues match your filters'**
  String get venueEmptyResults;

  /// No description provided for @venueLoadError.
  ///
  /// In en, this message translates to:
  /// **'Failed to load venues: {error}'**
  String venueLoadError(String error);

  /// No description provided for @quickFilterTopRated.
  ///
  /// In en, this message translates to:
  /// **'Top rated'**
  String get quickFilterTopRated;

  /// No description provided for @menuSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search this menu...'**
  String get menuSearchHint;

  /// No description provided for @menuSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No dishes match your search'**
  String get menuSearchEmpty;

  /// No description provided for @venueCardMoreDishes.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String venueCardMoreDishes(int count);

  /// No description provided for @bookATable.
  ///
  /// In en, this message translates to:
  /// **'Book a table'**
  String get bookATable;

  /// No description provided for @seeFullDetails.
  ///
  /// In en, this message translates to:
  /// **'See full details'**
  String get seeFullDetails;

  /// No description provided for @bookingScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Book a table · {venueTitle}'**
  String bookingScreenTitle(String venueTitle);

  /// No description provided for @noBookableSeatsYet.
  ///
  /// In en, this message translates to:
  /// **'No bookable seats yet'**
  String get noBookableSeatsYet;

  /// No description provided for @filterBySeatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Filter by seating'**
  String get filterBySeatingLabel;

  /// No description provided for @seatFilterAllOption.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get seatFilterAllOption;

  /// No description provided for @noSeatsMatchFilterMessage.
  ///
  /// In en, this message translates to:
  /// **'No seats match this filter'**
  String get noSeatsMatchFilterMessage;

  /// No description provided for @failedToLoadSeats.
  ///
  /// In en, this message translates to:
  /// **'Failed to load seats: {error}'**
  String failedToLoadSeats(String error);

  /// No description provided for @floorLabel.
  ///
  /// In en, this message translates to:
  /// **'Floor {floor}'**
  String floorLabel(String floor);

  /// No description provided for @otherFloorLabel.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get otherFloorLabel;

  /// No description provided for @outdoorLabel.
  ///
  /// In en, this message translates to:
  /// **'Outdoor'**
  String get outdoorLabel;

  /// No description provided for @seatTypeIndoor.
  ///
  /// In en, this message translates to:
  /// **'Indoor'**
  String get seatTypeIndoor;

  /// No description provided for @seatTypeWindow.
  ///
  /// In en, this message translates to:
  /// **'Window'**
  String get seatTypeWindow;

  /// No description provided for @seatTypeTv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get seatTypeTv;

  /// No description provided for @seatTypePrivateRoom.
  ///
  /// In en, this message translates to:
  /// **'Private Room'**
  String get seatTypePrivateRoom;

  /// No description provided for @seatTypeBarCounter.
  ///
  /// In en, this message translates to:
  /// **'Bar Counter'**
  String get seatTypeBarCounter;

  /// No description provided for @seatStatusFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get seatStatusFree;

  /// No description provided for @seatStatusBooked.
  ///
  /// In en, this message translates to:
  /// **'Booked'**
  String get seatStatusBooked;

  /// No description provided for @seatStatusOccupied.
  ///
  /// In en, this message translates to:
  /// **'Occupied'**
  String get seatStatusOccupied;

  /// No description provided for @seatStatusBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get seatStatusBlocked;

  /// No description provided for @seatDefaultName.
  ///
  /// In en, this message translates to:
  /// **'Seat'**
  String get seatDefaultName;

  /// No description provided for @seatCapacityRange.
  ///
  /// In en, this message translates to:
  /// **'{min}-{max} seats'**
  String seatCapacityRange(int min, int max);

  /// No description provided for @seatUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'This seat is currently {status} and can\'t be booked right now.'**
  String seatUnavailableMessage(String status);

  /// No description provided for @seatReservedTimesTitle.
  ///
  /// In en, this message translates to:
  /// **'This seat is reserved at these times'**
  String get seatReservedTimesTitle;

  /// No description provided for @seatMaybeStillBookableHint.
  ///
  /// In en, this message translates to:
  /// **'This seat may still have open times today. Tap to check'**
  String get seatMaybeStillBookableHint;

  /// No description provided for @partySizeLabel.
  ///
  /// In en, this message translates to:
  /// **'Party size'**
  String get partySizeLabel;

  /// No description provided for @whenLabel.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get whenLabel;

  /// No description provided for @nowLabel.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get nowLabel;

  /// No description provided for @pickATimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Pick a time'**
  String get pickATimeLabel;

  /// No description provided for @todayAt.
  ///
  /// In en, this message translates to:
  /// **'Today {time}'**
  String todayAt(String time);

  /// No description provided for @bookingWindowCaption.
  ///
  /// In en, this message translates to:
  /// **'Today only, bookable until {time}'**
  String bookingWindowCaption(String time);

  /// No description provided for @bookingClosedTodayTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking closed for today'**
  String get bookingClosedTodayTitle;

  /// No description provided for @bookingClosedAllDaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'{venueTitle} isn\'t taking bookings today.'**
  String bookingClosedAllDaySubtitle(String venueTitle);

  /// No description provided for @bookingClosedTooCloseSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{venueTitle} closes at {closeTime} today. Bookings close 1 hour before closing.'**
  String bookingClosedTooCloseSubtitle(String venueTitle, String closeTime);

  /// No description provided for @requestThisSeatButton.
  ///
  /// In en, this message translates to:
  /// **'Request this seat'**
  String get requestThisSeatButton;

  /// No description provided for @addFoodToBookingLabel.
  ///
  /// In en, this message translates to:
  /// **'Add food to your booking?'**
  String get addFoodToBookingLabel;

  /// No description provided for @addDishesFromMenuButton.
  ///
  /// In en, this message translates to:
  /// **'Add dishes from the menu'**
  String get addDishesFromMenuButton;

  /// No description provided for @foodOrderSummaryLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} added · {total} GEL'**
  String foodOrderSummaryLabel(int count, String total);

  /// No description provided for @editFoodOrderButton.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editFoodOrderButton;

  /// No description provided for @orderedDishesSummary.
  ///
  /// In en, this message translates to:
  /// **'Ordered: {count} · {total} GEL'**
  String orderedDishesSummary(int count, String total);

  /// No description provided for @addToOrderButton.
  ///
  /// In en, this message translates to:
  /// **'Add to order'**
  String get addToOrderButton;

  /// No description provided for @yourOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Your order'**
  String get yourOrderTitle;

  /// No description provided for @cartEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Nothing added yet. Tap + on a dish in the menu to add it here.'**
  String get cartEmptyMessage;

  /// No description provided for @orderTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get orderTotalLabel;

  /// No description provided for @cartDoneButton.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get cartDoneButton;

  /// No description provided for @dishPriceEachLabel.
  ///
  /// In en, this message translates to:
  /// **'{price} GEL each'**
  String dishPriceEachLabel(String price);

  /// No description provided for @foodOrderCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count} added'**
  String foodOrderCountLabel(int count);

  /// No description provided for @viewOrderButton.
  ///
  /// In en, this message translates to:
  /// **'{total} GEL · View order'**
  String viewOrderButton(String total);

  /// No description provided for @reviewBookingTitle.
  ///
  /// In en, this message translates to:
  /// **'Review your booking'**
  String get reviewBookingTitle;

  /// No description provided for @reviewBookingWhereLabel.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get reviewBookingWhereLabel;

  /// No description provided for @reviewFoodOrderLabel.
  ///
  /// In en, this message translates to:
  /// **'Food order'**
  String get reviewFoodOrderLabel;

  /// No description provided for @reviewNoFoodAddedMessage.
  ///
  /// In en, this message translates to:
  /// **'No food added, just the table'**
  String get reviewNoFoodAddedMessage;

  /// No description provided for @reviewBackButton.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get reviewBackButton;

  /// No description provided for @confirmBookingButton.
  ///
  /// In en, this message translates to:
  /// **'Confirm booking'**
  String get confirmBookingButton;

  /// No description provided for @aiSeatSuggestionLabel.
  ///
  /// In en, this message translates to:
  /// **'Suggested table'**
  String get aiSeatSuggestionLabel;

  /// No description provided for @aiSeatSuggestionButton.
  ///
  /// In en, this message translates to:
  /// **'Review & book'**
  String get aiSeatSuggestionButton;

  /// No description provided for @browseAllSeatsButton.
  ///
  /// In en, this message translates to:
  /// **'Find seat myself'**
  String get browseAllSeatsButton;

  /// No description provided for @seatPhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get seatPhotosTitle;

  /// No description provided for @viewSeatPhotosButton.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{View photo} other{View {count} photos}}'**
  String viewSeatPhotosButton(int count);

  /// No description provided for @bookingRequestPlaceholderText.
  ///
  /// In en, this message translates to:
  /// **'Your booking request will appear in the Bookings section.'**
  String get bookingRequestPlaceholderText;

  /// No description provided for @visitBookingsButton.
  ///
  /// In en, this message translates to:
  /// **'Visit'**
  String get visitBookingsButton;

  /// No description provided for @seatMapLinkText.
  ///
  /// In en, this message translates to:
  /// **'See every table at {venue} and pick a time yourself.'**
  String seatMapLinkText(String venue);

  /// No description provided for @openSeatMapButton.
  ///
  /// In en, this message translates to:
  /// **'Open seat map'**
  String get openSeatMapButton;

  /// No description provided for @bookingConfirmedMessage.
  ///
  /// In en, this message translates to:
  /// **'Confirmed! {seat} is booked.'**
  String bookingConfirmedMessage(String seat);

  /// No description provided for @bookingDeclinedMessage.
  ///
  /// In en, this message translates to:
  /// **'Declined: the venue couldn\'t accommodate this request.'**
  String get bookingDeclinedMessage;

  /// No description provided for @bookingDeniedDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Booking request denied'**
  String get bookingDeniedDialogTitle;

  /// No description provided for @bookingDeniedGenericMessage.
  ///
  /// In en, this message translates to:
  /// **'Your booking request was denied.'**
  String get bookingDeniedGenericMessage;

  /// No description provided for @bookingDeniedFoodUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'Your request was denied because {dishes} was unavailable.'**
  String bookingDeniedFoodUnavailableMessage(String dishes);

  /// No description provided for @bookingDeniedSeatConflictMessage.
  ///
  /// In en, this message translates to:
  /// **'This place got already reserved.'**
  String get bookingDeniedSeatConflictMessage;

  /// No description provided for @tryAnotherOptionButton.
  ///
  /// In en, this message translates to:
  /// **'Try another option'**
  String get tryAnotherOptionButton;

  /// No description provided for @okButton.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get okButton;

  /// No description provided for @seatPendingLabel.
  ///
  /// In en, this message translates to:
  /// **'Reserving for {time}'**
  String seatPendingLabel(String time);

  /// No description provided for @seatPendingNotice.
  ///
  /// In en, this message translates to:
  /// **'Someone else already requested this seat for around this time, but you can still pick a different time.'**
  String get seatPendingNotice;

  /// No description provided for @seatReservedSlotLabel.
  ///
  /// In en, this message translates to:
  /// **'Reserved'**
  String get seatReservedSlotLabel;

  /// No description provided for @seatSlotUnavailableMessage.
  ///
  /// In en, this message translates to:
  /// **'That time isn\'t available for this seat. Please pick another.'**
  String get seatSlotUnavailableMessage;

  /// No description provided for @noAvailableTimesTodayMessage.
  ///
  /// In en, this message translates to:
  /// **'No available times left for this seat today.'**
  String get noAvailableTimesTodayMessage;

  /// No description provided for @bookingCompletedMessage.
  ///
  /// In en, this message translates to:
  /// **'{seat} is complete.'**
  String bookingCompletedMessage(String seat);

  /// No description provided for @bookingPendingMessage.
  ///
  /// In en, this message translates to:
  /// **'Request sent. Waiting for the venue to respond...'**
  String get bookingPendingMessage;

  /// No description provided for @yourBookingTitle.
  ///
  /// In en, this message translates to:
  /// **'You booked this seat'**
  String get yourBookingTitle;

  /// No description provided for @yourBookingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Party of {partySize} · {time} · {status}'**
  String yourBookingSubtitle(int partySize, String time, String status);

  /// No description provided for @bookingStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get bookingStatusConfirmed;

  /// No description provided for @bookingStatusDeclined.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get bookingStatusDeclined;

  /// No description provided for @bookingStatusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get bookingStatusCompleted;

  /// No description provided for @bookingStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get bookingStatusPending;

  /// No description provided for @bookingStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get bookingStatusExpired;

  /// No description provided for @yourBookingsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Your bookings'**
  String get yourBookingsSectionTitle;

  /// No description provided for @noBookingsYetMessage.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t reserved anything yet'**
  String get noBookingsYetMessage;

  /// No description provided for @reservedByYouLabel.
  ///
  /// In en, this message translates to:
  /// **'Reserved by you'**
  String get reservedByYouLabel;

  /// No description provided for @cancelBookingRequestTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this booking request?'**
  String get cancelBookingRequestTitle;

  /// No description provided for @removeBookingTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove this booking?'**
  String get removeBookingTitle;

  /// No description provided for @cancelBookingRequestMessage.
  ///
  /// In en, this message translates to:
  /// **'The venue hasn\'t responded yet, so you can still cancel your request.'**
  String get cancelBookingRequestMessage;

  /// No description provided for @removeBookingMessage.
  ///
  /// In en, this message translates to:
  /// **'This just clears it from your list, since it\'s already over.'**
  String get removeBookingMessage;

  /// No description provided for @keepItButton.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get keepItButton;

  /// No description provided for @cancelRequestButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel request'**
  String get cancelRequestButton;

  /// No description provided for @removeButton.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeButton;

  /// No description provided for @clearAllButton.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAllButton;

  /// No description provided for @clearAllBookingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear all previous bookings?'**
  String get clearAllBookingsTitle;

  /// No description provided for @clearAllBookingsMessage.
  ///
  /// In en, this message translates to:
  /// **'This removes every previous booking from your list. This can\'t be undone.'**
  String get clearAllBookingsMessage;

  /// No description provided for @bookingCardSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{seatName} · Party of {partySize}'**
  String bookingCardSubtitle(String seatName, int partySize);

  /// No description provided for @feedbackSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'How was your visit to {venueTitle}?'**
  String feedbackSheetTitle(String venueTitle);

  /// No description provided for @feedbackVenueRatingLabel.
  ///
  /// In en, this message translates to:
  /// **'Rate the venue'**
  String get feedbackVenueRatingLabel;

  /// No description provided for @feedbackAiRatingLabel.
  ///
  /// In en, this message translates to:
  /// **'How good was the AI\'s suggestion?'**
  String get feedbackAiRatingLabel;

  /// No description provided for @feedbackAiRatingHint.
  ///
  /// In en, this message translates to:
  /// **'1 = not helpful · 10 = perfect match'**
  String get feedbackAiRatingHint;

  /// No description provided for @feedbackNotesHint.
  ///
  /// In en, this message translates to:
  /// **'Any notes? (optional)'**
  String get feedbackNotesHint;

  /// No description provided for @feedbackSkipButton.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get feedbackSkipButton;

  /// No description provided for @feedbackSubmitButton.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get feedbackSubmitButton;

  /// No description provided for @feedbackThankYouMessage.
  ///
  /// In en, this message translates to:
  /// **'Thanks for the feedback!'**
  String get feedbackThankYouMessage;

  /// No description provided for @feedbackRatingRequiredMessage.
  ///
  /// In en, this message translates to:
  /// **'Please rate the venue first'**
  String get feedbackRatingRequiredMessage;

  /// No description provided for @feedbackSubmitFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t submit your feedback. Please try again'**
  String get feedbackSubmitFailedMessage;

  /// No description provided for @cancelBookingFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t cancel your booking. Please try again'**
  String get cancelBookingFailedMessage;

  /// No description provided for @randomizerHomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Feeling lucky?'**
  String get randomizerHomeTitle;

  /// No description provided for @randomizerHomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask BookiAI to surprise you'**
  String get randomizerHomeSubtitle;

  /// No description provided for @randomizerTooltip.
  ///
  /// In en, this message translates to:
  /// **'Surprise me'**
  String get randomizerTooltip;

  /// No description provided for @directionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get directionsTooltip;

  /// No description provided for @bookButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get bookButtonLabel;

  /// No description provided for @randomizerSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Randomizer'**
  String get randomizerSheetTitle;

  /// No description provided for @randomizerSheetSubtitle.
  ///
  /// In en, this message translates to:
  /// **'BookiAI picks: tell it what you\'re in the mood for'**
  String get randomizerSheetSubtitle;

  /// No description provided for @randomizerHelpVenue.
  ///
  /// In en, this message translates to:
  /// **'BookiAI picks a restaurant for you and tells you what to eat there. Narrow it down by cuisine and location, or keep “Something different” to discover somewhere new.'**
  String get randomizerHelpVenue;

  /// No description provided for @randomizerHelpFood.
  ///
  /// In en, this message translates to:
  /// **'Already know where you\'re going? Pick the venue and BookiAI chooses what you should order.'**
  String get randomizerHelpFood;

  /// No description provided for @randomizerHowItWorks.
  ///
  /// In en, this message translates to:
  /// **'How it works'**
  String get randomizerHowItWorks;

  /// No description provided for @randomizerModeVenue.
  ///
  /// In en, this message translates to:
  /// **'Venue'**
  String get randomizerModeVenue;

  /// No description provided for @randomizerModeFood.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get randomizerModeFood;

  /// No description provided for @randomizerCuisineSectionLabel.
  ///
  /// In en, this message translates to:
  /// **'Cuisine'**
  String get randomizerCuisineSectionLabel;

  /// No description provided for @randomizerCuisineMyInterests.
  ///
  /// In en, this message translates to:
  /// **'My interests'**
  String get randomizerCuisineMyInterests;

  /// No description provided for @randomizerCuisineOther.
  ///
  /// In en, this message translates to:
  /// **'Something different'**
  String get randomizerCuisineOther;

  /// No description provided for @randomizerCuisineSelect.
  ///
  /// In en, this message translates to:
  /// **'Choose cuisines'**
  String get randomizerCuisineSelect;

  /// No description provided for @randomizerNoInterestsHint.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t picked any cuisine interests yet, so this matches any cuisine.'**
  String get randomizerNoInterestsHint;

  /// No description provided for @randomizerDistrictLabel.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get randomizerDistrictLabel;

  /// No description provided for @randomizerAnyDistrict.
  ///
  /// In en, this message translates to:
  /// **'Anywhere'**
  String get randomizerAnyDistrict;

  /// No description provided for @randomizerSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search venues by name...'**
  String get randomizerSearchHint;

  /// No description provided for @randomizerSearchEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'No venues found'**
  String get randomizerSearchEmptyMessage;

  /// No description provided for @randomizerChangeVenueButton.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get randomizerChangeVenueButton;

  /// No description provided for @randomizerFoodPickVenueHint.
  ///
  /// In en, this message translates to:
  /// **'Search for the venue you\'re heading to'**
  String get randomizerFoodPickVenueHint;

  /// No description provided for @randomizerRandomizeButton.
  ///
  /// In en, this message translates to:
  /// **'Randomize'**
  String get randomizerRandomizeButton;

  /// No description provided for @randomizerPromptVenueBase.
  ///
  /// In en, this message translates to:
  /// **'Surprise me with a great restaurant'**
  String get randomizerPromptVenueBase;

  /// No description provided for @randomizerPromptCuisineInterests.
  ///
  /// In en, this message translates to:
  /// **'that matches my usual taste'**
  String get randomizerPromptCuisineInterests;

  /// No description provided for @randomizerPromptCuisineOther.
  ///
  /// In en, this message translates to:
  /// **'that\'s totally different from what I\'d usually pick'**
  String get randomizerPromptCuisineOther;

  /// No description provided for @randomizerPromptCuisineSelected.
  ///
  /// In en, this message translates to:
  /// **'serving {cuisines}'**
  String randomizerPromptCuisineSelected(String cuisines);

  /// No description provided for @randomizerPromptDistricts.
  ///
  /// In en, this message translates to:
  /// **'in {districts}'**
  String randomizerPromptDistricts(String districts);

  /// No description provided for @randomizerPromptJoinOr.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get randomizerPromptJoinOr;

  /// No description provided for @randomizerPromptVenueFoodSuffix.
  ///
  /// In en, this message translates to:
  /// **'Also tell me what I should eat there!'**
  String get randomizerPromptVenueFoodSuffix;

  /// No description provided for @randomizerPromptFoodAtVenue.
  ///
  /// In en, this message translates to:
  /// **'I\'m heading to {venueTitle}. Surprise me with something good to eat there!'**
  String randomizerPromptFoodAtVenue(String venueTitle);

  /// No description provided for @onboardingWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Booki'**
  String get onboardingWelcomeTitle;

  /// No description provided for @onboardingWelcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your table, found in seconds.'**
  String get onboardingWelcomeSubtitle;

  /// No description provided for @onboardingAboutTitle.
  ///
  /// In en, this message translates to:
  /// **'Great food, effortlessly found'**
  String get onboardingAboutTitle;

  /// No description provided for @onboardingAboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Booki brings restaurants, cafés, and your own AI concierge together in one place, so finding somewhere great to eat is never a chore.'**
  String get onboardingAboutSubtitle;

  /// No description provided for @onboardingSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Just tell Booki AI'**
  String get onboardingSearchTitle;

  /// No description provided for @onboardingSearchSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Cuisine, budget, mood, or who you\'re with: describe what you\'re craving and Booki AI finds the spots that fit.'**
  String get onboardingSearchSubtitle;

  /// No description provided for @onboardingCatalogTitle.
  ///
  /// In en, this message translates to:
  /// **'Browse & book in taps'**
  String get onboardingCatalogTitle;

  /// No description provided for @onboardingCatalogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Explore the full venue catalog and pick your own table, or just tell Booki AI you\'d like to reserve a seat, and it\'ll book it for you right there in the chat. No calls, no waiting.'**
  String get onboardingCatalogSubtitle;

  /// No description provided for @onboardingGetStartedTitle.
  ///
  /// In en, this message translates to:
  /// **'Ready when you are'**
  String get onboardingGetStartedTitle;

  /// No description provided for @onboardingGetStartedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create your account and start discovering your city\'s best tables.'**
  String get onboardingGetStartedSubtitle;

  /// No description provided for @onboardingSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// No description provided for @onboardingNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// No description provided for @onboardingGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get onboardingGetStarted;

  /// No description provided for @replayOnboarding.
  ///
  /// In en, this message translates to:
  /// **'Replay welcome tour'**
  String get replayOnboarding;

  /// No description provided for @offersTitle.
  ///
  /// In en, this message translates to:
  /// **'Offers'**
  String get offersTitle;

  /// No description provided for @offersSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search restaurants...'**
  String get offersSearchHint;

  /// No description provided for @offersEmptyResults.
  ///
  /// In en, this message translates to:
  /// **'No offers match your search'**
  String get offersEmptyResults;

  /// No description provided for @offersLoadError.
  ///
  /// In en, this message translates to:
  /// **'Failed to load offers: {error}'**
  String offersLoadError(String error);

  /// No description provided for @offersFilterNearMe.
  ///
  /// In en, this message translates to:
  /// **'Near me'**
  String get offersFilterNearMe;

  /// No description provided for @offersFilterEndingSoon.
  ///
  /// In en, this message translates to:
  /// **'Ending soon'**
  String get offersFilterEndingSoon;

  /// No description provided for @offersFilterNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get offersFilterNew;

  /// No description provided for @offersFilterTopRated.
  ///
  /// In en, this message translates to:
  /// **'Top rated'**
  String get offersFilterTopRated;

  /// No description provided for @offersEndsToday.
  ///
  /// In en, this message translates to:
  /// **'Ends today'**
  String get offersEndsToday;

  /// No description provided for @offersEndsTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Ends tomorrow'**
  String get offersEndsTomorrow;

  /// No description provided for @offersDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} days left'**
  String offersDaysLeft(int count);

  /// No description provided for @offersNewBadge.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get offersNewBadge;

  /// No description provided for @offersDistanceMeters.
  ///
  /// In en, this message translates to:
  /// **'{meters} m away'**
  String offersDistanceMeters(int meters);

  /// No description provided for @offersDistanceKm.
  ///
  /// In en, this message translates to:
  /// **'{km} km away'**
  String offersDistanceKm(String km);

  /// No description provided for @offersLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t access your location. Check your location permissions and try again'**
  String get offersLocationUnavailable;

  /// No description provided for @offersSeeDetails.
  ///
  /// In en, this message translates to:
  /// **'See details'**
  String get offersSeeDetails;

  /// No description provided for @offersHideDetails.
  ///
  /// In en, this message translates to:
  /// **'Hide details'**
  String get offersHideDetails;

  /// No description provided for @offersStartsLabel.
  ///
  /// In en, this message translates to:
  /// **'Starts'**
  String get offersStartsLabel;

  /// No description provided for @offersEndsLabel.
  ///
  /// In en, this message translates to:
  /// **'Ends'**
  String get offersEndsLabel;

  /// No description provided for @offersCategoryButtonRestaurant.
  ///
  /// In en, this message translates to:
  /// **'Restaurant'**
  String get offersCategoryButtonRestaurant;

  /// No description provided for @offersCategoryButtonCafe.
  ///
  /// In en, this message translates to:
  /// **'Cafe'**
  String get offersCategoryButtonCafe;

  /// No description provided for @offersCategoryButtonBar.
  ///
  /// In en, this message translates to:
  /// **'Bar'**
  String get offersCategoryButtonBar;

  /// No description provided for @offersCategoryButtonFastFood.
  ///
  /// In en, this message translates to:
  /// **'Fast food'**
  String get offersCategoryButtonFastFood;

  /// No description provided for @offersCategoryButtonBakery.
  ///
  /// In en, this message translates to:
  /// **'Bakery'**
  String get offersCategoryButtonBakery;

  /// No description provided for @offersCategoryButtonGamingHub.
  ///
  /// In en, this message translates to:
  /// **'Gaming hub'**
  String get offersCategoryButtonGamingHub;

  /// No description provided for @reminderNotificationTitle.
  ///
  /// In en, this message translates to:
  /// **'Still coming to {venue}?'**
  String reminderNotificationTitle(String venue);

  /// No description provided for @reminderNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'{seat} is booked for you at {time}. Tap to let the venue know you\'re on your way, or cancel if plans changed.'**
  String reminderNotificationBody(String seat, String time);

  /// No description provided for @arrivalPromptTitle.
  ///
  /// In en, this message translates to:
  /// **'Still coming at {time}?'**
  String arrivalPromptTitle(String time);

  /// No description provided for @arrivalPromptBody.
  ///
  /// In en, this message translates to:
  /// **'Let {venue} know you\'re on your way, or free the table if your plans changed.'**
  String arrivalPromptBody(String venue);

  /// No description provided for @arrivalComingButton.
  ///
  /// In en, this message translates to:
  /// **'I\'m coming'**
  String get arrivalComingButton;

  /// No description provided for @arrivalCancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel booking'**
  String get arrivalCancelButton;

  /// No description provided for @arrivalConfirmedLabel.
  ///
  /// In en, this message translates to:
  /// **'You confirmed you\'re coming'**
  String get arrivalConfirmedLabel;

  /// No description provided for @arrivalCancelConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this booking?'**
  String get arrivalCancelConfirmTitle;

  /// No description provided for @arrivalCancelConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Your table will be released for other guests. This can\'t be undone.'**
  String get arrivalCancelConfirmMessage;

  /// No description provided for @arrivalAnswerFailedMessage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send your answer. Check your connection and try again.'**
  String get arrivalAnswerFailedMessage;

  /// No description provided for @bookingTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get bookingTimeLabel;

  /// No description provided for @bookingGuestsLabel.
  ///
  /// In en, this message translates to:
  /// **'Guests'**
  String get bookingGuestsLabel;

  /// No description provided for @bookingFoodLabel.
  ///
  /// In en, this message translates to:
  /// **'Food'**
  String get bookingFoodLabel;

  /// No description provided for @todayLabel.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get todayLabel;

  /// No description provided for @noFoodOrderedLabel.
  ///
  /// In en, this message translates to:
  /// **'None yet'**
  String get noFoodOrderedLabel;

  /// No description provided for @dishCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 dish} other{{count} dishes}}'**
  String dishCount(int count);

  /// No description provided for @priceGel.
  ///
  /// In en, this message translates to:
  /// **'{amount} GEL'**
  String priceGel(String amount);

  /// No description provided for @moreOrderItems.
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String moreOrderItems(int count);

  /// No description provided for @liveSeatingButton.
  ///
  /// In en, this message translates to:
  /// **'Live seating'**
  String get liveSeatingButton;

  /// No description provided for @venuePageButton.
  ///
  /// In en, this message translates to:
  /// **'Venue page'**
  String get venuePageButton;

  /// No description provided for @noFoodOrderedMessage.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t ordered any food for this booking.'**
  String get noFoodOrderedMessage;

  /// No description provided for @aiRatingQuestion.
  ///
  /// In en, this message translates to:
  /// **'How is Booki AI doing?'**
  String get aiRatingQuestion;

  /// No description provided for @aiRatingBad.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get aiRatingBad;

  /// No description provided for @aiRatingFine.
  ///
  /// In en, this message translates to:
  /// **'Fine'**
  String get aiRatingFine;

  /// No description provided for @aiRatingGreat.
  ///
  /// In en, this message translates to:
  /// **'Great'**
  String get aiRatingGreat;

  /// No description provided for @aiRatingDismiss.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get aiRatingDismiss;

  /// No description provided for @aiRatingThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks for the feedback!'**
  String get aiRatingThanks;

  /// No description provided for @aiRatingThanksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'It helps us make Booki AI better.'**
  String get aiRatingThanksSubtitle;

  /// No description provided for @bookFormTitle.
  ///
  /// In en, this message translates to:
  /// **'Book a table'**
  String get bookFormTitle;

  /// No description provided for @bookFormIntro.
  ///
  /// In en, this message translates to:
  /// **'Tell Booki AI what you need and it will find the best free table for you. Fill in the required parts. You can leave anything optional blank.'**
  String get bookFormIntro;

  /// No description provided for @bookFormRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get bookFormRequired;

  /// No description provided for @bookFormOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get bookFormOptional;

  /// No description provided for @bookFormPartySize.
  ///
  /// In en, this message translates to:
  /// **'How many people?'**
  String get bookFormPartySize;

  /// No description provided for @bookFormTime.
  ///
  /// In en, this message translates to:
  /// **'When?'**
  String get bookFormTime;

  /// No description provided for @bookFormTimeHint.
  ///
  /// In en, this message translates to:
  /// **'Bookings are for today.'**
  String get bookFormTimeHint;

  /// No description provided for @bookFormNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get bookFormNow;

  /// No description provided for @bookFormOtherTime.
  ///
  /// In en, this message translates to:
  /// **'Other time'**
  String get bookFormOtherTime;

  /// No description provided for @bookFormTimeTooEarly.
  ///
  /// In en, this message translates to:
  /// **'Pick a time later today.'**
  String get bookFormTimeTooEarly;

  /// No description provided for @bookFormSeating.
  ///
  /// In en, this message translates to:
  /// **'Where would you like to sit?'**
  String get bookFormSeating;

  /// No description provided for @bookFormSeatingHint.
  ///
  /// In en, this message translates to:
  /// **'Leave blank and Booki AI picks the best fit.'**
  String get bookFormSeatingHint;

  /// No description provided for @bookFormNote.
  ///
  /// In en, this message translates to:
  /// **'Anything else?'**
  String get bookFormNote;

  /// No description provided for @bookFormNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. birthday, high chair, quiet corner'**
  String get bookFormNoteHint;

  /// No description provided for @bookFormSubmit.
  ///
  /// In en, this message translates to:
  /// **'Find my table'**
  String get bookFormSubmit;

  /// No description provided for @bookFormPickTimeFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose a time to continue'**
  String get bookFormPickTimeFirst;

  /// No description provided for @bookFormLiveSeats.
  ///
  /// In en, this message translates to:
  /// **'View live seats'**
  String get bookFormLiveSeats;

  /// No description provided for @bookFormMessage.
  ///
  /// In en, this message translates to:
  /// **'Book a table at {venue} for {count, plural, =1{1 person} other{{count} people}}'**
  String bookFormMessage(String venue, int count);

  /// No description provided for @bookFormMessageNow.
  ///
  /// In en, this message translates to:
  /// **', as soon as possible'**
  String get bookFormMessageNow;

  /// No description provided for @bookFormMessageAt.
  ///
  /// In en, this message translates to:
  /// **', at {time}'**
  String bookFormMessageAt(String time);

  /// No description provided for @bookFormMessageSeat.
  ///
  /// In en, this message translates to:
  /// **', seating: {seat}'**
  String bookFormMessageSeat(String seat);

  /// No description provided for @bookFormMessageNote.
  ///
  /// In en, this message translates to:
  /// **'. Note: {note}'**
  String bookFormMessageNote(String note);

  /// No description provided for @bookFormSeatingLoading.
  ///
  /// In en, this message translates to:
  /// **'Checking which seating this venue has…'**
  String get bookFormSeatingLoading;

  /// No description provided for @bookFormSeatingOnly.
  ///
  /// In en, this message translates to:
  /// **'All tables here are {seat}.'**
  String bookFormSeatingOnly(String seat);

  /// No description provided for @bookFormSeatingNone.
  ///
  /// In en, this message translates to:
  /// **'Booki AI will pick the best free table here.'**
  String get bookFormSeatingNone;

  /// No description provided for @bookFormSeatingNoFit.
  ///
  /// In en, this message translates to:
  /// **'No single table here seats {count}, so Booki AI will find the closest fit.'**
  String bookFormSeatingNoFit(int count);

  /// No description provided for @bookingStatusPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Request sent'**
  String get bookingStatusPendingTitle;

  /// No description provided for @bookingStatusPendingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {venue} to confirm your table.'**
  String bookingStatusPendingSubtitle(String venue);

  /// No description provided for @bookingStatusPendingSubtitleGeneric.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the venue to confirm your table.'**
  String get bookingStatusPendingSubtitleGeneric;

  /// No description provided for @bookingStatusConfirmedTitle.
  ///
  /// In en, this message translates to:
  /// **'Table confirmed'**
  String get bookingStatusConfirmedTitle;

  /// No description provided for @bookingStatusConfirmedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{seat} is reserved for you.'**
  String bookingStatusConfirmedSubtitle(String seat);

  /// No description provided for @bookingStatusDeclinedTitle.
  ///
  /// In en, this message translates to:
  /// **'Request declined'**
  String get bookingStatusDeclinedTitle;

  /// No description provided for @bookingStatusDeclinedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The venue couldn\'t take this booking. Try another time or table.'**
  String get bookingStatusDeclinedSubtitle;

  /// No description provided for @bookingStatusCompletedTitle.
  ///
  /// In en, this message translates to:
  /// **'Visit completed'**
  String get bookingStatusCompletedTitle;

  /// No description provided for @bookingStatusCompletedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Thanks for dining with Booki.'**
  String get bookingStatusCompletedSubtitle;

  /// No description provided for @aiChatErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Sorry, something went wrong. Please try again.'**
  String get aiChatErrorMessage;

  /// No description provided for @aiChatQuotaCounter.
  ///
  /// In en, this message translates to:
  /// **'{used}/{limit} messages today'**
  String aiChatQuotaCounter(int used, int limit);

  /// No description provided for @aiChatQuotaReached.
  ///
  /// In en, this message translates to:
  /// **'You\'ve used all {limit} messages for today. You can send more after midnight. Booking a table from a venue card still works.'**
  String aiChatQuotaReached(int limit);

  /// No description provided for @aiChatQuotaReachedHint.
  ///
  /// In en, this message translates to:
  /// **'Daily limit reached'**
  String get aiChatQuotaReachedHint;

  /// No description provided for @aiChatLoadConversationFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this conversation.'**
  String get aiChatLoadConversationFailed;

  /// No description provided for @chatDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete the chat.'**
  String get chatDeleteFailed;

  /// No description provided for @chatsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your chats.'**
  String get chatsLoadFailed;

  /// No description provided for @previousChatsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous chats'**
  String get previousChatsTooltip;

  /// No description provided for @bookingsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your bookings.'**
  String get bookingsLoadFailed;

  /// No description provided for @bookingErrorNotLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'Log in to book a table.'**
  String get bookingErrorNotLoggedIn;

  /// No description provided for @bookingErrorSlotTaken.
  ///
  /// In en, this message translates to:
  /// **'That table is already booked around this time. Pick another time or table.'**
  String get bookingErrorSlotTaken;

  /// No description provided for @bookingErrorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many booking requests. Please wait a few minutes and try again.'**
  String get bookingErrorRateLimited;

  /// No description provided for @bookingErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send your booking request. Please try again.'**
  String get bookingErrorGeneric;

  /// No description provided for @seatMapFormText.
  ///
  /// In en, this message translates to:
  /// **'Tell Booki AI how many of you are coming and when, and it will find the right table. You can view the live seats from there too.'**
  String get seatMapFormText;

  /// No description provided for @copyConversationTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy conversation'**
  String get copyConversationTooltip;

  /// No description provided for @chatCopied.
  ///
  /// In en, this message translates to:
  /// **'Conversation copied'**
  String get chatCopied;

  /// No description provided for @chatSpeakerYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get chatSpeakerYou;

  /// No description provided for @authErrorAccountUsesGoogle.
  ///
  /// In en, this message translates to:
  /// **'This email is registered with Google. Use “Continue with Google” instead.'**
  String get authErrorAccountUsesGoogle;

  /// No description provided for @authErrorAccountUsesOtherProvider.
  ///
  /// In en, this message translates to:
  /// **'This email is registered with a different sign-in method.'**
  String get authErrorAccountUsesOtherProvider;

  /// No description provided for @authErrorAccountExists.
  ///
  /// In en, this message translates to:
  /// **'An account with this email already exists. Log in instead.'**
  String get authErrorAccountExists;

  /// No description provided for @authErrorGoogleNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in isn\'t available right now. Please use your email.'**
  String get authErrorGoogleNotConfigured;

  /// No description provided for @authErrorGoogleFailed.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in failed. Please try again.'**
  String get authErrorGoogleFailed;

  /// No description provided for @bookingErrorPhoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Add your mobile number to your profile before booking.'**
  String get bookingErrorPhoneRequired;

  /// No description provided for @bookingErrorVenueClosed.
  ///
  /// In en, this message translates to:
  /// **'This venue is closed today. Please choose another venue.'**
  String get bookingErrorVenueClosed;

  /// No description provided for @bookingErrorActiveLimit.
  ///
  /// In en, this message translates to:
  /// **'You already have 5 active bookings. Cancel one or wait until one is over before booking another.'**
  String get bookingErrorActiveLimit;

  /// No description provided for @bookingErrorOutsideHours.
  ///
  /// In en, this message translates to:
  /// **'This venue doesn\'t take bookings at that time. Please pick an earlier time.'**
  String get bookingErrorOutsideHours;

  /// No description provided for @bookingErrorVenueInactive.
  ///
  /// In en, this message translates to:
  /// **'This venue isn\'t taking bookings right now.'**
  String get bookingErrorVenueInactive;

  /// No description provided for @bookingErrorFoodOrder.
  ///
  /// In en, this message translates to:
  /// **'Your table request was sent, but the food order couldn\'t be saved. You can add it again from your booking.'**
  String get bookingErrorFoodOrder;

  /// No description provided for @bookingErrorDishesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'{dishes} is no longer available today and was removed from your order. Check your order and send the request again.'**
  String bookingErrorDishesUnavailable(String dishes);

  /// No description provided for @bookingErrorSomeDishesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Part of your order is no longer available today. Check your order and send the request again.'**
  String get bookingErrorSomeDishesUnavailable;

  /// No description provided for @dishUnavailableToday.
  ///
  /// In en, this message translates to:
  /// **'Unavailable today'**
  String get dishUnavailableToday;

  /// No description provided for @dishesRemovedFromCart.
  ///
  /// In en, this message translates to:
  /// **'{dishes} just became unavailable and was removed from your order'**
  String dishesRemovedFromCart(String dishes);

  /// No description provided for @completeProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'One last step'**
  String get completeProfileTitle;

  /// No description provided for @completeProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add your mobile number so venues can reach you about your bookings.'**
  String get completeProfileSubtitle;

  /// No description provided for @completeProfileContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get completeProfileContinue;

  /// No description provided for @completeProfileSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save your details. Please try again.'**
  String get completeProfileSaveFailed;

  /// No description provided for @loadErrorOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline'**
  String get loadErrorOfflineTitle;

  /// No description provided for @loadErrorOfflineBody.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to see this. Places you\'ve already opened still work offline.'**
  String get loadErrorOfflineBody;

  /// No description provided for @loadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this'**
  String get loadErrorTitle;

  /// No description provided for @loadErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Please try again.'**
  String get loadErrorBody;

  /// No description provided for @loadErrorRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get loadErrorRetry;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @categoryRestaurantsCafesTitle.
  ///
  /// In en, this message translates to:
  /// **'Restaurants & Cafes'**
  String get categoryRestaurantsCafesTitle;

  /// No description provided for @categoryRestaurantsCafesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Georgian cuisine, coffee, brunch & more'**
  String get categoryRestaurantsCafesSubtitle;

  /// No description provided for @cuisineAsian.
  ///
  /// In en, this message translates to:
  /// **'Asian'**
  String get cuisineAsian;

  /// No description provided for @cuisineBakeryDesserts.
  ///
  /// In en, this message translates to:
  /// **'Bakery & desserts'**
  String get cuisineBakeryDesserts;

  /// No description provided for @cuisineBbq.
  ///
  /// In en, this message translates to:
  /// **'BBQ'**
  String get cuisineBbq;

  /// No description provided for @cuisineBurgers.
  ///
  /// In en, this message translates to:
  /// **'Burgers'**
  String get cuisineBurgers;

  /// No description provided for @cuisineFastFood.
  ///
  /// In en, this message translates to:
  /// **'Fast food'**
  String get cuisineFastFood;

  /// No description provided for @cuisineFusion.
  ///
  /// In en, this message translates to:
  /// **'Fusion'**
  String get cuisineFusion;

  /// No description provided for @cuisineGeorgian.
  ///
  /// In en, this message translates to:
  /// **'Georgian'**
  String get cuisineGeorgian;

  /// No description provided for @cuisineItalian.
  ///
  /// In en, this message translates to:
  /// **'Italian'**
  String get cuisineItalian;

  /// No description provided for @cuisineMediterranean.
  ///
  /// In en, this message translates to:
  /// **'Mediterranean'**
  String get cuisineMediterranean;

  /// No description provided for @cuisinePizza.
  ///
  /// In en, this message translates to:
  /// **'Pizza'**
  String get cuisinePizza;

  /// No description provided for @cuisineSeafood.
  ///
  /// In en, this message translates to:
  /// **'Seafood'**
  String get cuisineSeafood;

  /// No description provided for @cuisineSushi.
  ///
  /// In en, this message translates to:
  /// **'Sushi'**
  String get cuisineSushi;

  /// No description provided for @cuisineVegan.
  ///
  /// In en, this message translates to:
  /// **'Vegan'**
  String get cuisineVegan;

  /// No description provided for @cuisinesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load cuisines'**
  String get cuisinesLoadFailed;

  /// No description provided for @openNowLabel.
  ///
  /// In en, this message translates to:
  /// **'Open now'**
  String get openNowLabel;

  /// No description provided for @closedLabel.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get closedLabel;

  /// No description provided for @opensTodayAt.
  ///
  /// In en, this message translates to:
  /// **'Opens today at {time}'**
  String opensTodayAt(String time);

  /// No description provided for @opensTomorrowAt.
  ///
  /// In en, this message translates to:
  /// **'Opens tomorrow at {time}'**
  String opensTomorrowAt(String time);

  /// No description provided for @opensOnDayAt.
  ///
  /// In en, this message translates to:
  /// **'Opens {day} at {time}'**
  String opensOnDayAt(String day, String time);

  /// No description provided for @weekdayOnSunday.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get weekdayOnSunday;

  /// No description provided for @weekdayOnMonday.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get weekdayOnMonday;

  /// No description provided for @weekdayOnTuesday.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get weekdayOnTuesday;

  /// No description provided for @weekdayOnWednesday.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get weekdayOnWednesday;

  /// No description provided for @weekdayOnThursday.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get weekdayOnThursday;

  /// No description provided for @weekdayOnFriday.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get weekdayOnFriday;

  /// No description provided for @weekdayOnSaturday.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get weekdayOnSaturday;

  /// No description provided for @ratingNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get ratingNew;

  /// No description provided for @ratingWithReviewCount.
  ///
  /// In en, this message translates to:
  /// **'{rating} ({count, plural, =1{1 review} other{{count} reviews}})'**
  String ratingWithReviewCount(String rating, int count);

  /// No description provided for @changeLanguageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Change language'**
  String get changeLanguageTooltip;

  /// No description provided for @fieldNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get fieldNotSet;

  /// No description provided for @fieldTooLong.
  ///
  /// In en, this message translates to:
  /// **'{field} must be {max} characters or fewer'**
  String fieldTooLong(String field, int max);

  /// No description provided for @fieldUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to update {field}'**
  String fieldUpdateFailed(String field);

  /// No description provided for @accountSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountSectionTitle;

  /// No description provided for @addFirstNameHint.
  ///
  /// In en, this message translates to:
  /// **'Add your first name'**
  String get addFirstNameHint;

  /// No description provided for @addLastNameHint.
  ///
  /// In en, this message translates to:
  /// **'Add your last name'**
  String get addLastNameHint;

  /// No description provided for @usernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get usernameLabel;

  /// No description provided for @chooseUsernameHint.
  ///
  /// In en, this message translates to:
  /// **'Choose a username'**
  String get chooseUsernameHint;

  /// No description provided for @usernameRules.
  ///
  /// In en, this message translates to:
  /// **'Use 3 to 32 letters, numbers or _'**
  String get usernameRules;

  /// No description provided for @usernameTaken.
  ///
  /// In en, this message translates to:
  /// **'That username is already taken'**
  String get usernameTaken;

  /// No description provided for @addPhoneNumberHint.
  ///
  /// In en, this message translates to:
  /// **'Add your phone number'**
  String get addPhoneNumberHint;

  /// No description provided for @addYourNameHint.
  ///
  /// In en, this message translates to:
  /// **'Add your name'**
  String get addYourNameHint;

  /// No description provided for @showMyNameAs.
  ///
  /// In en, this message translates to:
  /// **'Show my name as'**
  String get showMyNameAs;

  /// No description provided for @fullNameOption.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullNameOption;

  /// No description provided for @addUsernameFirst.
  ///
  /// In en, this message translates to:
  /// **'Add a username first'**
  String get addUsernameFirst;

  /// No description provided for @nameDisplayHint.
  ///
  /// In en, this message translates to:
  /// **'Venues see this when you book, and it appears on your reviews.'**
  String get nameDisplayHint;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountWarning.
  ///
  /// In en, this message translates to:
  /// **'This will permanently delete your account, including your profile and all reviews. This action cannot be undone.'**
  String get deleteAccountWarning;

  /// No description provided for @deleteAccountConfirmPhrase.
  ///
  /// In en, this message translates to:
  /// **'delete my account'**
  String get deleteAccountConfirmPhrase;

  /// No description provided for @deleteAccountTypeToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Type \"{phrase}\" to confirm.'**
  String deleteAccountTypeToConfirm(String phrase);

  /// No description provided for @genericErrorTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get genericErrorTryAgain;

  /// No description provided for @authErrorOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Please check your connection and try again.'**
  String get authErrorOffline;

  /// No description provided for @authErrorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Incorrect email or password.'**
  String get authErrorInvalidCredentials;

  /// No description provided for @authErrorEmailNotConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your email first. Check your inbox.'**
  String get authErrorEmailNotConfirmed;

  /// No description provided for @authErrorWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'This password is too weak. Choose a stronger one.'**
  String get authErrorWeakPassword;

  /// No description provided for @authErrorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please wait a moment and try again.'**
  String get authErrorRateLimited;

  /// No description provided for @authErrorCodeExpired.
  ///
  /// In en, this message translates to:
  /// **'This code is invalid or has expired. Request a new one.'**
  String get authErrorCodeExpired;

  /// No description provided for @authErrorSamePassword.
  ///
  /// In en, this message translates to:
  /// **'Your new password must be different from the old one.'**
  String get authErrorSamePassword;

  /// No description provided for @authErrorGoogleCancelled.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in was canceled.'**
  String get authErrorGoogleCancelled;

  /// No description provided for @reviewsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get reviewsTitle;

  /// No description provided for @writeReview.
  ///
  /// In en, this message translates to:
  /// **'Write a review'**
  String get writeReview;

  /// No description provided for @editYourReview.
  ///
  /// In en, this message translates to:
  /// **'Edit your review'**
  String get editYourReview;

  /// No description provided for @noReviewsBeFirst.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet. Be the first!'**
  String get noReviewsBeFirst;

  /// No description provided for @noReviewsYet.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet'**
  String get noReviewsYet;

  /// No description provided for @editAction.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editAction;

  /// No description provided for @readMore.
  ///
  /// In en, this message translates to:
  /// **'Read more'**
  String get readMore;

  /// No description provided for @showLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get showLess;

  /// No description provided for @deleteReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete review?'**
  String get deleteReviewTitle;

  /// No description provided for @deleteReviewMessage.
  ///
  /// In en, this message translates to:
  /// **'This will permanently remove your review. This cannot be undone.'**
  String get deleteReviewMessage;

  /// No description provided for @reviewDeleted.
  ///
  /// In en, this message translates to:
  /// **'Review deleted'**
  String get reviewDeleted;

  /// No description provided for @reviewDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete review'**
  String get reviewDeleteFailed;

  /// No description provided for @reviewRatingRequired.
  ///
  /// In en, this message translates to:
  /// **'Select a star rating to continue'**
  String get reviewRatingRequired;

  /// No description provided for @reviewUpdated.
  ///
  /// In en, this message translates to:
  /// **'Review updated'**
  String get reviewUpdated;

  /// No description provided for @reviewThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your review!'**
  String get reviewThanks;

  /// No description provided for @reviewSubmitFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to submit review'**
  String get reviewSubmitFailed;

  /// No description provided for @reviewCommentHint.
  ///
  /// In en, this message translates to:
  /// **'What did you like most?'**
  String get reviewCommentHint;

  /// No description provided for @postAnonymously.
  ///
  /// In en, this message translates to:
  /// **'Post anonymously'**
  String get postAnonymously;

  /// No description provided for @postAnonymouslyHint.
  ///
  /// In en, this message translates to:
  /// **'Your name won\'t be shown with this review'**
  String get postAnonymouslyHint;

  /// No description provided for @updateReview.
  ///
  /// In en, this message translates to:
  /// **'Update review'**
  String get updateReview;

  /// No description provided for @submitReview.
  ///
  /// In en, this message translates to:
  /// **'Submit review'**
  String get submitReview;

  /// No description provided for @tabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get tabOverview;

  /// No description provided for @tabMenu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get tabMenu;

  /// No description provided for @socialsTitle.
  ///
  /// In en, this message translates to:
  /// **'Socials'**
  String get socialsTitle;

  /// No description provided for @noMenuYet.
  ///
  /// In en, this message translates to:
  /// **'No menu yet'**
  String get noMenuYet;

  /// No description provided for @menuLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to load menu'**
  String get menuLoadFailed;

  /// No description provided for @highlightsTitle.
  ///
  /// In en, this message translates to:
  /// **'Highlights'**
  String get highlightsTitle;

  /// No description provided for @mediaExterior.
  ///
  /// In en, this message translates to:
  /// **'Exterior'**
  String get mediaExterior;

  /// No description provided for @mediaInterior.
  ///
  /// In en, this message translates to:
  /// **'Interior'**
  String get mediaInterior;

  /// No description provided for @locationTitle.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get locationTitle;

  /// No description provided for @dishCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get dishCategoryOther;

  /// No description provided for @prepMinutes.
  ///
  /// In en, this message translates to:
  /// **'~{minutes} min'**
  String prepMinutes(int minutes);

  /// No description provided for @websiteLabel.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get websiteLabel;

  /// No description provided for @mapCreditsLabel.
  ///
  /// In en, this message translates to:
  /// **'Map data credits'**
  String get mapCreditsLabel;

  /// No description provided for @viewDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get viewDetails;

  /// No description provided for @findingPlaces.
  ///
  /// In en, this message translates to:
  /// **'Finding places…'**
  String get findingPlaces;

  /// No description provided for @placesNearYou.
  ///
  /// In en, this message translates to:
  /// **'Places near you'**
  String get placesNearYou;

  /// No description provided for @placesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 place} other{{count} places}}'**
  String placesCount(int count);

  /// No description provided for @openFullMap.
  ///
  /// In en, this message translates to:
  /// **'Open full map'**
  String get openFullMap;

  /// No description provided for @myLocation.
  ///
  /// In en, this message translates to:
  /// **'My location'**
  String get myLocation;

  /// No description provided for @filtersTitle.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filtersTitle;

  /// No description provided for @resetFilters.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetFilters;

  /// No description provided for @sortByLabel.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortByLabel;

  /// No description provided for @sortRecommended.
  ///
  /// In en, this message translates to:
  /// **'Recommended'**
  String get sortRecommended;

  /// No description provided for @sortHighestRated.
  ///
  /// In en, this message translates to:
  /// **'Highest rated'**
  String get sortHighestRated;

  /// No description provided for @sortPriceLowToHigh.
  ///
  /// In en, this message translates to:
  /// **'Price: low to high'**
  String get sortPriceLowToHigh;

  /// No description provided for @sortPriceHighToLow.
  ///
  /// In en, this message translates to:
  /// **'Price: high to low'**
  String get sortPriceHighToLow;

  /// No description provided for @pricePerPerson.
  ///
  /// In en, this message translates to:
  /// **'Price per person'**
  String get pricePerPerson;

  /// Price filter option: venues whose cost per person is at most this many GEL.
  ///
  /// In en, this message translates to:
  /// **'Under {amount} GEL'**
  String priceUnderGel(int amount);

  /// No description provided for @cuisineAndDistrict.
  ///
  /// In en, this message translates to:
  /// **'Cuisine & district'**
  String get cuisineAndDistrict;

  /// No description provided for @filterCuisine.
  ///
  /// In en, this message translates to:
  /// **'Cuisine'**
  String get filterCuisine;

  /// No description provided for @filterDistrict.
  ///
  /// In en, this message translates to:
  /// **'District'**
  String get filterDistrict;

  /// No description provided for @showResults.
  ///
  /// In en, this message translates to:
  /// **'Show results'**
  String get showResults;

  /// No description provided for @hourlyRateRange.
  ///
  /// In en, this message translates to:
  /// **'Hourly rate: {min} to {max}'**
  String hourlyRateRange(String min, String max);

  /// No description provided for @noVenuesYet.
  ///
  /// In en, this message translates to:
  /// **'No venues yet'**
  String get noVenuesYet;

  /// No description provided for @notifRemindersChannelName.
  ///
  /// In en, this message translates to:
  /// **'Booking reminders'**
  String get notifRemindersChannelName;

  /// No description provided for @notifRemindersChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'An hour before a booking, asks if you are still coming'**
  String get notifRemindersChannelDescription;

  /// No description provided for @notifUpdatesChannelName.
  ///
  /// In en, this message translates to:
  /// **'Booking updates'**
  String get notifUpdatesChannelName;

  /// No description provided for @notifUpdatesChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'When a booking request is confirmed or declined'**
  String get notifUpdatesChannelDescription;

  /// No description provided for @emailConfirmedWelcome.
  ///
  /// In en, this message translates to:
  /// **'Email confirmed! Welcome to Booki.'**
  String get emailConfirmedWelcome;

  /// No description provided for @emailConfirmedLogIn.
  ///
  /// In en, this message translates to:
  /// **'Email confirmed. Log in to continue.'**
  String get emailConfirmedLogIn;

  /// No description provided for @emailLinkExpired.
  ///
  /// In en, this message translates to:
  /// **'This confirmation link has expired or was already used. Try logging in.'**
  String get emailLinkExpired;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ka'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ka':
      return AppLocalizationsKa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
