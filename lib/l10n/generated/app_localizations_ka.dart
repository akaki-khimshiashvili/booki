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
  String get loginWelcome => 'მოგესალმებით';

  @override
  String get signUpTitle => 'ანგარიშის შექმნა';

  @override
  String get loginSubtitle =>
      'დაჯავშნეთ მაგიდა ქალაქის საუკეთესო რესტორნებში, დეტალებზე კი BookiAI იზრუნებს.';

  @override
  String get signUpSubtitle =>
      'მხოლოდ ელფოსტა და პაროლი. მეტი არაფერია საჭირო.';

  @override
  String get orContinueWith => 'ან გააგრძელეთ:';

  @override
  String get orDivider => 'ან';

  @override
  String get rememberMe => 'დამახსოვრება';

  @override
  String get continueWithGoogle => 'Google-ით გაგრძელება';

  @override
  String get continueWithFacebook => 'Facebook-ით გაგრძელება';

  @override
  String get interestsTitle => 'რა გიყვართ?';

  @override
  String get interestsSubtitle =>
      'აირჩიეთ რამდენიმე კატეგორია, რომ შევარჩიოთ თქვენზე მორგებული რეკომენდაციები. სასურველი ინტერესების შეცვლას მოგვიანებითაც შეძლებთ.';

  @override
  String get interestsSkip => 'ახლა გამოტოვება';

  @override
  String get interestsContinue => 'გაგრძელება';

  @override
  String get interestsSave => 'შენახვა';

  @override
  String interestsSelectedCount(int count) {
    return 'არჩეულია: $count';
  }

  @override
  String get changeInterests => 'ინტერესების რედაქტირება';

  @override
  String get homeForYouTitle => 'თქვენთვის';

  @override
  String get homeTryNewTitle => 'აღმოაჩინეთ სიახლეები';

  @override
  String get homeTryNewSubtitle =>
      'ცოტათი განსხვავებული თქვენი ჩვეული გემოვნებისგან, თუმცა ნამდვილად ღირს დაგემოვნება.';

  @override
  String get homePickInterestsPrompt => 'გვითხარით, რა მოგწონთ';

  @override
  String get homePickInterestsSubtitle =>
      'აირჩიეთ რამდენიმე სამზარეულო, რომ თქვენზე მორგებული შეთავაზებები გიჩვენოთ.';

  @override
  String get addToFavorites => 'შენახვა';

  @override
  String get removeFromFavorites => 'ფავორიტებიდან ამოშლა';

  @override
  String get favoritesTitle => 'ფავორიტები';

  @override
  String get favoritesEmptyTitle => 'ფავორიტები ცარიელია';

  @override
  String get favoritesEmptyMessage =>
      'შეინახეთ საყვარელი ადგილები და ისინი აქ გამოჩნდება.';

  @override
  String get favoritesCardClosedLabel => 'ახლა დახურულია';

  @override
  String get bookingsPageTitle => 'ჯავშნები';

  @override
  String get currentBookingsSectionTitle => 'მიმდინარე ჯავშნები';

  @override
  String get noCurrentBookingMessage => 'აქტიური ჯავშანი არ გაქვთ.';

  @override
  String get pastBookingsSectionTitle => 'წინა ჯავშნები';

  @override
  String get noPastBookingsMessage =>
      'თქვენი ისტორიული ჯავშნები აქ გამოჩნდება.';

  @override
  String get email => 'ელფოსტა';

  @override
  String get password => 'პაროლი';

  @override
  String get logIn => 'შესვლა';

  @override
  String get sessionExpiredMessage =>
      'სესიას ვადა გაუვიდა. გთხოვთ, გაიაროთ ავტორიზაცია ხელახლა.';

  @override
  String get signUp => 'რეგისტრაცია';

  @override
  String get noAccount => 'არ გაქვთ ანგარიში? დარეგისტრირდით';

  @override
  String get haveAccount => 'უკვე გაქვთ ანგარიში? გაიარეთ ავტორიზაცია';

  @override
  String get emailRequired => 'მიუთითეთ ელფოსტა';

  @override
  String get emailInvalid => 'შეიყვანეთ სწორი ელფოსტა';

  @override
  String get firstName => 'სახელი';

  @override
  String get lastName => 'გვარი';

  @override
  String get firstNameRequired => 'მიუთითეთ სახელი';

  @override
  String get lastNameRequired => 'მიუთითეთ გვარი';

  @override
  String get phoneNumber => 'ტელეფონის ნომერი';

  @override
  String get phoneHint => '5XX XXX XXX';

  @override
  String get phoneRequired => 'მიუთითეთ ტელეფონის ნომერი';

  @override
  String get phoneInvalid => 'შეიყვანეთ სწორი ტელეფონის ნომერი';

  @override
  String get authPromptCreateAccount => 'ანგარიშის შექმნა';

  @override
  String get authPromptNotNow => 'ახლა არა';

  @override
  String get authPromptBookTitle => 'მაგიდის დასაჯავშნად გაიარეთ ავტორიზაცია';

  @override
  String get authPromptBookBody =>
      'შექმენით უფასო ანგარიში, რომ დაჯავშნოთ მაგიდა, წინასწარ შეუკვეთოთ კერძები და მიიღოთ შეხსენება ვიზიტამდე.';

  @override
  String get authPromptAiTitle =>
      'Booki AI-ს მოხმარებისთვის გაიარეთ ავტორიზაცია';

  @override
  String get authPromptAiBody =>
      'Booki AI დაიმახსოვრებს თქვენს მიმოწერას და დაგეხმარებათ შერჩეული მაგიდის დაჯავშნაში.';

  @override
  String get authPromptFavoriteTitle => 'შეინახეთ საყვარელი ადგილები';

  @override
  String get authPromptFavoriteBody =>
      'შექმენით ანგარიში, რომ საყვარელი რესტორნები ერთ ადგილას გქონდეთ ნებისმიერ მოწყობილობაზე.';

  @override
  String get authPromptReviewTitle =>
      'შეფასების დასატოვებლად გაიარეთ ავტორიზაცია';

  @override
  String get authPromptReviewBody =>
      'გაუზიარეთ შთაბეჭდილებები სხვებს, რომ იცოდნენ, რას ელოდონ.';

  @override
  String get authPromptInterestsTitle => 'მორგებული რეკომენდაციები';

  @override
  String get authPromptInterestsBody =>
      'გვითხარით, რა გიყვართ და შესაბამის ადგილებს პირველ რიგში გიჩვენებთ.';

  @override
  String get authPromptBookingsTitle => 'თქვენი ჯავშნების ცენტრი';

  @override
  String get authPromptBookingsBody =>
      'გაიარეთ ავტორიზაცია, რომ ნახოთ მომავალი ჯავშნები, მიიღოთ შეხსენებები და მართოთ დეტალები.';

  @override
  String get authPromptFavoritesTabTitle => 'თქვენი ფავორიტები ერთ ადგილას';

  @override
  String get authPromptFavoritesTabBody =>
      'გაიარეთ ავტორიზაცია, რომ შეინახოთ რესტორნები და იპოვოთ ისინი ერთი შეხებით.';

  @override
  String get authPromptAccountTitle => 'თქვენი Booki ანგარიში';

  @override
  String get authPromptAccountBody =>
      'გაიარეთ ავტორიზაცია, რომ მართოთ პროფილი, სახელი და ტელეფონის ნომერი.';

  @override
  String get homeGuestTitle => 'მოგესალმებით Booki-ში';

  @override
  String get homeGuestBody =>
      'გაიარეთ ავტორიზაცია, რომ დაჯავშნოთ მაგიდა, შეინახოთ ფავორიტები და ისარგებლოთ Booki AI-თი.';

  @override
  String get passwordRequired => 'მიუთითეთ პაროლი';

  @override
  String get passwordTooShort => 'პაროლი უნდა შეიცავდეს მინიმუმ 6 სიმბოლოს';

  @override
  String get confirmEmailMessage =>
      'შეამოწმეთ ელფოსტა ანგარიშის დასადასტურებლად.';

  @override
  String get settings => 'პარამეტრები';

  @override
  String get appearance => 'იერსახე';

  @override
  String get lightMode => 'ნათელი';

  @override
  String get darkMode => 'მუქი';

  @override
  String get systemMode => 'სისტემური';

  @override
  String get language => 'ენა';

  @override
  String get haptics => 'ჰაპტიკა';

  @override
  String get hapticFeedback => 'ვიბრაციის გამოხმაურება (Haptic)';

  @override
  String get logOut => 'გამოსვლა';

  @override
  String get aiGreeting =>
      'გამარჯობა! მე Booki-ს ასისტენტი ვარ. მითხარით, რისი სურვილი გაქვთ: სამზარეულო, ბიუჯეტი, სტუმრების რაოდენობა თუ უბანი. მე გიპოვით საუკეთესო ადგილებს, შემდეგ კი აქვე დაგეხმარებით მაგიდის დაჯავშნაში.';

  @override
  String get aiInputHint => 'მიწერეთ Booki AI-ს...';

  @override
  String get aiHomeInputPlaceholder => 'ჰკითხეთ Booki AI-ს ნებისმიერი რამ...';

  @override
  String get aiHomeTip => 'შეეხეთ მიმოწერის დასაწყებად';

  @override
  String get aiChatLauncherPrompt =>
      'გჭირდებათ დახმარება? Booki AI მზად არის თქვენს მოსამსახურებლად';

  @override
  String get deleteChat => 'მიმოწერის წაშლა';

  @override
  String get deleteChatConfirmTitle => 'წავშალოთ მიმოწერა?';

  @override
  String get deleteChatConfirmMessage =>
      'ეს საუბარი სამუდამოდ წაიშლება. მოქმედების გაუქმება შეუძლებელია.';

  @override
  String get chatDeleted => 'მიმოწერა წაიშალა';

  @override
  String get cancel => 'გაუქმება';

  @override
  String get delete => 'წაშლა';

  @override
  String get chatHistoryTitle => 'ჩატები';

  @override
  String get newChat => 'ახალი ჩატი';

  @override
  String get noChatsYet => 'წინა მიმოწერა არ იძებნება';

  @override
  String get noChatsYetHint =>
      'დაიწყეთ დიალოგი Booki AI-სთან და ის აქ გამოჩნდება.';

  @override
  String get chatTimeJustNow => 'ახლახან';

  @override
  String chatTimeMinutesAgo(int minutes) {
    return '$minutes წუთის წინ';
  }

  @override
  String chatTimeHoursAgo(int hours) {
    return '$hours საათის წინ';
  }

  @override
  String chatTimeDaysAgo(int days) {
    return '$days დღის წინ';
  }

  @override
  String get aiHomeDescription =>
      'გვითხარით, რა გსურთ, რა ბიუჯეტი გაქვთ ან ვისთან ერთად ხართ, და Booki AI იპოვის იდეალურ ადგილს.';

  @override
  String get aiTryAsking => 'სცადეთ ჰკითხოთ';

  @override
  String get aiSamplePrompt1 =>
      'მიპოვე საუკეთესო ბურგერი ჩემთან ახლოს, 3 კაცი ვართ';

  @override
  String get forgotPassword => 'დაგავიწყდათ პაროლი?';

  @override
  String get forgotPasswordTitle => 'პაროლის აღდგენა';

  @override
  String get forgotPasswordDescription =>
      'შეიყვანეთ ელფოსტა და გამოგიგზავნით პაროლის აღდგენის კოდს.';

  @override
  String get sendResetCode => 'კოდის გაგზავნა';

  @override
  String get resetCodeSentMessage =>
      'დადასტურების კოდი გაიგზავნა თქვენს ელფოსტაზე.';

  @override
  String get resetPasswordTitle => 'ახალი პაროლის დაყენება';

  @override
  String resetPasswordDescription(String email) {
    return 'შეიყვანეთ კოდი, რომელიც გამოვგზავნეთ მისამართზე $email და აირჩიეთ ახალი პაროლი.';
  }

  @override
  String get verificationCode => 'დადასტურების კოდი';

  @override
  String get verificationCodeRequired => 'შეიყვანეთ მიღებული კოდი';

  @override
  String get verificationCodeInvalid => 'შეიყვანეთ 6-ნიშნა კოდი';

  @override
  String get newPassword => 'ახალი პაროლი';

  @override
  String get confirmPassword => 'დაადასტურეთ პაროლი';

  @override
  String get confirmPasswordRequired => 'გთხოვთ, დაადასტუროთ პაროლი';

  @override
  String get passwordsDoNotMatch => 'პაროლები არ ემთხვევა';

  @override
  String get resetPasswordButton => 'პაროლის განახლება';

  @override
  String get resendCode => 'კოდის ხელახლა გაგზავნა';

  @override
  String get passwordResetSuccess => 'პაროლი განახლდა. გაიარეთ ავტორიზაცია.';

  @override
  String get backToLogin => 'ავტორიზაციაზე დაბრუნება';

  @override
  String get chatHelpTitle => 'როგორ გამოვიყენოთ Booki AI';

  @override
  String get chatHelpIntro =>
      'უბრალოდ მითხარით, რას ეძებთ: სამზარეულოს, ბიუჯეტს, სტუმრების რაოდენობას თუ უბანს.';

  @override
  String get chatHelpExamplesLabel => 'შეეხეთ რომელიმეს დასაწყებად';

  @override
  String get chatHelpExample1 =>
      'საუკეთესო ბურგერი ჩემთან ახლოს 3 ადამიანისთვის';

  @override
  String get chatHelpExample2 => 'საუკეთესო სუში ვაკეში';

  @override
  String get chatHelpExample3 => 'რომანტიკული ვახშამი მეწყვილესთან ერთად';

  @override
  String get chatHelpOutro =>
      'შეეხეთ ნებისმიერ შეთავაზებულ ადგილს დეტალების სანახავად, მარშრუტის ასაგებად ან მანძილის შესამოწმებლად. ძიების დასაზუსტებლად შეგიძლიათ განაგრძოთ მიმოწერა.';

  @override
  String get gotIt => 'გასაგებია';

  @override
  String get directionsDialogTitle => 'მარშრუტის აგება';

  @override
  String get directionsDialogSubtitle => 'აირჩიეთ რუკის აპლიკაცია';

  @override
  String get googleMapsLabel => 'Google Maps';

  @override
  String get appleMapsLabel => 'Apple Maps';

  @override
  String directionsLaunchError(String error) {
    return 'ნავიგაციის გახსნა ვერ მოხერხდა: $error';
  }

  @override
  String get venueSearchHint => 'რესტორანი ან კერძი...';

  @override
  String get venueEmptyResults => 'მითითებული ფილტრით ობიექტები ვერ მოიძებნა';

  @override
  String venueLoadError(String error) {
    return 'ობიექტების ჩატვირთვა ვერ მოხერხდა: $error';
  }

  @override
  String get quickFilterTopRated => 'მაღალი შეფასების';

  @override
  String get menuSearchHint => 'მოძებნეთ მენიუში...';

  @override
  String get menuSearchEmpty => 'კერძი ვერ მოიძებნა';

  @override
  String venueCardMoreDishes(int count) {
    return 'კიდევ +$count';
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
  String get noBookableSeatsYet => 'დასაჯავშნი ადგილები ჯერ არ არის';

  @override
  String get filterBySeatingLabel => 'ადგილმდებარეობით ფილტრაცია';

  @override
  String get seatFilterAllOption => 'ყველა';

  @override
  String get noSeatsMatchFilterMessage => 'ამ ფილტრით ადგილები ვერ მოიძებნა';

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
  String get outdoorLabel => 'ღია სივრცე / ტერასა';

  @override
  String get seatTypeIndoor => 'შიდა სივრცე';

  @override
  String get seatTypeWindow => 'ფანჯარასთან';

  @override
  String get seatTypeTv => 'ტელევიზორთან';

  @override
  String get seatTypePrivateRoom => 'ცალკე ოთახი (VIP)';

  @override
  String get seatTypeBarCounter => 'ბართან';

  @override
  String get seatStatusFree => 'თავისუფალია';

  @override
  String get seatStatusBooked => 'დაჯავშნილია';

  @override
  String get seatStatusOccupied => 'დაკავებულია';

  @override
  String get seatStatusBlocked => 'ბლოკირებულია';

  @override
  String get seatDefaultName => 'მაგიდა';

  @override
  String seatCapacityRange(int min, int max) {
    return '$min-$max ადგილი';
  }

  @override
  String seatUnavailableMessage(String status) {
    return 'ეს ადგილი ამჟამად $status და დაჯავშნა შეუძლებელია.';
  }

  @override
  String get seatReservedTimesTitle => 'ეს ადგილი დაჯავშნილია შემდეგ დროებში';

  @override
  String get seatMaybeStillBookableHint =>
      'დღეს ამ მაგიდაზე შესაძლოა იყოს თავისუფალი საათები. შეამოწმეთ შეხებით';

  @override
  String get partySizeLabel => 'სტუმრების რაოდენობა';

  @override
  String get whenLabel => 'როდის';

  @override
  String get nowLabel => 'ახლავე';

  @override
  String get pickATimeLabel => 'დროის არჩევა';

  @override
  String todayAt(String time) {
    return 'დღეს $time-ზე';
  }

  @override
  String bookingWindowCaption(String time) {
    return 'მხოლოდ დღეს: დაჯავშნა შესაძლებელია $time-მდე';
  }

  @override
  String get bookingClosedTodayTitle => 'დღეს ჯავშნები დასრულებულია';

  @override
  String bookingClosedAllDaySubtitle(String venueTitle) {
    return '$venueTitle დღეს ჯავშნებს არ იღებს.';
  }

  @override
  String bookingClosedTooCloseSubtitle(String venueTitle, String closeTime) {
    return '$venueTitle დღეს იხურება $closeTime-ზე. ჯავშნები წყდება დახურვამდე 1 საათით ადრე.';
  }

  @override
  String get requestThisSeatButton => 'ამ მაგიდის მოთხოვნა';

  @override
  String get addFoodToBookingLabel => 'გნებავთ კერძების დამატება ჯავშანზე?';

  @override
  String get addDishesFromMenuButton => 'კერძების დამატება მენიუდან';

  @override
  String foodOrderSummaryLabel(int count, String total) {
    return 'დამატებულია: $count · $total ₾';
  }

  @override
  String get editFoodOrderButton => 'შეცვლა';

  @override
  String orderedDishesSummary(int count, String total) {
    return 'შეკვეთილია: $count · $total ₾';
  }

  @override
  String get addToOrderButton => 'შეკვეთაში დამატება';

  @override
  String get yourOrderTitle => 'თქვენი შეკვეთა';

  @override
  String get cartEmptyMessage =>
      'ჯერ არაფერია დამატებული. შეკვეთისთვის შეეხეთ +-ს მენიუში.';

  @override
  String get orderTotalLabel => 'სულ';

  @override
  String get cartDoneButton => 'მზადაა';

  @override
  String dishPriceEachLabel(String price) {
    return '$price ₾ / ცალი';
  }

  @override
  String foodOrderCountLabel(int count) {
    return 'დამატებულია $count';
  }

  @override
  String viewOrderButton(String total) {
    return '$total ₾ · შეკვეთის ნახვა';
  }

  @override
  String get reviewBookingTitle => 'ჯავშნის გადამოწმება';

  @override
  String get reviewBookingWhereLabel => 'ადგილი';

  @override
  String get reviewFoodOrderLabel => 'შეკვეთილი კერძები';

  @override
  String get reviewNoFoodAddedMessage =>
      'კერძები არ არის დამატებული, მხოლოდ მაგიდა';

  @override
  String get reviewBackButton => 'უკან';

  @override
  String get confirmBookingButton => 'ჯავშნის დადასტურება';

  @override
  String get aiSeatSuggestionLabel => 'შეთავაზებული მაგიდა';

  @override
  String get aiSeatSuggestionButton => 'გადამოწმება და დაჯავშნა';

  @override
  String get browseAllSeatsButton => 'დამოუკიდებლად არჩევა';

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
    return 'ნახეთ ყველა მაგიდა $venue-ში და თავად აირჩიეთ სასურველი დრო.';
  }

  @override
  String get openSeatMapButton => 'მაგიდების რუკის გახსნა';

  @override
  String bookingConfirmedMessage(String seat) {
    return 'დადასტურდა! $seat დაჯავშნილია.';
  }

  @override
  String get bookingDeclinedMessage =>
      'უარყოფილია: რესტორანმა მოთხოვნა ვერ დაადასტურა.';

  @override
  String get bookingDeniedDialogTitle => 'ჯავშანი უარყოფილია';

  @override
  String get bookingDeniedGenericMessage =>
      'თქვენი ჯავშნის მოთხოვნა უარყოფილია.';

  @override
  String bookingDeniedFoodUnavailableMessage(String dishes) {
    return 'მოთხოვნა უარყოფილია, რადგან $dishes არ იყო ხელმისაწვდომი.';
  }

  @override
  String get bookingDeniedSeatConflictMessage => 'ეს ადგილი უკვე დაჯავშნილია.';

  @override
  String get tryAnotherOptionButton => 'სხვა პარამეტრების არჩევა';

  @override
  String get okButton => 'კარგი';

  @override
  String seatPendingLabel(String time) {
    return 'ჯავშნდება დროზე: $time';
  }

  @override
  String get seatPendingNotice =>
      'ამ ადგილზე სხვა მომხმარებელმაც გააგზავნა მოთხოვნა ამ დროისთვის, თუმცა შეგიძლიათ აირჩიოთ სხვა დრო.';

  @override
  String get seatReservedSlotLabel => 'დაკავებულია';

  @override
  String get seatSlotUnavailableMessage =>
      'ეს დრო ამ მაგიდისთვის მიუწვდომელია. აირჩიეთ სხვა.';

  @override
  String get noAvailableTimesTodayMessage =>
      'დღეს ამ მაგიდაზე თავისუფალი საათები აღარ არის.';

  @override
  String bookingCompletedMessage(String seat) {
    return 'ვიზიტი $seat-ზე დასრულდა.';
  }

  @override
  String get bookingPendingMessage =>
      'მოთხოვნა გაგზავნილია. ველოდებით რესტორნის პასუხს...';

  @override
  String get yourBookingTitle => 'თქვენ დაჯავშნეთ ეს ადგილი';

  @override
  String yourBookingSubtitle(int partySize, String time, String status) {
    return '$partySize სტუმარი · $time · $status';
  }

  @override
  String get bookingStatusConfirmed => 'დადასტურებულია';

  @override
  String get bookingStatusDeclined => 'უარყოფილია';

  @override
  String get bookingStatusCompleted => 'დასრულებულია';

  @override
  String get bookingStatusPending => 'მუშავდება';

  @override
  String get bookingStatusExpired => 'ვადაგასულია';

  @override
  String get yourBookingsSectionTitle => 'თქვენი ჯავშნები';

  @override
  String get noBookingsYetMessage => 'ჯერ ჯავშნები არ გაქვთ';

  @override
  String get reservedByYouLabel => 'თქვენი დაჯავშნილია';

  @override
  String get cancelBookingRequestTitle => 'გაუქმება';

  @override
  String get removeBookingTitle => 'წაშლა';

  @override
  String get cancelBookingRequestMessage =>
      'ობიექტს ჯერ არ უპასუხია, ამიტომ შეგიძლიათ გააუქმოთ მოთხოვნა.';

  @override
  String get removeBookingMessage =>
      'ეს უბრალოდ წაშლის ჩანაწერს სიიდან, რადგან ჯავშანი უკვე დასრულებულია.';

  @override
  String get keepItButton => 'დატოვება';

  @override
  String get cancelRequestButton => 'მოთხოვნის გაუქმება';

  @override
  String get removeButton => 'წაშლა';

  @override
  String get clearAllButton => 'ყველას გასუფთავება';

  @override
  String get clearAllBookingsTitle => 'წავშალოთ ყველა წინა ჯავშანი?';

  @override
  String get clearAllBookingsMessage =>
      'ეს სიიდან წაშლის ყველა ძველ ჯავშანს. მოქმედების გაუქმება შეუძლებელია.';

  @override
  String bookingCardSubtitle(String seatName, int partySize) {
    return '$seatName · $partySize სტუმარი';
  }

  @override
  String feedbackSheetTitle(String venueTitle) {
    return 'როგორ ჩაიარა ვიზიტმა $venueTitle-ში?';
  }

  @override
  String get feedbackVenueRatingLabel => 'შეაფასეთ რესტორანი';

  @override
  String get feedbackAiRatingLabel => 'რამდენად ზუსტი იყო AI-ს რეკომენდაცია?';

  @override
  String get feedbackAiRatingHint =>
      '1 = სულ არ დამეხმარა · 10 = სრულიად მოერგო';

  @override
  String get feedbackNotesHint => 'დამატებითი კომენტარი (არასავალდებულო)';

  @override
  String get feedbackSkipButton => 'გამოტოვება';

  @override
  String get feedbackSubmitButton => 'გაგზავნა';

  @override
  String get feedbackThankYouMessage => 'გმადლობთ შეფასებისთვის!';

  @override
  String get feedbackRatingRequiredMessage => 'გთხოვთ, ჯერ შეაფასოთ რესტორანი';

  @override
  String get feedbackSubmitFailedMessage =>
      'შეფასების გაგზავნა ვერ მოხერხდა. სცადეთ ხელახლა';

  @override
  String get cancelBookingFailedMessage =>
      'ჯავშნის გაუქმება ვერ მოხერხდა. სცადეთ ხელახლა';

  @override
  String get randomizerHomeTitle => 'მივენდოთ იღბალს?';

  @override
  String get randomizerHomeSubtitle =>
      'სთხოვეთ BookiAI-ს თავად შეგირჩიოთ რესტორანი ან კერძი';

  @override
  String get randomizerTooltip => 'სიურპრიზი';

  @override
  String get directionsTooltip => 'მარშრუტი';

  @override
  String get bookButtonLabel => 'დაჯავშნა';

  @override
  String get randomizerSheetTitle => 'რანდომაიზერი';

  @override
  String get randomizerSheetSubtitle =>
      'BookiAI-ს არჩევანი: უთხარით, რისი განწყობა გაქვთ';

  @override
  String get randomizerHelpVenue =>
      'BookiAI შეგირჩევთ რესტორანს და გირჩევთ, რა გასინჯოთ. შეგიძლიათ შეზღუდოთ სამზარეულოსა და ლოკაციის მიხედვით, ან აირჩიოთ „რამე განსხვავებული“ ახალი ადგილების აღმოსაჩენად.';

  @override
  String get randomizerHelpFood =>
      'უკვე იცით, საით მიდიხართ? აირჩიეთ ობიექტი და BookiAI გირჩევთ, რა შეუკვეთოთ.';

  @override
  String get randomizerHowItWorks => 'როგორ მუშაობს';

  @override
  String get randomizerModeVenue => 'ადგილი';

  @override
  String get randomizerModeFood => 'კერძი';

  @override
  String get randomizerCuisineSectionLabel => 'სამზარეულო';

  @override
  String get randomizerCuisineMyInterests => 'ჩემი ინტერესები';

  @override
  String get randomizerCuisineOther => 'რამე განსხვავებული';

  @override
  String get randomizerCuisineSelect => 'აირჩიეთ სამზარეულო';

  @override
  String get randomizerNoInterestsHint =>
      'სამზარეულოს ინტერესები ჯერ არ გაქვთ არჩეული, ამიტომ მოიძებნება ნებისმიერი.';

  @override
  String get randomizerDistrictLabel => 'ლოკაცია';

  @override
  String get randomizerAnyDistrict => 'ნებისმიერი';

  @override
  String get randomizerSearchHint => 'მოძებნეთ რესტორანი სახელით...';

  @override
  String get randomizerSearchEmptyMessage => 'ობიექტი ვერ მოიძებნა';

  @override
  String get randomizerChangeVenueButton => 'შეცვლა';

  @override
  String get randomizerFoodPickVenueHint =>
      'მოძებნეთ რესტორანი, სადაც მიდიხართ';

  @override
  String get randomizerRandomizeButton => 'შერჩევა';

  @override
  String get randomizerPromptVenueBase => 'შემირჩიე კარგი რესტორანი';

  @override
  String get randomizerPromptCuisineInterests =>
      'ჩემი ჩვეული გემოვნების მიხედვით';

  @override
  String get randomizerPromptCuisineOther =>
      'სრულიად განსხვავებული იმისგან, რასაც ჩვეულებრივ ვირჩევ';

  @override
  String randomizerPromptCuisineSelected(String cuisines) {
    return 'სადაც არის $cuisines';
  }

  @override
  String randomizerPromptDistricts(String districts) {
    return 'ამ უბანში: $districts';
  }

  @override
  String get randomizerPromptJoinOr => 'ან';

  @override
  String get randomizerPromptVenueFoodSuffix => 'ასევე მირჩიე, რა შევუკვეთო!';

  @override
  String randomizerPromptFoodAtVenue(String venueTitle) {
    return 'მივდივარ აქ: $venueTitle. მირჩიე რამე გემრიელი!';
  }

  @override
  String get onboardingWelcomeTitle => 'მოგესალმებით Booki-ში';

  @override
  String get onboardingWelcomeSubtitle => 'თქვენი მაგიდა, ნაპოვნი წამებში.';

  @override
  String get onboardingAboutTitle => 'საუკეთესო კერძები მარტივად';

  @override
  String get onboardingAboutSubtitle =>
      'Booki ერთ სივრცეში აერთიანებს რესტორნებს, კაფეებსა და თქვენს პირად AI ასისტენტს, რომ საუკეთესო ადგილის პოვნა ყოველთვის მარტივი იყოს.';

  @override
  String get onboardingSearchTitle => 'უბრალოდ მიწერეთ Booki AI-ს';

  @override
  String get onboardingSearchSubtitle =>
      'სამზარეულო, ბიუჯეტი, განწყობა თუ კომპანია: აღწერეთ, რა გსურთ, და Booki AI იპოვის იდეალურ ადგილებს.';

  @override
  String get onboardingCatalogTitle => 'დაათვალიერეთ და დაჯავშნეთ მარტივად';

  @override
  String get onboardingCatalogSubtitle =>
      'დაათვალიერეთ კატალოგი და აირჩიეთ მაგიდა, ან სთხოვეთ Booki AI-ს და ის აქვე, ჩატშივე დაგიჯავშნით ადგილს. ზარების და ლოდინის გარეშე.';

  @override
  String get onboardingGetStartedTitle => 'ყველაფერი მზადაა';

  @override
  String get onboardingGetStartedSubtitle =>
      'შექმენით ანგარიში და დაიწყეთ ქალაქის საუკეთესო ადგილების აღმოჩენა.';

  @override
  String get onboardingSkip => 'გამოტოვება';

  @override
  String get onboardingNext => 'შემდეგი';

  @override
  String get onboardingGetStarted => 'დაწყება';

  @override
  String get replayOnboarding => 'ტურის ხელახლა ნახვა';

  @override
  String get offersTitle => 'შეთავაზებები';

  @override
  String get offersSearchHint => 'ძებნა...';

  @override
  String get offersEmptyResults => 'შეთავაზება ვერ მოიძებნა';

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
  String get offersFilterTopRated => 'მაღალი შეფასების';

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
    return '$meters მეტრში';
  }

  @override
  String offersDistanceKm(String km) {
    return '$km კმ-ში';
  }

  @override
  String get offersLocationUnavailable =>
      'მდებარეობის დადგენა ვერ მოხერხდა. შეამოწმეთ ლოკაციის ნებართვა და სცადეთ ხელახლა';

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
  String get offersCategoryButtonGamingHub => 'გეიმინგ სივრცე';

  @override
  String reminderNotificationTitle(String venue) {
    return 'ისევ გეგმავთ $venue-ში მოსვლას?';
  }

  @override
  String reminderNotificationBody(String seat, String time) {
    return '$seat დაჯავშნილია თქვენთვის $time-ზე. შეეხეთ, რომ აცნობოთ რესტორანს თქვენი მოსვლის შესახებ, ან გააუქმეთ, თუ გეგმები შეგეცვალათ.';
  }

  @override
  String arrivalPromptTitle(String time) {
    return 'ისევ გეგმავთ მოსვლას $time-ზე?';
  }

  @override
  String arrivalPromptBody(String venue) {
    return 'აცნობეთ $venue-ს, რომ გზაში ხართ, ან გაათავისუფლეთ მაგიდა, თუ გეგმები შეგეცვალათ.';
  }

  @override
  String get arrivalComingButton => 'მოვდივარ';

  @override
  String get arrivalCancelButton => 'ჯავშნის გაუქმება';

  @override
  String get arrivalConfirmedLabel => 'მოსვლა დადასტურებულია';

  @override
  String get arrivalCancelConfirmTitle => 'გავაუქმოთ ჯავშანი?';

  @override
  String get arrivalCancelConfirmMessage =>
      'თქვენი მაგიდა გათავისუფლდება სხვა სტუმრებისთვის. მოქმედების გაუქმება შეუძლებელია.';

  @override
  String get arrivalAnswerFailedMessage =>
      'პასუხის გაგზავნა ვერ მოხერხდა. შეამოწმეთ ინტერნეტთან კავშირი და სცადეთ ხელახლა.';

  @override
  String get bookingTimeLabel => 'დრო';

  @override
  String get bookingGuestsLabel => 'სტუმრები';

  @override
  String get bookingFoodLabel => 'კერძები';

  @override
  String get todayLabel => 'დღეს';

  @override
  String get noFoodOrderedLabel => 'არ არის არჩეული';

  @override
  String dishCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count კერძი',
      one: '1 კერძი',
    );
    return '$_temp0';
  }

  @override
  String priceGel(String amount) {
    return '$amount ₾';
  }

  @override
  String moreOrderItems(int count) {
    return 'კიდევ +$count';
  }

  @override
  String get liveSeatingButton => 'მაგიდების რუკა';

  @override
  String get venuePageButton => 'ობიექტის გვერდი';

  @override
  String get noFoodOrderedMessage => 'ამ ჯავშნისთვის კერძები არ შეგიკვეთავთ.';

  @override
  String get aiRatingQuestion => 'როგორ აფასებთ Booki AI-ს მუშაობას?';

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
      'ეს გვეხმარება Booki AI-ს გაუმჯობესებაში.';

  @override
  String get bookFormTitle => 'მაგიდის დაჯავშნა';

  @override
  String get bookFormIntro =>
      'უთხარით Booki AI-ს, რა გსურთ, და ის იპოვის საუკეთესო თავისუფალ მაგიდას. შეავსეთ სავალდებულო ველები, დანარჩენი კი შეგიძლიათ გამოტოვოთ.';

  @override
  String get bookFormRequired => 'სავალდებულოა';

  @override
  String get bookFormOptional => 'არასავალდებულოა';

  @override
  String get bookFormPartySize => 'რამდენი ადამიანი?';

  @override
  String get bookFormTime => 'როდის?';

  @override
  String get bookFormTimeHint => 'ჯავშნები სრულდება მხოლოდ დღევანდელ დღეზე.';

  @override
  String get bookFormNow => 'ახლავე';

  @override
  String get bookFormOtherTime => 'სხვა დროს';

  @override
  String get bookFormTimeTooEarly => 'აირჩიეთ უფრო გვიანდელი დრო.';

  @override
  String get bookFormSeating => 'სად გირჩევნიათ ჯდომა?';

  @override
  String get bookFormSeatingHint =>
      'დატოვეთ ცარიელი და Booki AI თავად შეგირჩევთ საუკეთესო ადგილს.';

  @override
  String get bookFormNote => 'დამატებითი სურვილები?';

  @override
  String get bookFormNoteHint =>
      'მაგ. დაბადების დღე, საბავშვო სკამი, წყნარი კუთხე';

  @override
  String get bookFormSubmit => 'მაგიდის მოძებნა';

  @override
  String get bookFormPickTimeFirst => 'გასაგრძელებლად აირჩიეთ დრო';

  @override
  String get bookFormLiveSeats => 'ადგილების რუკის ნახვა';

  @override
  String bookFormMessage(String venue, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ადამიანზე',
      one: '1 ადამიანზე',
    );
    return 'დაჯავშნე მაგიდა $venue-ში $_temp0';
  }

  @override
  String get bookFormMessageNow => ', რაც შეიძლება სწრაფად';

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
  String get bookFormSeatingLoading => 'მოწმდება ხელმისაწვდომი სივრცეები…';

  @override
  String bookFormSeatingOnly(String seat) {
    return 'აქ ყველა მაგიდა არის $seat.';
  }

  @override
  String get bookFormSeatingNone =>
      'Booki AI შეგირჩევთ საუკეთესო თავისუფალ მაგიდას.';

  @override
  String bookFormSeatingNoFit(int count) {
    return 'ცალკე მაგიდა $count კაცზე არ არის, ამიტომ Booki AI იპოვის ყველაზე ოპტიმალურ ვარიანტს.';
  }

  @override
  String get bookingStatusPendingTitle => 'მოთხოვნა გაგზავნილია';

  @override
  String bookingStatusPendingSubtitle(String venue) {
    return 'ველოდებით $venue-სგან მაგიდის დადასტურებას.';
  }

  @override
  String get bookingStatusPendingSubtitleGeneric =>
      'ველოდებით რესტორნისგან მაგიდის დადასტურებას.';

  @override
  String get bookingStatusConfirmedTitle => 'მაგიდა დადასტურებულია';

  @override
  String bookingStatusConfirmedSubtitle(String seat) {
    return '$seat დაჯავშნილია თქვენთვის.';
  }

  @override
  String get bookingStatusDeclinedTitle => 'მოთხოვნა უარყოფილია';

  @override
  String get bookingStatusDeclinedSubtitle =>
      'რესტორანმა ვერ დაადასტურა ჯავშანი. სცადეთ სხვა დრო ან მაგიდა.';

  @override
  String get bookingStatusCompletedTitle => 'ვიზიტი დასრულდა';

  @override
  String get bookingStatusCompletedSubtitle =>
      'გმადლობთ, რომ სარგებლობთ Booki-თ.';

  @override
  String get aiChatErrorMessage =>
      'დაფიქსირდა შეცდომა. გთხოვთ, სცადოთ ხელახლა.';

  @override
  String aiChatQuotaCounter(int used, int limit) {
    return 'დღეს: $used/$limit შეტყობინება';
  }

  @override
  String aiChatQuotaReached(int limit) {
    return 'დღევანდელი $limit შეტყობინება ამოიწურა. ახალს შუაღამის შემდეგ გაგზავნით. მაგიდის დაჯავშნა რესტორნის ბარათიდან კვლავ შესაძლებელია.';
  }

  @override
  String get aiChatQuotaReachedHint => 'დღიური ლიმიტი ამოიწურა';

  @override
  String get aiChatLoadConversationFailed =>
      'ამ მიმოწერის ჩატვირთვა ვერ მოხერხდა.';

  @override
  String get chatDeleteFailed => 'ჩატის წაშლა ვერ მოხერხდა.';

  @override
  String get chatsLoadFailed => 'ჩატების ჩატვირთვა ვერ მოხერხდა.';

  @override
  String get previousChatsTooltip => 'წინა ჩატები';

  @override
  String get bookingsLoadFailed => 'ჯავშნების ჩატვირთვა ვერ მოხერხდა.';

  @override
  String get bookingErrorNotLoggedIn =>
      'მაგიდის დასაჯავშნად გაიარეთ ავტორიზაცია.';

  @override
  String get bookingErrorSlotTaken =>
      'ეს მაგიდა ამ დროს უკვე დაკავებულია. აირჩიეთ სხვა დრო ან მაგიდა.';

  @override
  String get bookingErrorRateLimited =>
      'ძალიან ბევრი მოთხოვნაა. გთხოვთ, დაელოდოთ რამდენიმე წუთი და სცადოთ ხელახლა.';

  @override
  String get bookingErrorGeneric =>
      'ჯავშნის გაგზავნა ვერ მოხერხდა. სცადეთ ხელახლა.';

  @override
  String get seatMapFormText =>
      'უთხარით Booki AI-ს, რამდენი ხართ და როდის გსურთ მოსვლა, და ის იპოვის შესაფერის მაგიდას. აქვე შეგიძლიათ ნახოთ ადგილების რუკაც.';

  @override
  String get copyConversationTooltip => 'მიმოწერის კოპირება';

  @override
  String get chatCopied => 'მიმოწერა დაკოპირდა';

  @override
  String get chatSpeakerYou => 'თქვენ';

  @override
  String get authErrorAccountUsesGoogle =>
      'ეს ელფოსტა რეგისტრირებულია Google-ით. გამოიყენეთ „Google-ით გაგრძელება“.';

  @override
  String get authErrorAccountUsesOtherProvider =>
      'ეს ელფოსტა დარეგისტრირებულია ავტორიზაციის სხვა მეთოდით.';

  @override
  String get authErrorAccountExists =>
      'ამ ელფოსტით ანგარიში უკვე არსებობს. გაიარეთ ავტორიზაცია.';

  @override
  String get authErrorGoogleNotConfigured =>
      'Google ავტორიზაცია დროებით მიუწვდომელია. გამოიყენეთ ელფოსტა.';

  @override
  String get authErrorGoogleFailed =>
      'Google-ით ავტორიზაცია ვერ მოხერხდა. სცადეთ ხელახლა.';

  @override
  String get bookingErrorPhoneRequired =>
      'დაჯავშნამდე დაამატეთ ტელეფონის ნომერი პროფილში.';

  @override
  String get bookingErrorVenueClosed =>
      'ეს ადგილი დღეს დახურულია. გთხოვთ, აირჩიოთ სხვა ადგილი.';

  @override
  String get bookingErrorActiveLimit =>
      'თქვენ უკვე გაქვთ 5 აქტიური ჯავშანი. ახლის გასაკეთებლად გააუქმეთ ერთ-ერთი ან დაელოდეთ მის დასრულებას.';

  @override
  String get bookingErrorOutsideHours =>
      'ეს ადგილი ამ დროს ჯავშნებს არ იღებს. გთხოვთ, აირჩიოთ უფრო ადრეული დრო.';

  @override
  String get bookingErrorVenueInactive =>
      'ეს ადგილი ამჟამად ჯავშნებს არ იღებს.';

  @override
  String get bookingErrorFoodOrder =>
      'მაგიდის მოთხოვნა გაიგზავნა, მაგრამ საკვების შეკვეთა ვერ შეინახა. შეგიძლიათ ხელახლა დაამატოთ ჯავშნიდან.';

  @override
  String bookingErrorDishesUnavailable(String dishes) {
    return '$dishes დღეს აღარ არის ხელმისაწვდომი და ამოიშალა თქვენი შეკვეთიდან. გადახედეთ შეკვეთას და ხელახლა გაგზავნეთ მოთხოვნა.';
  }

  @override
  String get bookingErrorSomeDishesUnavailable =>
      'თქვენი შეკვეთის ნაწილი დღეს აღარ არის ხელმისაწვდომი. გადახედეთ შეკვეთას და ხელახლა გაგზავნეთ მოთხოვნა.';

  @override
  String get dishUnavailableToday => 'დღეს მიუწვდომელია';

  @override
  String dishesRemovedFromCart(String dishes) {
    return '$dishes ახლახან მიუწვდომელი გახდა და ამოიშალა თქვენი შეკვეთიდან';
  }

  @override
  String get completeProfileTitle => 'ბოლო ნაბიჯი';

  @override
  String get completeProfileSubtitle =>
      'დაამატეთ მობილურის ნომერი, რომ რესტორანმა შეძლოს დაკავშირება ჯავშანთან დაკავშირებით.';

  @override
  String get completeProfileContinue => 'გაგრძელება';

  @override
  String get completeProfileSaveFailed =>
      'მონაცემების შენახვა ვერ მოხერხდა. სცადეთ ხელახლა.';

  @override
  String get loadErrorOfflineTitle => 'ინტერნეტი არ არის';

  @override
  String get loadErrorOfflineBody =>
      'ჩასატვირთად დაუკავშირდით ინტერნეტს. უკვე გახსნილი გვერდები ოფლაინ რეჟიმშიც იმუშავებს.';

  @override
  String get loadErrorTitle => 'ჩატვირთვა ვერ მოხერხდა';

  @override
  String get loadErrorBody => 'დაფიქსირდა შეცდომა. გთხოვთ, სცადოთ ხელახლა.';

  @override
  String get loadErrorRetry => 'ხელახლა სცადეთ';

  @override
  String get navHome => 'მთავარი';

  @override
  String get categoryRestaurantsCafesTitle => 'რესტორნები და კაფეები';

  @override
  String get categoryRestaurantsCafesSubtitle =>
      'ქართული სამზარეულო, ყავა, ბრანჩი და სხვა';

  @override
  String get cuisineAsian => 'აზიური';

  @override
  String get cuisineBakeryDesserts => 'საცხობი და დესერტები';

  @override
  String get cuisineBbq => 'BBQ';

  @override
  String get cuisineBurgers => 'ბურგერები';

  @override
  String get cuisineFastFood => 'სწრაფი კვება';

  @override
  String get cuisineFusion => 'ფიუჟენი';

  @override
  String get cuisineGeorgian => 'ქართული';

  @override
  String get cuisineItalian => 'იტალიური';

  @override
  String get cuisineMediterranean => 'ხმელთაშუა ზღვის';

  @override
  String get cuisinePizza => 'პიცა';

  @override
  String get cuisineSeafood => 'ზღვის პროდუქტები';

  @override
  String get cuisineSushi => 'სუში';

  @override
  String get cuisineVegan => 'ვეგანური';

  @override
  String get cuisinesLoadFailed => 'სამზარეულოების ჩატვირთვა ვერ მოხერხდა';

  @override
  String get openNowLabel => 'ახლა ღიაა';

  @override
  String get closedLabel => 'დახურულია';

  @override
  String opensTodayAt(String time) {
    return 'გაიხსნება დღეს $time-ზე';
  }

  @override
  String opensTomorrowAt(String time) {
    return 'გაიხსნება ხვალ $time-ზე';
  }

  @override
  String opensOnDayAt(String day, String time) {
    return 'გაიხსნება $day $time-ზე';
  }

  @override
  String get weekdayOnSunday => 'კვირას';

  @override
  String get weekdayOnMonday => 'ორშაბათს';

  @override
  String get weekdayOnTuesday => 'სამშაბათს';

  @override
  String get weekdayOnWednesday => 'ოთხშაბათს';

  @override
  String get weekdayOnThursday => 'ხუთშაბათს';

  @override
  String get weekdayOnFriday => 'პარასკევს';

  @override
  String get weekdayOnSaturday => 'შაბათს';

  @override
  String get ratingNew => 'ახალი';

  @override
  String ratingWithReviewCount(String rating, int count) {
    return '$rating ($count შეფასება)';
  }

  @override
  String get changeLanguageTooltip => 'ენის შეცვლა';

  @override
  String get fieldNotSet => 'მითითებული არ არის';

  @override
  String fieldTooLong(String field, int max) {
    return 'ველი „$field“ უნდა შეიცავდეს არაუმეტეს $max სიმბოლოს';
  }

  @override
  String fieldUpdateFailed(String field) {
    return 'ველის „$field“ განახლება ვერ მოხერხდა';
  }

  @override
  String get accountSectionTitle => 'ანგარიში';

  @override
  String get addFirstNameHint => 'დაამატეთ სახელი';

  @override
  String get addLastNameHint => 'დაამატეთ გვარი';

  @override
  String get usernameLabel => 'მომხმარებლის სახელი';

  @override
  String get chooseUsernameHint => 'აირჩიეთ მომხმარებლის სახელი';

  @override
  String get usernameRules => 'გამოიყენეთ 3-დან 32-მდე ასო, ციფრი ან _';

  @override
  String get usernameTaken => 'ეს მომხმარებლის სახელი უკვე დაკავებულია';

  @override
  String get addPhoneNumberHint => 'დაამატეთ ტელეფონის ნომერი';

  @override
  String get addYourNameHint => 'დაამატეთ სახელი';

  @override
  String get showMyNameAs => 'ჩემი სახელის ჩვენება';

  @override
  String get fullNameOption => 'სრული სახელი';

  @override
  String get addUsernameFirst => 'ჯერ დაამატეთ მომხმარებლის სახელი';

  @override
  String get nameDisplayHint =>
      'ამ სახელს რესტორნები დაინახავენ დაჯავშნისას და ის გამოჩნდება თქვენს შეფასებებთან.';

  @override
  String get deleteAccount => 'ანგარიშის წაშლა';

  @override
  String get deleteAccountWarning =>
      'ეს სამუდამოდ წაშლის თქვენს ანგარიშს, მათ შორის პროფილსა და ყველა შეფასებას. მოქმედების გაუქმება შეუძლებელია.';

  @override
  String get deleteAccountConfirmPhrase => 'წაშალე ჩემი ანგარიში';

  @override
  String deleteAccountTypeToConfirm(String phrase) {
    return 'დასადასტურებლად ჩაწერეთ „$phrase“.';
  }

  @override
  String get genericErrorTryAgain =>
      'დაფიქსირდა შეცდომა. გთხოვთ, სცადოთ ხელახლა.';

  @override
  String get authErrorOffline =>
      'ინტერნეტთან კავშირი არ არის. შეამოწმეთ კავშირი და სცადეთ ხელახლა.';

  @override
  String get authErrorInvalidCredentials => 'ელფოსტა ან პაროლი არასწორია.';

  @override
  String get authErrorEmailNotConfirmed =>
      'ჯერ დაადასტურეთ ელფოსტა. შეამოწმეთ შემოსული წერილები.';

  @override
  String get authErrorWeakPassword =>
      'პაროლი ძალიან სუსტია. აირჩიეთ უფრო რთული პაროლი.';

  @override
  String get authErrorRateLimited =>
      'ძალიან ბევრი მცდელობაა. დაელოდეთ ცოტა ხანს და სცადეთ ხელახლა.';

  @override
  String get authErrorCodeExpired =>
      'კოდი არასწორია ან მას ვადა გაუვიდა. მოითხოვეთ ახალი კოდი.';

  @override
  String get authErrorSamePassword =>
      'ახალი პაროლი უნდა განსხვავდებოდეს ძველისგან.';

  @override
  String get authErrorGoogleCancelled => 'Google-ით ავტორიზაცია გაუქმდა.';

  @override
  String get reviewsTitle => 'შეფასებები';

  @override
  String get writeReview => 'შეფასების დაწერა';

  @override
  String get editYourReview => 'შეფასების რედაქტირება';

  @override
  String get noReviewsBeFirst => 'შეფასებები ჯერ არ არის. იყავით პირველი!';

  @override
  String get noReviewsYet => 'შეფასებები ჯერ არ არის';

  @override
  String get editAction => 'რედაქტირება';

  @override
  String get readMore => 'მეტის ნახვა';

  @override
  String get showLess => 'ნაკლების ჩვენება';

  @override
  String get deleteReviewTitle => 'წავშალოთ შეფასება?';

  @override
  String get deleteReviewMessage =>
      'თქვენი შეფასება სამუდამოდ წაიშლება. მოქმედების გაუქმება შეუძლებელია.';

  @override
  String get reviewDeleted => 'შეფასება წაიშალა';

  @override
  String get reviewDeleteFailed => 'შეფასების წაშლა ვერ მოხერხდა';

  @override
  String get reviewRatingRequired =>
      'გასაგრძელებლად აირჩიეთ ვარსკვლავების რაოდენობა';

  @override
  String get reviewUpdated => 'შეფასება განახლდა';

  @override
  String get reviewThanks => 'გმადლობთ შეფასებისთვის!';

  @override
  String get reviewSubmitFailed => 'შეფასების გაგზავნა ვერ მოხერხდა';

  @override
  String get reviewCommentHint => 'რა მოგეწონათ ყველაზე მეტად?';

  @override
  String get postAnonymously => 'ანონიმურად გამოქვეყნება';

  @override
  String get postAnonymouslyHint =>
      'თქვენი სახელი ამ შეფასებასთან არ გამოჩნდება';

  @override
  String get updateReview => 'შეფასების განახლება';

  @override
  String get submitReview => 'შეფასების გაგზავნა';

  @override
  String get tabOverview => 'მიმოხილვა';

  @override
  String get tabMenu => 'მენიუ';

  @override
  String get socialsTitle => 'სოციალური ქსელები';

  @override
  String get noMenuYet => 'მენიუ ჯერ არ არის';

  @override
  String get menuLoadFailed => 'მენიუს ჩატვირთვა ვერ მოხერხდა';

  @override
  String get highlightsTitle => 'გამორჩეული კადრები';

  @override
  String get mediaExterior => 'ექსტერიერი';

  @override
  String get mediaInterior => 'ინტერიერი';

  @override
  String get locationTitle => 'მდებარეობა';

  @override
  String get dishCategoryOther => 'სხვა';

  @override
  String prepMinutes(int minutes) {
    return '~$minutes წთ';
  }

  @override
  String get websiteLabel => 'ვებსაიტი';

  @override
  String get mapCreditsLabel => 'რუკის მონაცემების წყაროები';

  @override
  String get viewDetails => 'დეტალების ნახვა';

  @override
  String get findingPlaces => 'ადგილების ძიება…';

  @override
  String get placesNearYou => 'ადგილები თქვენთან ახლოს';

  @override
  String placesCount(int count) {
    return '$count ადგილი';
  }

  @override
  String get openFullMap => 'რუკის სრულად გახსნა';

  @override
  String get myLocation => 'ჩემი მდებარეობა';

  @override
  String get filtersTitle => 'ფილტრები';

  @override
  String get resetFilters => 'გასუფთავება';

  @override
  String get sortByLabel => 'დალაგება';

  @override
  String get sortRecommended => 'რეკომენდებული';

  @override
  String get sortHighestRated => 'მაღალი შეფასებით';

  @override
  String get sortPriceLowToHigh => 'ფასი: ზრდადობით';

  @override
  String get sortPriceHighToLow => 'ფასი: კლებადობით';

  @override
  String get pricePerPerson => 'ფასი ერთ ადამიანზე';

  @override
  String priceUnderGel(int amount) {
    return '$amount ₾-მდე';
  }

  @override
  String get cuisineAndDistrict => 'სამზარეულო და უბანი';

  @override
  String get filterCuisine => 'სამზარეულო';

  @override
  String get filterDistrict => 'უბანი';

  @override
  String get showResults => 'შედეგების ჩვენება';

  @override
  String hourlyRateRange(String min, String max) {
    return 'საათის ფასი: $min-დან $max-მდე';
  }

  @override
  String get noVenuesYet => 'ობიექტები ჯერ არ არის';

  @override
  String get notifRemindersChannelName => 'ჯავშნის შეხსენებები';

  @override
  String get notifRemindersChannelDescription =>
      'ჯავშნამდე ერთი საათით ადრე გეკითხებათ, ისევ აპირებთ თუ არა მოსვლას';

  @override
  String get notifUpdatesChannelName => 'ჯავშნის განახლებები';

  @override
  String get notifUpdatesChannelDescription =>
      'როცა ჯავშნის მოთხოვნა დადასტურდება ან უარყოფილი იქნება';

  @override
  String get emailConfirmedWelcome =>
      'ელფოსტა დადასტურებულია! კეთილი იყოს თქვენი მობრძანება Booki-ში.';

  @override
  String get emailConfirmedLogIn =>
      'ელფოსტა დადასტურებულია. გასაგრძელებლად გაიარეთ ავტორიზაცია.';

  @override
  String get emailLinkExpired =>
      'დადასტურების ბმულს ვადა გაუვიდა ან უკვე გამოყენებულია. სცადეთ ავტორიზაცია.';
}
