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
  String get loginSubtitle =>
      'დაჯავშენით მაგიდები საუკეთესო რესტორნებში — BookiAI ზრუნავს ყველა დეტალზე.';

  @override
  String get signUpSubtitle =>
      'მხოლოდ ელფოსტა და პაროლი — მეტი არაფერია საჭირო.';

  @override
  String get orContinueWith => 'ან გააგრძელეთ';

  @override
  String get orDivider => 'ან';

  @override
  String get rememberMe => 'დამიმახსოვრე';

  @override
  String get continueWithGoogle => 'გაგრძელება Google-ით';

  @override
  String get continueWithFacebook => 'გაგრძელება Facebook-ით';

  @override
  String get interestsTitle => 'რისი ჭამა გიყვართ?';

  @override
  String get interestsSubtitle =>
      'აირჩიეთ რამდენიმე და მოგირგებთ მთავარ გვერდსა და BookiAI-ის რჩევებს. ეს ყოველთვის შეგიძლიათ შეცვალოთ.';

  @override
  String get interestsSkip => 'ახლა არა';

  @override
  String get interestsContinue => 'გაგრძელება';

  @override
  String get interestsSave => 'შენახვა';

  @override
  String interestsSelectedCount(int count) {
    return 'არჩეულია $count';
  }

  @override
  String get changeInterests => 'გემოვნების შეცვლა';

  @override
  String get homeForYouTitle => 'თქვენთვის';

  @override
  String get homeTryNewTitle => 'სცადეთ რაღაც ახალი';

  @override
  String get homeTryNewSubtitle =>
      'ცოტა განსხვავებული თქვენი ჩვეული არჩევანისგან — ღირს სცადოთ.';

  @override
  String get homePickInterestsPrompt => 'გვითხარით რა გიყვართ';

  @override
  String get homePickInterestsSubtitle =>
      'აირჩიეთ რამდენიმე სამზარეულო, რომ მოგარგოთ აქაური შემოთავაზებები.';

  @override
  String get addToFavorites => 'შენახვა';

  @override
  String get removeFromFavorites => 'საყვარლებიდან წაშლა';

  @override
  String get favoritesTitle => 'საყვარლები';

  @override
  String get favoritesEmptyTitle => 'ჯერ არაფერია შენახული';

  @override
  String get favoritesEmptyMessage =>
      'შეინახეთ თქვენთვის სასურველი ადგილები და აქ გამოჩნდება.';

  @override
  String get favoritesCardClosedLabel => 'ამჟამად დახურულია';

  @override
  String get bookingsPageTitle => 'ჯავშნები';

  @override
  String get currentBookingsSectionTitle => 'ამჟამად დაჯავშნილი';

  @override
  String get noCurrentBookingMessage => 'ამჟამად აქტიური ჯავშანი არ გაქვთ.';

  @override
  String get pastBookingsSectionTitle => 'წინა ჯავშნები';

  @override
  String get noPastBookingsMessage => 'თქვენი წინა ჯავშნები აქ გამოჩნდება.';

  @override
  String get email => 'ელფოსტა';

  @override
  String get password => 'პაროლი';

  @override
  String get logIn => 'შესვლა';

  @override
  String get sessionExpiredMessage =>
      'თქვენი სესია ამოიწურა, სცადეთ ხელახლა შესვლა';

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
  String get firstName => 'სახელი';

  @override
  String get lastName => 'გვარი';

  @override
  String get firstNameRequired => 'სახელი სავალდებულოა';

  @override
  String get lastNameRequired => 'გვარი სავალდებულოა';

  @override
  String get phoneNumber => 'მობილურის ნომერი';

  @override
  String get phoneHint => '5XX XXX XXX';

  @override
  String get phoneRequired => 'მობილურის ნომერი სავალდებულოა';

  @override
  String get phoneInvalid => 'შეიყვანე სწორი მობილურის ნომერი';

  @override
  String get authPromptCreateAccount => 'ანგარიშის შექმნა';

  @override
  String get authPromptNotNow => 'ახლა არა';

  @override
  String get authPromptBookTitle => 'შედი მაგიდის დასაჯავშნად';

  @override
  String get authPromptBookBody =>
      'შექმენი უფასო ანგარიში, რომ დაჯავშნო მაგიდები, წინასწარ შეუკვეთო კერძები და მიიღო შეხსენება წასვლამდე.';

  @override
  String get authPromptAiTitle => 'შედი Booki AI-სთან სასაუბროდ';

  @override
  String get authPromptAiBody =>
      'Booki AI იმახსოვრებს შენს საუბრებს და შეუძლია შენთვის ნაპოვნი მაგიდის დაჯავშნა.';

  @override
  String get authPromptFavoriteTitle => 'შეინახე საყვარელი ადგილები';

  @override
  String get authPromptFavoriteBody =>
      'შექმენი ანგარიში, რომ რჩეული რესტორნები ერთ ადგილას გქონდეს, ნებისმიერ მოწყობილობაზე.';

  @override
  String get authPromptReviewTitle => 'შედი შეფასების დასაწერად';

  @override
  String get authPromptReviewBody =>
      'გაუზიარე შენი გამოცდილება, რომ სხვა სტუმრებმა იცოდნენ, რას უნდა ელოდონ.';

  @override
  String get authPromptInterestsTitle =>
      'მოარგე რეკომენდაციები შენს გემოვნებას';

  @override
  String get authPromptInterestsBody =>
      'გვითხარი, რა გიყვარს, და ასეთ ადგილებს პირველ რიგში გაჩვენებთ.';

  @override
  String get authPromptBookingsTitle => 'შენი ჯავშნები აქ იქნება';

  @override
  String get authPromptBookingsBody =>
      'შედი, რომ ნახო მომავალი ჯავშნები, მიიღო შეხსენებები და მართო ცვლილებები.';

  @override
  String get authPromptFavoritesTabTitle => 'შენი რჩეულები აქ იქნება';

  @override
  String get authPromptFavoritesTabBody =>
      'შედი, რომ შეინახო რესტორნები და ერთი შეხებით იპოვო ისინი.';

  @override
  String get authPromptAccountTitle => 'შენი Booki ანგარიში';

  @override
  String get authPromptAccountBody =>
      'შედი, რომ მართო პროფილი, სახელი და ტელეფონის ნომერი.';

  @override
  String get homeGuestTitle => 'მოგესალმებით Booki-ში';

  @override
  String get homeGuestBody =>
      'შედი, რომ დაჯავშნო მაგიდები, შეინახო რჩეულები და ესაუბრო Booki AI-ს.';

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
      'გამარჯობა! მე ვარ Booki-ს ასისტენტი. მითხარით რას ეძებთ — სამზარეულოს ტიპი, ბიუჯეტი, კომპანიის ზომა, უბანი — და მოგიძებნით საუკეთესო ადგილებს, ასევე დაგეხმარებით მაგიდის დაჯავშნაშიც, პირდაპირ აქვე ჩატში.';

  @override
  String get aiInputHint => 'მისწერეთ Booki AI-ს';

  @override
  String get aiHomeInputPlaceholder =>
      'მისწერე Booki AI-ს ნებისმიერი კითხვა...';

  @override
  String get aiHomeTip => 'დააჭირე საუბრის დასაწყებად';

  @override
  String get aiChatLauncherPrompt =>
      'დახმარება გჭირდება? თუ გაიჭედე, ჰკითხე Booki AI-ს.';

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
  String get chatHistoryTitle => 'საუბრები';

  @override
  String get newChat => 'ახალი საუბარი';

  @override
  String get noChatsYet => 'წინა საუბრები არ არის';

  @override
  String get noChatsYetHint =>
      'დაიწყეთ საუბარი Booki AI-სთან და ის აქ გამოჩნდება.';

  @override
  String get chatTimeJustNow => 'ახლახანს';

  @override
  String chatTimeMinutesAgo(int minutes) {
    return '$minutes წთ წინ';
  }

  @override
  String chatTimeHoursAgo(int hours) {
    return '$hours სთ წინ';
  }

  @override
  String chatTimeDaysAgo(int days) {
    return '$days დღის წინ';
  }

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
  String get chatHelpIntro =>
      'უბრალოდ მითხარით რას ეძებთ — სამზარეულოს ტიპი, ბიუჯეტი, რამდენი ხართ, ან რომელ უბანში ხართ.';

  @override
  String get chatHelpExamplesLabel => 'სცადეთ ერთ-ერთი მათგანი';

  @override
  String get chatHelpExample1 => 'საუკეთესო ბურგერები 3 კაცისთვის ახლოს';

  @override
  String get chatHelpExample2 => 'საუკეთესო სუშის ადგილი ვაკეში';

  @override
  String get chatHelpExample3 => 'რომანტიული ვახშამი პარტნიორთან ერთად';

  @override
  String get chatHelpOutro =>
      'დააჭირეთ ნებისმიერ შემოთავაზებულ ადგილს დეტალების სანახავად, მარშრუტის ასაღებად ან იმის გასაგებად, რამდენად შორს არის თქვენგან.';

  @override
  String get gotIt => 'გასაგებია';

  @override
  String get directionsDialogTitle => 'მარშრუტი';

  @override
  String get directionsDialogSubtitle => 'აირჩიეთ რუკების აპლიკაცია';

  @override
  String get googleMapsLabel => 'Google Maps';

  @override
  String get appleMapsLabel => 'Apple Maps';

  @override
  String directionsLaunchError(String error) {
    return 'ნავიგაციის გახსნა ვერ მოხერხდა: $error';
  }

  @override
  String get venueSearchHint => 'მოძებნეთ ადგილები ან კერძები...';

  @override
  String get venueEmptyResults => 'ფილტრებს ვერცერთი ადგილი ვერ ერგება';

  @override
  String venueLoadError(String error) {
    return 'ადგილების ჩატვირთვა ვერ მოხერხდა: $error';
  }

  @override
  String get quickFilterTopRated => 'საუკეთესო შეფასების';

  @override
  String get menuSearchHint => 'მოძებნეთ მენიუში...';

  @override
  String get menuSearchEmpty => 'კერძები ვერ მოიძებნა';

  @override
  String venueCardMoreDishes(int count) {
    return '+$count სხვა';
  }

  @override
  String get bookATable => 'მაგიდის დაჯავშნა';

  @override
  String get seeFullDetails => 'სრული დეტალები';

  @override
  String bookingScreenTitle(String venueTitle) {
    return 'მაგიდის დაჯავშნა · $venueTitle';
  }

  @override
  String get noBookableSeatsYet => 'ჯერ არ არის ჯავშნადი ადგილები';

  @override
  String get filterBySeatingLabel => 'გაფილტრეთ ადგილის ტიპით';

  @override
  String get seatFilterAllOption => 'ყველა';

  @override
  String get noSeatsMatchFilterMessage => 'ამ ფილტრით ადგილი ვერ მოიძებნა';

  @override
  String failedToLoadSeats(String error) {
    return 'ადგილების ჩატვირთვა ვერ მოხერხდა: $error';
  }

  @override
  String floorLabel(String floor) {
    return 'სართული $floor';
  }

  @override
  String get otherFloorLabel => 'სხვა';

  @override
  String get outdoorLabel => 'გარეთ';

  @override
  String get seatTypeIndoor => 'შიდა';

  @override
  String get seatTypeWindow => 'ფანჯარასთან';

  @override
  String get seatTypeTv => 'ტელევიზორთან';

  @override
  String get seatTypePrivateRoom => 'პირადი ოთახი';

  @override
  String get seatTypeBarCounter => 'ბარის დახლი';

  @override
  String get seatStatusFree => 'თავისუფალი';

  @override
  String get seatStatusBooked => 'დაჯავშნილი';

  @override
  String get seatStatusOccupied => 'დაკავებული';

  @override
  String get seatStatusBlocked => 'დაბლოკილი';

  @override
  String get seatDefaultName => 'ადგილი';

  @override
  String seatCapacityRange(int min, int max) {
    return '$min-$max ადგილი';
  }

  @override
  String seatUnavailableMessage(String status) {
    return 'ეს ადგილი ამჟამად „$status“-ია და მისი დაჯავშნა ვერ მოხერხდება.';
  }

  @override
  String get seatReservedTimesTitle => 'ეს ადგილი დაჯავშნილია შემდეგ დროებზე';

  @override
  String get seatMaybeStillBookableHint =>
      'ამ ადგილს შეიძლება დღეს ჯერ კიდევ ჰქონდეს თავისუფალი დრო — შეამოწმეთ';

  @override
  String get partySizeLabel => 'კომპანიის ზომა';

  @override
  String get whenLabel => 'დრო';

  @override
  String get nowLabel => 'ახლა';

  @override
  String get pickATimeLabel => 'დროის არჩევა';

  @override
  String todayAt(String time) {
    return 'დღეს $time';
  }

  @override
  String bookingWindowCaption(String time) {
    return 'მხოლოდ დღეს — ჯავშანი შესაძლებელია $time-მდე';
  }

  @override
  String get bookingClosedTodayTitle => 'დღეს ჯავშანი დახურულია';

  @override
  String bookingClosedAllDaySubtitle(String venueTitle) {
    return '$venueTitle დღეს ჯავშნებს არ იღებს.';
  }

  @override
  String bookingClosedTooCloseSubtitle(String venueTitle, String closeTime) {
    return '$venueTitle დღეს იხურება $closeTime-ზე — ჯავშანი წყდება დახურვამდე 1 საათით ადრე.';
  }

  @override
  String get requestThisSeatButton => 'ამ ადგილის მოთხოვნა';

  @override
  String get addFoodToBookingLabel => 'გსურთ კვების დამატება ჯავშანზე?';

  @override
  String get addDishesFromMenuButton => 'მენიუდან კერძების დამატება';

  @override
  String foodOrderSummaryLabel(int count, String total) {
    return 'დამატებულია $count · $total GEL';
  }

  @override
  String get editFoodOrderButton => 'რედაქტირება';

  @override
  String orderedDishesSummary(int count, String total) {
    return 'შეკვეთილია: $count · $total GEL';
  }

  @override
  String get addToOrderButton => 'შეკვეთაში დამატება';

  @override
  String get yourOrderTitle => 'თქვენი შეკვეთა';

  @override
  String get cartEmptyMessage =>
      'ჯერ არაფერია დამატებული — მენიუში კერძზე დააჭირეთ + ნიშანს, რომ აქ დაამატოთ.';

  @override
  String get orderTotalLabel => 'სულ';

  @override
  String get cartDoneButton => 'დასრულდა';

  @override
  String dishPriceEachLabel(String price) {
    return '$price GEL თითო';
  }

  @override
  String foodOrderCountLabel(int count) {
    return 'დამატებულია $count';
  }

  @override
  String viewOrderButton(String total) {
    return '$total GEL · შეკვეთის ნახვა';
  }

  @override
  String get reviewBookingTitle => 'გადაამოწმეთ თქვენი ჯავშანი';

  @override
  String get reviewBookingWhereLabel => 'სად';

  @override
  String get reviewFoodOrderLabel => 'კვების შეკვეთა';

  @override
  String get reviewNoFoodAddedMessage =>
      'საკვები არ არის დამატებული — მხოლოდ მაგიდა';

  @override
  String get reviewBackButton => 'უკან';

  @override
  String get confirmBookingButton => 'ჯავშნის დადასტურება';

  @override
  String get aiSeatSuggestionLabel => 'შემოთავაზებული მაგიდა';

  @override
  String get aiSeatSuggestionButton => 'გადახედვა და დაჯავშნა';

  @override
  String get browseAllSeatsButton => 'ადგილის თავად არჩევა';

  @override
  String get seatPhotosTitle => 'ფოტოები';

  @override
  String viewSeatPhotosButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ფოტოს ნახვა',
      one: 'ფოტოს ნახვა',
    );
    return '$_temp0';
  }

  @override
  String get bookingRequestPlaceholderText =>
      'თქვენი ჯავშნის მოთხოვნა გამოჩნდება ჯავშნების განყოფილებაში.';

  @override
  String get visitBookingsButton => 'ნახვა';

  @override
  String seatMapLinkText(String venue) {
    return 'ნახეთ $venue-ის ყველა მაგიდა და თავად აირჩიეთ დრო.';
  }

  @override
  String get openSeatMapButton => 'მაგიდების რუკა';

  @override
  String bookingConfirmedMessage(String seat) {
    return 'დადასტურდა! $seat დაჯავშნილია.';
  }

  @override
  String get bookingDeclinedMessage =>
      'უარყოფილია — დაწესებულებამ ვერ დააკმაყოფილა ეს მოთხოვნა.';

  @override
  String get bookingDeniedDialogTitle => 'ჯავშნის მოთხოვნა უარყოფილია';

  @override
  String get bookingDeniedGenericMessage =>
      'თქვენი ჯავშნის მოთხოვნა უარყოფილია.';

  @override
  String bookingDeniedFoodUnavailableMessage(String dishes) {
    return 'თქვენი მოთხოვნა უარყოფილია, რადგან $dishes არ იყო ხელმისაწვდომი.';
  }

  @override
  String get bookingDeniedSeatConflictMessage => 'ეს ადგილი უკვე დაჯავშნილია.';

  @override
  String get tryAnotherOptionButton => 'სცადეთ სხვა ვარიანტი';

  @override
  String get okButton => 'კარგი';

  @override
  String seatPendingLabel(String time) {
    return 'ჯავშნდება — $time';
  }

  @override
  String get seatPendingNotice =>
      'ვიღაცამ უკვე მოითხოვა ეს ადგილი დაახლოებით ამ დროისთვის — შეგიძლიათ სხვა დრო აირჩიოთ.';

  @override
  String get seatReservedSlotLabel => 'დაკავებულია';

  @override
  String get seatSlotUnavailableMessage =>
      'ეს დრო არ არის ხელმისაწვდომი ამ ადგილისთვის — აირჩიეთ სხვა.';

  @override
  String get noAvailableTimesTodayMessage =>
      'ამ ადგილისთვის დღეს თავისუფალი დრო აღარ არის.';

  @override
  String bookingCompletedMessage(String seat) {
    return '$seat დასრულებულია.';
  }

  @override
  String get bookingPendingMessage =>
      'მოთხოვნა გაგზავნილია — ველოდებით დაწესებულების პასუხს...';

  @override
  String get yourBookingTitle => 'თქვენ დაჯავშნეთ ეს ადგილი';

  @override
  String yourBookingSubtitle(int partySize, String time, String status) {
    return '$partySize კაცი · $time · $status';
  }

  @override
  String get bookingStatusConfirmed => 'დადასტურებული';

  @override
  String get bookingStatusDeclined => 'უარყოფილი';

  @override
  String get bookingStatusCompleted => 'დასრულებული';

  @override
  String get bookingStatusPending => 'მოლოდინში';

  @override
  String get bookingStatusExpired => 'ვადაგასული';

  @override
  String get yourBookingsSectionTitle => 'თქვენი ჯავშნები';

  @override
  String get noBookingsYetMessage => 'ჯერ არაფერი დაგიჯავშნიათ';

  @override
  String get reservedByYouLabel => 'დაჯავშნილია თქვენ მიერ';

  @override
  String get cancelBookingRequestTitle => 'გავაუქმო ეს ჯავშნის მოთხოვნა?';

  @override
  String get removeBookingTitle => 'წავშალო ეს ჯავშანი?';

  @override
  String get cancelBookingRequestMessage =>
      'ვენიუს ჯერ არ უპასუხია — შეგიძლიათ გააუქმოთ მოთხოვნა.';

  @override
  String get removeBookingMessage =>
      'ეს უბრალოდ წაშლის მას თქვენი სიიდან — ის უკვე დასრულებულია.';

  @override
  String get keepItButton => 'დატოვება';

  @override
  String get cancelRequestButton => 'მოთხოვნის გაუქმება';

  @override
  String get removeButton => 'წაშლა';

  @override
  String get clearAllButton => 'ყველას წაშლა';

  @override
  String get clearAllBookingsTitle => 'წავშალო ყველა წინა ჯავშანი?';

  @override
  String get clearAllBookingsMessage =>
      'ეს წაშლის ყველა წინა ჯავშანს თქვენი სიიდან — ეს ქმედება შეუქცევადია.';

  @override
  String bookingCardSubtitle(String seatName, int partySize) {
    return '$seatName · $partySize კაცი';
  }

  @override
  String feedbackSheetTitle(String venueTitle) {
    return 'როგორი იყო თქვენი ვიზიტი · $venueTitle';
  }

  @override
  String get feedbackVenueRatingLabel => 'შეაფასეთ ობიექტი';

  @override
  String get feedbackAiRatingLabel => 'რამდენად კარგი იყო AI-ს რჩევა?';

  @override
  String get feedbackAiRatingHint =>
      '1 = არ დამეხმარა · 10 = იდეალურად მომარგო';

  @override
  String get feedbackNotesHint => 'დამატებითი კომენტარი? (არასავალდებულო)';

  @override
  String get feedbackSkipButton => 'გამოტოვება';

  @override
  String get feedbackSubmitButton => 'გაგზავნა';

  @override
  String get feedbackThankYouMessage => 'მადლობა შეფასებისთვის!';

  @override
  String get feedbackRatingRequiredMessage => 'გთხოვთ ჯერ შეაფასოთ ობიექტი';

  @override
  String get feedbackSubmitFailedMessage =>
      'შეფასების გაგზავნა ვერ მოხერხდა — სცადეთ თავიდან';

  @override
  String get cancelBookingFailedMessage =>
      'ჯავშნის გაუქმება ვერ მოხერხდა — სცადეთ თავიდან';

  @override
  String get randomizerHomeTitle => 'სცადე იღბალი';

  @override
  String get randomizerHomeSubtitle => 'სთხოვე Booki AI-ს გაგაკვირვოს';

  @override
  String get randomizerTooltip => 'გამაკვირვე';

  @override
  String get directionsTooltip => 'მარშრუტი';

  @override
  String get bookButtonLabel => 'დაჯავშნა';

  @override
  String get randomizerSheetTitle => 'რანდომაიზერი';

  @override
  String get randomizerSheetSubtitle =>
      'Booki AI ირჩევს — უთხარი რა გუნებაზე ხარ';

  @override
  String get randomizerHelpVenue =>
      'Booki AI აგირჩევთ რესტორანს და გეტყვით, რა მიირთვათ იქ. დააზუსტეთ სამზარეულო და მდებარეობა, ან დატოვეთ „რაღაც განსხვავებული“ ახალი ადგილის აღმოსაჩენად.';

  @override
  String get randomizerHelpFood =>
      'უკვე იცით, სად მიდიხართ? აირჩიეთ ობიექტი და Booki AI გეტყვით, რა შეუკვეთოთ.';

  @override
  String get randomizerHowItWorks => 'როგორ მუშაობს';

  @override
  String get randomizerModeVenue => 'ობიექტი';

  @override
  String get randomizerModeFood => 'საკვები';

  @override
  String get randomizerCuisineSectionLabel => 'სამზარეულო';

  @override
  String get randomizerCuisineMyInterests => 'ჩემი ინტერესები';

  @override
  String get randomizerCuisineOther => 'რაღაც განსხვავებული';

  @override
  String get randomizerCuisineSelect => 'სამზარეულოს არჩევა';

  @override
  String get randomizerNoInterestsHint =>
      'ჯერ არცერთი სამზარეულოს ინტერესი არ გაქვთ არჩეული, ამიტომ შეირჩევა ნებისმიერი.';

  @override
  String get randomizerDistrictLabel => 'ლოკაცია';

  @override
  String get randomizerAnyDistrict => 'ნებისმიერი';

  @override
  String get randomizerSearchHint => 'მოძებნეთ ობიექტის სახელით...';

  @override
  String get randomizerSearchEmptyMessage => 'ობიექტი ვერ მოიძებნა';

  @override
  String get randomizerChangeVenueButton => 'შეცვლა';

  @override
  String get randomizerFoodPickVenueHint =>
      'მოძებნეთ ის ობიექტი, სადაც მიდიხართ';

  @override
  String get randomizerRandomizeButton => 'გამაკვირვე';

  @override
  String get randomizerPromptVenueBase => 'გამაკვირვე კარგი რესტორნით';

  @override
  String get randomizerPromptCuisineInterests =>
      'რომელიც ჩემს ჩვეულ გემოვნებას ემთხვევა';

  @override
  String get randomizerPromptCuisineOther =>
      'რაც სრულიად განსხვავებულია ჩემი ჩვეული არჩევანისგან';

  @override
  String randomizerPromptCuisineSelected(String cuisines) {
    return '$cuisines სამზარეულოთი';
  }

  @override
  String randomizerPromptDistricts(String districts) {
    return '$districts-ში';
  }

  @override
  String get randomizerPromptJoinOr => 'ან';

  @override
  String get randomizerPromptVenueFoodSuffix =>
      'და მითხარი რა შემიძლია იქ ვჭამო!';

  @override
  String randomizerPromptFoodAtVenue(String venueTitle) {
    return 'მივდივარ $venueTitle-ში — გამაკვირვე რამე კარგი საჭმლით იქ!';
  }

  @override
  String get onboardingWelcomeTitle => 'კეთილი იყოს თქვენი მობრძანება Booki-ში';

  @override
  String get onboardingWelcomeSubtitle => 'შენი მაგიდა — წამებში ნაპოვნი.';

  @override
  String get onboardingAboutTitle => 'საუკეთესო საკვები, მარტივად ნაპოვნი';

  @override
  String get onboardingAboutSubtitle =>
      'Booki აერთიანებს რესტორნებს, კაფეებს და შენს პირად AI კონსიერჟს ერთ სივრცეში — რომ კარგი ადგილის პოვნა არასდროს იყოს რთული.';

  @override
  String get onboardingSearchTitle => 'უბრალოდ უთხარი Booki AI-ს';

  @override
  String get onboardingSearchSubtitle =>
      'სამზარეულო, ბიუჯეტი, გუნება თუ კომპანია — უთხარი რა გინდა და Booki AI შენთვის შესაფერის ადგილებს იპოვის.';

  @override
  String get onboardingCatalogTitle => 'დაათვალიერე და დაჯავშენი წამებში';

  @override
  String get onboardingCatalogSubtitle =>
      'დაათვალიერე ყველა ობიექტი და თავად აირჩიე მაგიდა — ან უბრალოდ უთხარი Booki AI-ს რომ გინდა მაგიდის დაჯავშნა და ის ჩატშივე დაგიჯავშნის. ზარების და ლოდინის გარეშე.';

  @override
  String get onboardingGetStartedTitle => 'მზად ხარ დასაწყებად';

  @override
  String get onboardingGetStartedSubtitle =>
      'შექმენი ანგარიში და დაიწყე შენი ქალაქის საუკეთესო ადგილების აღმოჩენა.';

  @override
  String get onboardingSkip => 'გამოტოვება';

  @override
  String get onboardingNext => 'შემდეგი';

  @override
  String get onboardingGetStarted => 'დაწყება';

  @override
  String get replayOnboarding => 'მისალმების ტურის თავიდან ნახვა';

  @override
  String get offersTitle => 'შეთავაზებები';

  @override
  String get offersSearchHint => 'მოძებნეთ რესტორნები...';

  @override
  String get offersEmptyResults =>
      'თქვენს ძიებას ვერცერთი შეთავაზება ვერ ერგება';

  @override
  String offersLoadError(String error) {
    return 'შეთავაზებების ჩატვირთვა ვერ მოხერხდა: $error';
  }

  @override
  String get offersFilterNearMe => 'ჩემთან ახლოს';

  @override
  String get offersFilterEndingSoon => 'მალე სრულდება';

  @override
  String get offersFilterNew => 'ახალი';

  @override
  String get offersFilterTopRated => 'საუკეთესო შეფასების';

  @override
  String get offersEndsToday => 'სრულდება დღეს';

  @override
  String get offersEndsTomorrow => 'სრულდება ხვალ';

  @override
  String offersDaysLeft(int count) {
    return 'დარჩენილია $count დღე';
  }

  @override
  String get offersNewBadge => 'ახალი';

  @override
  String offersDistanceMeters(int meters) {
    return '$meters მ დაშორებით';
  }

  @override
  String offersDistanceKm(String km) {
    return '$km კმ დაშორებით';
  }

  @override
  String get offersLocationUnavailable =>
      'თქვენი ლოკაციის დადგენა ვერ მოხერხდა — შეამოწმეთ ლოკაციის ნებართვები და სცადეთ თავიდან';

  @override
  String get offersSeeDetails => 'დეტალების ნახვა';

  @override
  String get offersHideDetails => 'დეტალების დამალვა';

  @override
  String get offersStartsLabel => 'იწყება';

  @override
  String get offersEndsLabel => 'სრულდება';

  @override
  String get offersCategoryButtonRestaurant => 'რესტორანი';

  @override
  String get offersCategoryButtonCafe => 'კაფე';

  @override
  String get offersCategoryButtonBar => 'ბარი';

  @override
  String get offersCategoryButtonFastFood => 'სწრაფი კვება';

  @override
  String get offersCategoryButtonBakery => 'საცხობი';

  @override
  String get offersCategoryButtonGamingHub => 'გეიმინგ ჰაბი';

  @override
  String reminderNotificationTitle(String venue) {
    return 'ისევ აპირებთ მოსვლას? · $venue';
  }

  @override
  String reminderNotificationBody(String seat, String time) {
    return '$seat თქვენთვის დაჯავშნილია $time-ზე. შეეხეთ, რომ აცნობოთ მოსვლის შესახებ, ან გააუქმეთ, თუ გეგმები შეიცვალა.';
  }

  @override
  String arrivalPromptTitle(String time) {
    return 'ისევ მოდიხართ $time-ზე?';
  }

  @override
  String arrivalPromptBody(String venue) {
    return 'აცნობეთ $venue-ს, რომ გზაში ხართ — ან გაათავისუფლეთ მაგიდა, თუ გეგმები შეიცვალა.';
  }

  @override
  String get arrivalComingButton => 'მოვდივარ';

  @override
  String get arrivalCancelButton => 'ჯავშნის გაუქმება';

  @override
  String get arrivalConfirmedLabel => 'თქვენ დაადასტურეთ მოსვლა';

  @override
  String get arrivalCancelConfirmTitle => 'გავაუქმოთ ჯავშანი?';

  @override
  String get arrivalCancelConfirmMessage =>
      'მაგიდა გათავისუფლდება სხვა სტუმრებისთვის. ამის შემდეგ აღდგენა შეუძლებელია.';

  @override
  String get arrivalAnswerFailedMessage =>
      'პასუხის გაგზავნა ვერ მოხერხდა. შეამოწმეთ ინტერნეტი და სცადეთ თავიდან.';

  @override
  String get bookingTimeLabel => 'დრო';

  @override
  String get bookingGuestsLabel => 'სტუმრები';

  @override
  String get bookingFoodLabel => 'საკვები';

  @override
  String get todayLabel => 'დღეს';

  @override
  String get noFoodOrderedLabel => 'ჯერ არ არის';

  @override
  String dishCount(int count) {
    return '$count კერძი';
  }

  @override
  String priceGel(String amount) {
    return '$amount ₾';
  }

  @override
  String moreOrderItems(int count) {
    return '+$count სხვა';
  }

  @override
  String get liveSeatingButton => 'ადგილები ახლა';

  @override
  String get venuePageButton => 'დაწესებულების გვერდი';

  @override
  String get noFoodOrderedMessage => 'ამ ჯავშნისთვის საკვები არ შეგიკვეთავთ.';

  @override
  String get aiRatingQuestion => 'როგორ მუშაობს Booki AI?';

  @override
  String get aiRatingBad => 'ცუდად';

  @override
  String get aiRatingFine => 'ნორმალურად';

  @override
  String get aiRatingGreat => 'შესანიშნავად';

  @override
  String get aiRatingDismiss => 'ახლა არა';

  @override
  String get aiRatingThanks => 'გმადლობთ შეფასებისთვის!';

  @override
  String get aiRatingThanksSubtitle =>
      'ეს გვეხმარება Booki AI-ის გაუმჯობესებაში.';

  @override
  String get bookFormTitle => 'მაგიდის დაჯავშნა';

  @override
  String get bookFormIntro =>
      'უთხარით Booki AI-ს რა გჭირდებათ და ის საუკეთესო თავისუფალ მაგიდას მოგიძებნით. შეავსეთ სავალდებულო ველები — არასავალდებულო შეგიძლიათ ცარიელი დატოვოთ.';

  @override
  String get bookFormRequired => 'სავალდებულო';

  @override
  String get bookFormOptional => 'არასავალდებულო';

  @override
  String get bookFormPartySize => 'რამდენი ადამიანი?';

  @override
  String get bookFormTime => 'როდის?';

  @override
  String get bookFormTimeHint => 'ჯავშანი დღევანდელ დღეზეა.';

  @override
  String get bookFormNow => 'ახლა';

  @override
  String get bookFormOtherTime => 'სხვა დრო';

  @override
  String get bookFormTimeTooEarly => 'აირჩიეთ დღეს უფრო გვიანი დრო.';

  @override
  String get bookFormSeating => 'სად გსურთ დაჯდომა?';

  @override
  String get bookFormSeatingHint =>
      'დატოვეთ ცარიელი და Booki AI საუკეთესოს შეარჩევს.';

  @override
  String get bookFormNote => 'კიდევ რამე?';

  @override
  String get bookFormNoteHint =>
      'მაგ. დაბადების დღე, ბავშვის სკამი, წყნარი კუთხე';

  @override
  String get bookFormSubmit => 'მაგიდის მოძებნა';

  @override
  String get bookFormPickTimeFirst => 'გასაგრძელებლად აირჩიეთ დრო';

  @override
  String get bookFormLiveSeats => 'ადგილების ნახვა ახლა';

  @override
  String bookFormMessage(String venue, int count) {
    return 'დამიჯავშნე მაგიდა $venue-ში $count კაცზე';
  }

  @override
  String get bookFormMessageNow => ', რაც შეიძლება მალე';

  @override
  String bookFormMessageAt(String time) {
    return ', $time-ზე';
  }

  @override
  String bookFormMessageSeat(String seat) {
    return ', ადგილი: $seat';
  }

  @override
  String bookFormMessageNote(String note) {
    return '. შენიშვნა: $note';
  }

  @override
  String get bookFormSeatingLoading =>
      'ვამოწმებთ, როგორი ადგილები აქვს დაწესებულებას…';

  @override
  String bookFormSeatingOnly(String seat) {
    return 'აქ ყველა მაგიდა ერთი ტიპისაა: $seat.';
  }

  @override
  String get bookFormSeatingNone =>
      'Booki AI აქ საუკეთესო თავისუფალ მაგიდას შეარჩევს.';

  @override
  String bookFormSeatingNoFit(int count) {
    return 'აქ $count კაცზე ერთი მაგიდა არ არის — Booki AI ყველაზე ახლო ვარიანტს მოძებნის.';
  }

  @override
  String get bookingStatusPendingTitle => 'მოთხოვნა გაგზავნილია';

  @override
  String bookingStatusPendingSubtitle(String venue) {
    return 'ველოდებით, როდის დაადასტურებს $venue თქვენს მაგიდას.';
  }

  @override
  String get bookingStatusPendingSubtitleGeneric =>
      'ველოდებით, როდის დაადასტურებს დაწესებულება თქვენს მაგიდას.';

  @override
  String get bookingStatusConfirmedTitle => 'მაგიდა დადასტურებულია';

  @override
  String bookingStatusConfirmedSubtitle(String seat) {
    return '$seat თქვენთვის არის დაჯავშნილი.';
  }

  @override
  String get bookingStatusDeclinedTitle => 'მოთხოვნა უარყოფილია';

  @override
  String get bookingStatusDeclinedSubtitle =>
      'დაწესებულებამ ეს ჯავშანი ვერ მიიღო. სცადეთ სხვა დრო ან მაგიდა.';

  @override
  String get bookingStatusCompletedTitle => 'ვიზიტი დასრულებულია';

  @override
  String get bookingStatusCompletedSubtitle =>
      'გმადლობთ, რომ Booki-ით ისარგებლეთ.';

  @override
  String get aiChatErrorMessage =>
      'ბოდიში, რაღაც შეცდომა მოხდა. სცადეთ თავიდან.';

  @override
  String get aiChatLoadConversationFailed =>
      'ამ საუბრის ჩატვირთვა ვერ მოხერხდა.';

  @override
  String get chatDeleteFailed => 'ჩატის წაშლა ვერ მოხერხდა.';

  @override
  String get chatsLoadFailed => 'ჩატების ჩატვირთვა ვერ მოხერხდა.';

  @override
  String get previousChatsTooltip => 'წინა ჩატები';

  @override
  String get bookingsLoadFailed => 'ჯავშნების ჩატვირთვა ვერ მოხერხდა.';

  @override
  String get bookingErrorNotLoggedIn => 'მაგიდის დასაჯავშნად შედით ანგარიშში.';

  @override
  String get bookingErrorSlotTaken =>
      'ეს მაგიდა ამ დროს უკვე დაჯავშნილია. აირჩიეთ სხვა დრო ან მაგიდა.';

  @override
  String get bookingErrorRateLimited =>
      'ძალიან ბევრი მოთხოვნაა. დაელოდეთ რამდენიმე წუთს და სცადეთ თავიდან.';

  @override
  String get bookingErrorGeneric =>
      'ჯავშნის მოთხოვნა ვერ გაიგზავნა. სცადეთ თავიდან.';

  @override
  String get seatMapFormText =>
      'უთხარით Booki AI-ს რამდენი მოხვალთ და როდის — ის შესაფერის მაგიდას მოგიძებნით. იქიდან ადგილების ნახვაც შეგიძლიათ.';

  @override
  String get copyConversationTooltip => 'საუბრის კოპირება';

  @override
  String get chatCopied => 'საუბარი დაკოპირდა';

  @override
  String get chatSpeakerYou => 'თქვენ';

  @override
  String get authErrorAccountUsesGoogle =>
      'ეს ელფოსტა Google-ით არის დარეგისტრირებული. გამოიყენეთ „გაგრძელება Google-ით“.';

  @override
  String get authErrorAccountUsesOtherProvider =>
      'ეს ელფოსტა სხვა მეთოდით არის დარეგისტრირებული.';

  @override
  String get authErrorAccountExists =>
      'ამ ელფოსტით ანგარიში უკვე არსებობს. შედით ანგარიშზე.';

  @override
  String get authErrorGoogleNotConfigured =>
      'Google-ით შესვლა ახლა მიუწვდომელია. გამოიყენეთ ელფოსტა.';

  @override
  String get authErrorGoogleFailed =>
      'Google-ით შესვლა ვერ მოხერხდა. სცადეთ თავიდან.';

  @override
  String get bookingErrorPhoneRequired =>
      'დაჯავშნამდე პროფილში დაამატეთ მობილურის ნომერი.';

  @override
  String get completeProfileTitle => 'ბოლო ნაბიჯი';

  @override
  String get completeProfileSubtitle =>
      'დაამატეთ მობილურის ნომერი, რომ დაწესებულებამ ჯავშანთან დაკავშირებით დაგიკავშირდეთ.';

  @override
  String get completeProfileContinue => 'გაგრძელება';

  @override
  String get completeProfileSaveFailed =>
      'მონაცემები ვერ შეინახა. სცადეთ თავიდან.';

  @override
  String get loadErrorOfflineTitle => 'ინტერნეტი არ არის';

  @override
  String get loadErrorOfflineBody =>
      'დაუკავშირდით ინტერნეტს ამის სანახავად. უკვე ნანახი ადგილები ინტერნეტის გარეშეც მუშაობს.';

  @override
  String get loadErrorTitle => 'ვერ ჩაიტვირთა';

  @override
  String get loadErrorBody => 'რაღაც შეცდომა მოხდა. სცადეთ თავიდან.';

  @override
  String get loadErrorRetry => 'თავიდან ცდა';
}
