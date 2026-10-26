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
  String get loginSubtitle =>
      'Reserve tables at the city\'s best restaurants. BookiAI takes care of the details.';

  @override
  String get signUpSubtitle =>
      'Just an email and a password. That\'s all it takes.';

  @override
  String get orContinueWith => 'or continue with';

  @override
  String get orDivider => 'Or';

  @override
  String get rememberMe => 'Remember me';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get continueWithFacebook => 'Continue with Facebook';

  @override
  String get interestsTitle => 'What do you love to eat?';

  @override
  String get interestsSubtitle =>
      'Pick a few and we\'ll tailor your home feed and BookiAI\'s picks. You can always change this later.';

  @override
  String get interestsSkip => 'Skip for now';

  @override
  String get interestsContinue => 'Continue';

  @override
  String get interestsSave => 'Save';

  @override
  String interestsSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get changeInterests => 'Edit your taste';

  @override
  String get homeForYouTitle => 'For you';

  @override
  String get homeTryNewTitle => 'Try something new';

  @override
  String get homeTryNewSubtitle =>
      'A little outside your usual picks, but worth a shot.';

  @override
  String get homePickInterestsPrompt => 'Tell us what you like';

  @override
  String get homePickInterestsSubtitle =>
      'Pick a few cuisines so we can tailor what shows up here.';

  @override
  String get addToFavorites => 'Save';

  @override
  String get removeFromFavorites => 'Remove from favorites';

  @override
  String get favoritesTitle => 'Favorites';

  @override
  String get favoritesEmptyTitle => 'No favorites yet';

  @override
  String get favoritesEmptyMessage =>
      'Save venues you love and they\'ll show up here.';

  @override
  String get favoritesCardClosedLabel => 'Currently closed';

  @override
  String get bookingsPageTitle => 'Bookings';

  @override
  String get currentBookingsSectionTitle => 'Currently booked';

  @override
  String get noCurrentBookingMessage => 'No active reservation right now.';

  @override
  String get pastBookingsSectionTitle => 'Previous bookings';

  @override
  String get noPastBookingsMessage =>
      'Your past reservations will show up here.';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get logIn => 'Log in';

  @override
  String get sessionExpiredMessage =>
      'Your session has expired. Please log in again.';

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
  String get firstName => 'First name';

  @override
  String get lastName => 'Last name';

  @override
  String get firstNameRequired => 'First name is required';

  @override
  String get lastNameRequired => 'Last name is required';

  @override
  String get phoneNumber => 'Mobile phone';

  @override
  String get phoneHint => '5XX XXX XXX';

  @override
  String get phoneRequired => 'Mobile phone is required';

  @override
  String get phoneInvalid => 'Enter a valid mobile number';

  @override
  String get authPromptCreateAccount => 'Create account';

  @override
  String get authPromptNotNow => 'Not now';

  @override
  String get authPromptBookTitle => 'Sign in to book a table';

  @override
  String get authPromptBookBody =>
      'Create a free account to reserve tables, pre-order food and get a reminder before you go.';

  @override
  String get authPromptAiTitle => 'Sign in to chat with Booki AI';

  @override
  String get authPromptAiBody =>
      'Booki AI remembers your conversations and can book the table it finds for you.';

  @override
  String get authPromptFavoriteTitle => 'Save places you love';

  @override
  String get authPromptFavoriteBody =>
      'Create an account to keep your favorite restaurants in one place, on any device.';

  @override
  String get authPromptReviewTitle => 'Sign in to write a review';

  @override
  String get authPromptReviewBody =>
      'Share your experience so other diners know what to expect.';

  @override
  String get authPromptInterestsTitle => 'Personalize your picks';

  @override
  String get authPromptInterestsBody =>
      'Tell us what you like to eat and we\'ll show those places first.';

  @override
  String get authPromptBookingsTitle => 'Your bookings live here';

  @override
  String get authPromptBookingsBody =>
      'Sign in to see upcoming reservations, get reminders and manage changes.';

  @override
  String get authPromptFavoritesTabTitle => 'Your favorites live here';

  @override
  String get authPromptFavoritesTabBody =>
      'Sign in to save restaurants and find them again in one tap.';

  @override
  String get authPromptAccountTitle => 'Your Booki account';

  @override
  String get authPromptAccountBody =>
      'Sign in to manage your profile, name and phone number.';

  @override
  String get homeGuestTitle => 'Welcome to Booki';

  @override
  String get homeGuestBody =>
      'Sign in to book tables, save favorites and chat with Booki AI.';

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
  String get haptics => 'Haptics';

  @override
  String get hapticFeedback => 'Haptic feedback';

  @override
  String get logOut => 'Log out';

  @override
  String get aiGreeting =>
      'Hi! I\'m Booki\'s assistant. Tell me what you\'re in the mood for (cuisine, budget, party size, neighborhood), and I\'ll find the best spots, then help you book a table right here in chat.';

  @override
  String get aiInputHint => 'Message Booki AI';

  @override
  String get aiHomeInputPlaceholder => 'Ask Booki AI anything...';

  @override
  String get aiHomeTip => 'Tap to start chatting';

  @override
  String get aiChatLauncherPrompt =>
      'Need help? Ask Booki AI whenever you\'re stuck.';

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
  String get chatHistoryTitle => 'Chats';

  @override
  String get newChat => 'New chat';

  @override
  String get noChatsYet => 'No previous chats yet';

  @override
  String get noChatsYetHint =>
      'Start a conversation with Booki AI and it\'ll show up here.';

  @override
  String get chatTimeJustNow => 'Just now';

  @override
  String chatTimeMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String chatTimeHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String chatTimeDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get aiHomeDescription =>
      'Tell Booki AI what you\'re craving, your budget, or who you\'re with, and we\'ll find the perfect spot for you.';

  @override
  String get aiTryAsking => 'Try asking';

  @override
  String get aiSamplePrompt1 =>
      'Find me the best place nearby for burgers, we have a company of 3';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get forgotPasswordTitle => 'Forgot password';

  @override
  String get forgotPasswordDescription =>
      'Enter your email and we\'ll send you a code to reset your password.';

  @override
  String get sendResetCode => 'Send code';

  @override
  String get resetCodeSentMessage => 'We\'ve sent a code to your email.';

  @override
  String get resetPasswordTitle => 'Reset password';

  @override
  String resetPasswordDescription(String email) {
    return 'Enter the code we sent to $email and choose a new password.';
  }

  @override
  String get verificationCode => 'Verification code';

  @override
  String get verificationCodeRequired => 'Enter the code we sent you';

  @override
  String get verificationCodeInvalid => 'Enter the 6-digit code';

  @override
  String get newPassword => 'New password';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get confirmPasswordRequired => 'Please confirm your password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get resetPasswordButton => 'Reset password';

  @override
  String get resendCode => 'Resend code';

  @override
  String get passwordResetSuccess => 'Password updated. Please log in.';

  @override
  String get backToLogin => 'Back to login';

  @override
  String get chatHelpTitle => 'How to use Booki AI';

  @override
  String get chatHelpIntro =>
      'Just tell me what you\'re looking for: cuisine, budget, how many people, or the neighborhood you\'re in.';

  @override
  String get chatHelpExamplesLabel => 'Try tapping one to get started';

  @override
  String get chatHelpExample1 => 'Best burgers nearby for 3 people';

  @override
  String get chatHelpExample2 => 'Best sushi place in Vake';

  @override
  String get chatHelpExample3 => 'Romantic dinner with my partner';

  @override
  String get chatHelpOutro =>
      'Tap any suggested place to see more details, get directions, or check how far it is from you. You can keep chatting anytime to refine your search.';

  @override
  String get gotIt => 'Got it';

  @override
  String get directionsDialogTitle => 'Get directions';

  @override
  String get directionsDialogSubtitle => 'Choose a maps app';

  @override
  String get googleMapsLabel => 'Google Maps';

  @override
  String get appleMapsLabel => 'Apple Maps';

  @override
  String directionsLaunchError(String error) {
    return 'Could not open navigation: $error';
  }

  @override
  String get venueSearchHint => 'Search venues or dishes...';

  @override
  String get venueEmptyResults => 'No venues match your filters';

  @override
  String venueLoadError(String error) {
    return 'Failed to load venues: $error';
  }

  @override
  String get quickFilterTopRated => 'Top rated';

  @override
  String get menuSearchHint => 'Search this menu...';

  @override
  String get menuSearchEmpty => 'No dishes match your search';

  @override
  String venueCardMoreDishes(int count) {
    return '+$count more';
  }

  @override
  String get bookATable => 'Book a table';

  @override
  String get seeFullDetails => 'See full details';

  @override
  String bookingScreenTitle(String venueTitle) {
    return 'Book a table · $venueTitle';
  }

  @override
  String get noBookableSeatsYet => 'No bookable seats yet';

  @override
  String get filterBySeatingLabel => 'Filter by seating';

  @override
  String get seatFilterAllOption => 'All';

  @override
  String get noSeatsMatchFilterMessage => 'No seats match this filter';

  @override
  String failedToLoadSeats(String error) {
    return 'Failed to load seats: $error';
  }

  @override
  String floorLabel(String floor) {
    return 'Floor $floor';
  }

  @override
  String get otherFloorLabel => 'Other';

  @override
  String get outdoorLabel => 'Outdoor';

  @override
  String get seatTypeIndoor => 'Indoor';

  @override
  String get seatTypeWindow => 'Window';

  @override
  String get seatTypeTv => 'TV';

  @override
  String get seatTypePrivateRoom => 'Private Room';

  @override
  String get seatTypeBarCounter => 'Bar Counter';

  @override
  String get seatStatusFree => 'Free';

  @override
  String get seatStatusBooked => 'Booked';

  @override
  String get seatStatusOccupied => 'Occupied';

  @override
  String get seatStatusBlocked => 'Blocked';

  @override
  String get seatDefaultName => 'Seat';

  @override
  String seatCapacityRange(int min, int max) {
    return '$min-$max seats';
  }

  @override
  String seatUnavailableMessage(String status) {
    return 'This seat is currently $status and can\'t be booked right now.';
  }

  @override
  String get seatReservedTimesTitle => 'This seat is reserved at these times';

  @override
  String get seatMaybeStillBookableHint =>
      'This seat may still have open times today. Tap to check';

  @override
  String get partySizeLabel => 'Party size';

  @override
  String get whenLabel => 'When';

  @override
  String get nowLabel => 'Now';

  @override
  String get pickATimeLabel => 'Pick a time';

  @override
  String todayAt(String time) {
    return 'Today $time';
  }

  @override
  String bookingWindowCaption(String time) {
    return 'Today only, bookable until $time';
  }

  @override
  String get bookingClosedTodayTitle => 'Booking closed for today';

  @override
  String bookingClosedAllDaySubtitle(String venueTitle) {
    return '$venueTitle isn\'t taking bookings today.';
  }

  @override
  String bookingClosedTooCloseSubtitle(String venueTitle, String closeTime) {
    return '$venueTitle closes at $closeTime today. Bookings close 1 hour before closing.';
  }

  @override
  String get requestThisSeatButton => 'Request this seat';

  @override
  String get addFoodToBookingLabel => 'Add food to your booking?';

  @override
  String get addDishesFromMenuButton => 'Add dishes from the menu';

  @override
  String foodOrderSummaryLabel(int count, String total) {
    return '$count added · $total GEL';
  }

  @override
  String get editFoodOrderButton => 'Edit';

  @override
  String orderedDishesSummary(int count, String total) {
    return 'Ordered: $count · $total GEL';
  }

  @override
  String get addToOrderButton => 'Add to order';

  @override
  String get yourOrderTitle => 'Your order';

  @override
  String get cartEmptyMessage =>
      'Nothing added yet. Tap + on a dish in the menu to add it here.';

  @override
  String get orderTotalLabel => 'Total';

  @override
  String get cartDoneButton => 'Done';

  @override
  String dishPriceEachLabel(String price) {
    return '$price GEL each';
  }

  @override
  String foodOrderCountLabel(int count) {
    return '$count added';
  }

  @override
  String viewOrderButton(String total) {
    return '$total GEL · View order';
  }

  @override
  String get reviewBookingTitle => 'Review your booking';

  @override
  String get reviewBookingWhereLabel => 'Where';

  @override
  String get reviewFoodOrderLabel => 'Food order';

  @override
  String get reviewNoFoodAddedMessage => 'No food added, just the table';

  @override
  String get reviewBackButton => 'Back';

  @override
  String get confirmBookingButton => 'Confirm booking';

  @override
  String get aiSeatSuggestionLabel => 'Suggested table';

  @override
  String get aiSeatSuggestionButton => 'Review & book';

  @override
  String get browseAllSeatsButton => 'Find seat myself';

  @override
  String get seatPhotosTitle => 'Photos';

  @override
  String viewSeatPhotosButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'View $count photos',
      one: 'View photo',
    );
    return '$_temp0';
  }

  @override
  String get bookingRequestPlaceholderText =>
      'Your booking request will appear in the Bookings section.';

  @override
  String get visitBookingsButton => 'Visit';

  @override
  String seatMapLinkText(String venue) {
    return 'See every table at $venue and pick a time yourself.';
  }

  @override
  String get openSeatMapButton => 'Open seat map';

  @override
  String bookingConfirmedMessage(String seat) {
    return 'Confirmed! $seat is booked.';
  }

  @override
  String get bookingDeclinedMessage =>
      'Declined: the venue couldn\'t accommodate this request.';

  @override
  String get bookingDeniedDialogTitle => 'Booking request denied';

  @override
  String get bookingDeniedGenericMessage => 'Your booking request was denied.';

  @override
  String bookingDeniedFoodUnavailableMessage(String dishes) {
    return 'Your request was denied because $dishes was unavailable.';
  }

  @override
  String get bookingDeniedSeatConflictMessage =>
      'This place got already reserved.';

  @override
  String get tryAnotherOptionButton => 'Try another option';

  @override
  String get okButton => 'OK';

  @override
  String seatPendingLabel(String time) {
    return 'Reserving for $time';
  }

  @override
  String get seatPendingNotice =>
      'Someone else already requested this seat for around this time, but you can still pick a different time.';

  @override
  String get seatReservedSlotLabel => 'Reserved';

  @override
  String get seatSlotUnavailableMessage =>
      'That time isn\'t available for this seat. Please pick another.';

  @override
  String get noAvailableTimesTodayMessage =>
      'No available times left for this seat today.';

  @override
  String bookingCompletedMessage(String seat) {
    return '$seat is complete.';
  }

  @override
  String get bookingPendingMessage =>
      'Request sent. Waiting for the venue to respond...';

  @override
  String get yourBookingTitle => 'You booked this seat';

  @override
  String yourBookingSubtitle(int partySize, String time, String status) {
    return 'Party of $partySize · $time · $status';
  }

  @override
  String get bookingStatusConfirmed => 'Confirmed';

  @override
  String get bookingStatusDeclined => 'Declined';

  @override
  String get bookingStatusCompleted => 'Completed';

  @override
  String get bookingStatusPending => 'Pending';

  @override
  String get bookingStatusExpired => 'Expired';

  @override
  String get yourBookingsSectionTitle => 'Your bookings';

  @override
  String get noBookingsYetMessage => 'You haven\'t reserved anything yet';

  @override
  String get reservedByYouLabel => 'Reserved by you';

  @override
  String get cancelBookingRequestTitle => 'Cancel this booking request?';

  @override
  String get removeBookingTitle => 'Remove this booking?';

  @override
  String get cancelBookingRequestMessage =>
      'The venue hasn\'t responded yet, so you can still cancel your request.';

  @override
  String get removeBookingMessage =>
      'This just clears it from your list, since it\'s already over.';

  @override
  String get keepItButton => 'Keep it';

  @override
  String get cancelRequestButton => 'Cancel request';

  @override
  String get removeButton => 'Remove';

  @override
  String get clearAllButton => 'Clear all';

  @override
  String get clearAllBookingsTitle => 'Clear all previous bookings?';

  @override
  String get clearAllBookingsMessage =>
      'This removes every previous booking from your list. This can\'t be undone.';

  @override
  String bookingCardSubtitle(String seatName, int partySize) {
    return '$seatName · Party of $partySize';
  }

  @override
  String feedbackSheetTitle(String venueTitle) {
    return 'How was your visit to $venueTitle?';
  }

  @override
  String get feedbackVenueRatingLabel => 'Rate the venue';

  @override
  String get feedbackAiRatingLabel => 'How good was the AI\'s suggestion?';

  @override
  String get feedbackAiRatingHint => '1 = not helpful · 10 = perfect match';

  @override
  String get feedbackNotesHint => 'Any notes? (optional)';

  @override
  String get feedbackSkipButton => 'Skip';

  @override
  String get feedbackSubmitButton => 'Submit';

  @override
  String get feedbackThankYouMessage => 'Thanks for the feedback!';

  @override
  String get feedbackRatingRequiredMessage => 'Please rate the venue first';

  @override
  String get feedbackSubmitFailedMessage =>
      'Couldn\'t submit your feedback. Please try again';

  @override
  String get cancelBookingFailedMessage =>
      'Couldn\'t cancel your booking. Please try again';

  @override
  String get randomizerHomeTitle => 'Feeling lucky?';

  @override
  String get randomizerHomeSubtitle => 'Ask BookiAI to surprise you';

  @override
  String get randomizerTooltip => 'Surprise me';

  @override
  String get directionsTooltip => 'Directions';

  @override
  String get bookButtonLabel => 'Book';

  @override
  String get randomizerSheetTitle => 'Randomizer';

  @override
  String get randomizerSheetSubtitle =>
      'BookiAI picks: tell it what you\'re in the mood for';

  @override
  String get randomizerHelpVenue =>
      'BookiAI picks a restaurant for you and tells you what to eat there. Narrow it down by cuisine and location, or keep “Something different” to discover somewhere new.';

  @override
  String get randomizerHelpFood =>
      'Already know where you\'re going? Pick the venue and BookiAI chooses what you should order.';

  @override
  String get randomizerHowItWorks => 'How it works';

  @override
  String get randomizerModeVenue => 'Venue';

  @override
  String get randomizerModeFood => 'Food';

  @override
  String get randomizerCuisineSectionLabel => 'Cuisine';

  @override
  String get randomizerCuisineMyInterests => 'My interests';

  @override
  String get randomizerCuisineOther => 'Something different';

  @override
  String get randomizerCuisineSelect => 'Choose cuisines';

  @override
  String get randomizerNoInterestsHint =>
      'You haven\'t picked any cuisine interests yet, so this matches any cuisine.';

  @override
  String get randomizerDistrictLabel => 'Location';

  @override
  String get randomizerAnyDistrict => 'Anywhere';

  @override
  String get randomizerSearchHint => 'Search venues by name...';

  @override
  String get randomizerSearchEmptyMessage => 'No venues found';

  @override
  String get randomizerChangeVenueButton => 'Change';

  @override
  String get randomizerFoodPickVenueHint =>
      'Search for the venue you\'re heading to';

  @override
  String get randomizerRandomizeButton => 'Randomize';

  @override
  String get randomizerPromptVenueBase => 'Surprise me with a great restaurant';

  @override
  String get randomizerPromptCuisineInterests => 'that matches my usual taste';

  @override
  String get randomizerPromptCuisineOther =>
      'that\'s totally different from what I\'d usually pick';

  @override
  String randomizerPromptCuisineSelected(String cuisines) {
    return 'serving $cuisines';
  }

  @override
  String randomizerPromptDistricts(String districts) {
    return 'in $districts';
  }

  @override
  String get randomizerPromptJoinOr => 'or';

  @override
  String get randomizerPromptVenueFoodSuffix =>
      'Also tell me what I should eat there!';

  @override
  String randomizerPromptFoodAtVenue(String venueTitle) {
    return 'I\'m heading to $venueTitle. Surprise me with something good to eat there!';
  }

  @override
  String get onboardingWelcomeTitle => 'Welcome to Booki';

  @override
  String get onboardingWelcomeSubtitle => 'Your table, found in seconds.';

  @override
  String get onboardingAboutTitle => 'Great food, effortlessly found';

  @override
  String get onboardingAboutSubtitle =>
      'Booki brings restaurants, cafés, and your own AI concierge together in one place, so finding somewhere great to eat is never a chore.';

  @override
  String get onboardingSearchTitle => 'Just tell Booki AI';

  @override
  String get onboardingSearchSubtitle =>
      'Cuisine, budget, mood, or who you\'re with: describe what you\'re craving and Booki AI finds the spots that fit.';

  @override
  String get onboardingCatalogTitle => 'Browse & book in taps';

  @override
  String get onboardingCatalogSubtitle =>
      'Explore the full venue catalog and pick your own table, or just tell Booki AI you\'d like to reserve a seat, and it\'ll book it for you right there in the chat. No calls, no waiting.';

  @override
  String get onboardingGetStartedTitle => 'Ready when you are';

  @override
  String get onboardingGetStartedSubtitle =>
      'Create your account and start discovering your city\'s best tables.';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingGetStarted => 'Get started';

  @override
  String get replayOnboarding => 'Replay welcome tour';

  @override
  String get offersTitle => 'Offers';

  @override
  String get offersSearchHint => 'Search restaurants...';

  @override
  String get offersEmptyResults => 'No offers match your search';

  @override
  String offersLoadError(String error) {
    return 'Failed to load offers: $error';
  }

  @override
  String get offersFilterNearMe => 'Near me';

  @override
  String get offersFilterEndingSoon => 'Ending soon';

  @override
  String get offersFilterNew => 'New';

  @override
  String get offersFilterTopRated => 'Top rated';

  @override
  String get offersEndsToday => 'Ends today';

  @override
  String get offersEndsTomorrow => 'Ends tomorrow';

  @override
  String offersDaysLeft(int count) {
    return '$count days left';
  }

  @override
  String get offersNewBadge => 'New';

  @override
  String offersDistanceMeters(int meters) {
    return '$meters m away';
  }

  @override
  String offersDistanceKm(String km) {
    return '$km km away';
  }

  @override
  String get offersLocationUnavailable =>
      'Couldn\'t access your location. Check your location permissions and try again';

  @override
  String get offersSeeDetails => 'See details';

  @override
  String get offersHideDetails => 'Hide details';

  @override
  String get offersStartsLabel => 'Starts';

  @override
  String get offersEndsLabel => 'Ends';

  @override
  String get offersCategoryButtonRestaurant => 'Restaurant';

  @override
  String get offersCategoryButtonCafe => 'Cafe';

  @override
  String get offersCategoryButtonBar => 'Bar';

  @override
  String get offersCategoryButtonFastFood => 'Fast food';

  @override
  String get offersCategoryButtonBakery => 'Bakery';

  @override
  String get offersCategoryButtonGamingHub => 'Gaming hub';

  @override
  String reminderNotificationTitle(String venue) {
    return 'Still coming to $venue?';
  }

  @override
  String reminderNotificationBody(String seat, String time) {
    return '$seat is booked for you at $time. Tap to let the venue know you\'re on your way, or cancel if plans changed.';
  }

  @override
  String arrivalPromptTitle(String time) {
    return 'Still coming at $time?';
  }

  @override
  String arrivalPromptBody(String venue) {
    return 'Let $venue know you\'re on your way, or free the table if your plans changed.';
  }

  @override
  String get arrivalComingButton => 'I\'m coming';

  @override
  String get arrivalCancelButton => 'Cancel booking';

  @override
  String get arrivalConfirmedLabel => 'You confirmed you\'re coming';

  @override
  String get arrivalCancelConfirmTitle => 'Cancel this booking?';

  @override
  String get arrivalCancelConfirmMessage =>
      'Your table will be released for other guests. This can\'t be undone.';

  @override
  String get arrivalAnswerFailedMessage =>
      'Couldn\'t send your answer. Check your connection and try again.';

  @override
  String get bookingTimeLabel => 'Time';

  @override
  String get bookingGuestsLabel => 'Guests';

  @override
  String get bookingFoodLabel => 'Food';

  @override
  String get todayLabel => 'Today';

  @override
  String get noFoodOrderedLabel => 'None yet';

  @override
  String dishCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes',
      one: '1 dish',
    );
    return '$_temp0';
  }

  @override
  String priceGel(String amount) {
    return '$amount GEL';
  }

  @override
  String moreOrderItems(int count) {
    return '+$count more';
  }

  @override
  String get liveSeatingButton => 'Live seating';

  @override
  String get venuePageButton => 'Venue page';

  @override
  String get noFoodOrderedMessage =>
      'You haven\'t ordered any food for this booking.';

  @override
  String get aiRatingQuestion => 'How is Booki AI doing?';

  @override
  String get aiRatingBad => 'Bad';

  @override
  String get aiRatingFine => 'Fine';

  @override
  String get aiRatingGreat => 'Great';

  @override
  String get aiRatingDismiss => 'Not now';

  @override
  String get aiRatingThanks => 'Thanks for the feedback!';

  @override
  String get aiRatingThanksSubtitle => 'It helps us make Booki AI better.';

  @override
  String get bookFormTitle => 'Book a table';

  @override
  String get bookFormIntro =>
      'Tell Booki AI what you need and it will find the best free table for you. Fill in the required parts. You can leave anything optional blank.';

  @override
  String get bookFormRequired => 'Required';

  @override
  String get bookFormOptional => 'Optional';

  @override
  String get bookFormPartySize => 'How many people?';

  @override
  String get bookFormTime => 'When?';

  @override
  String get bookFormTimeHint => 'Bookings are for today.';

  @override
  String get bookFormNow => 'Now';

  @override
  String get bookFormOtherTime => 'Other time';

  @override
  String get bookFormTimeTooEarly => 'Pick a time later today.';

  @override
  String get bookFormSeating => 'Where would you like to sit?';

  @override
  String get bookFormSeatingHint =>
      'Leave blank and Booki AI picks the best fit.';

  @override
  String get bookFormNote => 'Anything else?';

  @override
  String get bookFormNoteHint => 'e.g. birthday, high chair, quiet corner';

  @override
  String get bookFormSubmit => 'Find my table';

  @override
  String get bookFormPickTimeFirst => 'Choose a time to continue';

  @override
  String get bookFormLiveSeats => 'View live seats';

  @override
  String bookFormMessage(String venue, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return 'Book a table at $venue for $_temp0';
  }

  @override
  String get bookFormMessageNow => ', as soon as possible';

  @override
  String bookFormMessageAt(String time) {
    return ', at $time';
  }

  @override
  String bookFormMessageSeat(String seat) {
    return ', seating: $seat';
  }

  @override
  String bookFormMessageNote(String note) {
    return '. Note: $note';
  }

  @override
  String get bookFormSeatingLoading => 'Checking which seating this venue has…';

  @override
  String bookFormSeatingOnly(String seat) {
    return 'All tables here are $seat.';
  }

  @override
  String get bookFormSeatingNone =>
      'Booki AI will pick the best free table here.';

  @override
  String bookFormSeatingNoFit(int count) {
    return 'No single table here seats $count, so Booki AI will find the closest fit.';
  }

  @override
  String get bookingStatusPendingTitle => 'Request sent';

  @override
  String bookingStatusPendingSubtitle(String venue) {
    return 'Waiting for $venue to confirm your table.';
  }

  @override
  String get bookingStatusPendingSubtitleGeneric =>
      'Waiting for the venue to confirm your table.';

  @override
  String get bookingStatusConfirmedTitle => 'Table confirmed';

  @override
  String bookingStatusConfirmedSubtitle(String seat) {
    return '$seat is reserved for you.';
  }

  @override
  String get bookingStatusDeclinedTitle => 'Request declined';

  @override
  String get bookingStatusDeclinedSubtitle =>
      'The venue couldn\'t take this booking. Try another time or table.';

  @override
  String get bookingStatusCompletedTitle => 'Visit completed';

  @override
  String get bookingStatusCompletedSubtitle => 'Thanks for dining with Booki.';

  @override
  String get aiChatErrorMessage =>
      'Sorry, something went wrong. Please try again.';

  @override
  String aiChatQuotaCounter(int used, int limit) {
    return '$used/$limit messages today';
  }

  @override
  String aiChatQuotaReached(int limit) {
    return 'You\'ve used all $limit messages for today. You can send more after midnight. Booking a table from a venue card still works.';
  }

  @override
  String get aiChatQuotaReachedHint => 'Daily limit reached';

  @override
  String get aiChatLoadConversationFailed =>
      'Couldn\'t load this conversation.';

  @override
  String get chatDeleteFailed => 'Couldn\'t delete the chat.';

  @override
  String get chatsLoadFailed => 'Couldn\'t load your chats.';

  @override
  String get previousChatsTooltip => 'Previous chats';

  @override
  String get bookingsLoadFailed => 'Couldn\'t load your bookings.';

  @override
  String get bookingErrorNotLoggedIn => 'Log in to book a table.';

  @override
  String get bookingErrorSlotTaken =>
      'That table is already booked around this time. Pick another time or table.';

  @override
  String get bookingErrorRateLimited =>
      'Too many booking requests. Please wait a few minutes and try again.';

  @override
  String get bookingErrorGeneric =>
      'Couldn\'t send your booking request. Please try again.';

  @override
  String get seatMapFormText =>
      'Tell Booki AI how many of you are coming and when, and it will find the right table. You can view the live seats from there too.';

  @override
  String get copyConversationTooltip => 'Copy conversation';

  @override
  String get chatCopied => 'Conversation copied';

  @override
  String get chatSpeakerYou => 'You';

  @override
  String get authErrorAccountUsesGoogle =>
      'This email is registered with Google. Use “Continue with Google” instead.';

  @override
  String get authErrorAccountUsesOtherProvider =>
      'This email is registered with a different sign-in method.';

  @override
  String get authErrorAccountExists =>
      'An account with this email already exists. Log in instead.';

  @override
  String get authErrorGoogleNotConfigured =>
      'Google sign-in isn\'t available right now. Please use your email.';

  @override
  String get authErrorGoogleFailed =>
      'Google sign-in failed. Please try again.';

  @override
  String get bookingErrorPhoneRequired =>
      'Add your mobile number to your profile before booking.';

  @override
  String get bookingErrorVenueClosed =>
      'This venue is closed today. Please choose another venue.';

  @override
  String get bookingErrorActiveLimit =>
      'You already have 5 active bookings. Cancel one or wait until one is over before booking another.';

  @override
  String get bookingErrorOutsideHours =>
      'This venue doesn\'t take bookings at that time. Please pick an earlier time.';

  @override
  String get bookingErrorVenueInactive =>
      'This venue isn\'t taking bookings right now.';

  @override
  String get bookingErrorFoodOrder =>
      'Your table request was sent, but the food order couldn\'t be saved. You can add it again from your booking.';

  @override
  String bookingErrorDishesUnavailable(String dishes) {
    return '$dishes is no longer available today and was removed from your order. Check your order and send the request again.';
  }

  @override
  String get bookingErrorSomeDishesUnavailable =>
      'Part of your order is no longer available today. Check your order and send the request again.';

  @override
  String get dishUnavailableToday => 'Unavailable today';

  @override
  String dishesRemovedFromCart(String dishes) {
    return '$dishes just became unavailable and was removed from your order';
  }

  @override
  String get completeProfileTitle => 'One last step';

  @override
  String get completeProfileSubtitle =>
      'Add your mobile number so venues can reach you about your bookings.';

  @override
  String get completeProfileContinue => 'Continue';

  @override
  String get completeProfileSaveFailed =>
      'Couldn\'t save your details. Please try again.';

  @override
  String get loadErrorOfflineTitle => 'You\'re offline';

  @override
  String get loadErrorOfflineBody =>
      'Connect to the internet to see this. Places you\'ve already opened still work offline.';

  @override
  String get loadErrorTitle => 'Couldn\'t load this';

  @override
  String get loadErrorBody =>
      'Something went wrong on our side. Please try again.';

  @override
  String get loadErrorRetry => 'Try again';

  @override
  String get navHome => 'Home';

  @override
  String get categoryRestaurantsCafesTitle => 'Restaurants & Cafes';

  @override
  String get categoryRestaurantsCafesSubtitle =>
      'Georgian cuisine, coffee, brunch & more';

  @override
  String get cuisineAsian => 'Asian';

  @override
  String get cuisineBakeryDesserts => 'Bakery & desserts';

  @override
  String get cuisineBbq => 'BBQ';

  @override
  String get cuisineBurgers => 'Burgers';

  @override
  String get cuisineFastFood => 'Fast food';

  @override
  String get cuisineFusion => 'Fusion';

  @override
  String get cuisineGeorgian => 'Georgian';

  @override
  String get cuisineItalian => 'Italian';

  @override
  String get cuisineMediterranean => 'Mediterranean';

  @override
  String get cuisinePizza => 'Pizza';

  @override
  String get cuisineSeafood => 'Seafood';

  @override
  String get cuisineSushi => 'Sushi';

  @override
  String get cuisineVegan => 'Vegan';

  @override
  String get cuisinesLoadFailed => 'Could not load cuisines';

  @override
  String get openNowLabel => 'Open now';

  @override
  String get closedLabel => 'Closed';

  @override
  String opensTodayAt(String time) {
    return 'Opens today at $time';
  }

  @override
  String opensTomorrowAt(String time) {
    return 'Opens tomorrow at $time';
  }

  @override
  String opensOnDayAt(String day, String time) {
    return 'Opens $day at $time';
  }

  @override
  String get weekdayOnSunday => 'Sunday';

  @override
  String get weekdayOnMonday => 'Monday';

  @override
  String get weekdayOnTuesday => 'Tuesday';

  @override
  String get weekdayOnWednesday => 'Wednesday';

  @override
  String get weekdayOnThursday => 'Thursday';

  @override
  String get weekdayOnFriday => 'Friday';

  @override
  String get weekdayOnSaturday => 'Saturday';

  @override
  String get ratingNew => 'New';

  @override
  String ratingWithReviewCount(String rating, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reviews',
      one: '1 review',
    );
    return '$rating ($_temp0)';
  }

  @override
  String get changeLanguageTooltip => 'Change language';

  @override
  String get fieldNotSet => 'Not set';

  @override
  String fieldTooLong(String field, int max) {
    return '$field must be $max characters or fewer';
  }

  @override
  String fieldUpdateFailed(String field) {
    return 'Failed to update $field';
  }

  @override
  String get accountSectionTitle => 'Account';

  @override
  String get addFirstNameHint => 'Add your first name';

  @override
  String get addLastNameHint => 'Add your last name';

  @override
  String get usernameLabel => 'Username';

  @override
  String get chooseUsernameHint => 'Choose a username';

  @override
  String get usernameRules => 'Use 3 to 32 letters, numbers or _';

  @override
  String get usernameTaken => 'That username is already taken';

  @override
  String get addPhoneNumberHint => 'Add your phone number';

  @override
  String get addYourNameHint => 'Add your name';

  @override
  String get showMyNameAs => 'Show my name as';

  @override
  String get fullNameOption => 'Full name';

  @override
  String get addUsernameFirst => 'Add a username first';

  @override
  String get nameDisplayHint =>
      'Venues see this when you book, and it appears on your reviews.';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountWarning =>
      'This will permanently delete your account, including your profile and all reviews. This action cannot be undone.';

  @override
  String get deleteAccountConfirmPhrase => 'delete my account';

  @override
  String deleteAccountTypeToConfirm(String phrase) {
    return 'Type \"$phrase\" to confirm.';
  }

  @override
  String get genericErrorTryAgain => 'Something went wrong. Please try again.';

  @override
  String get authErrorOffline =>
      'No internet connection. Please check your connection and try again.';

  @override
  String get authErrorInvalidCredentials => 'Incorrect email or password.';

  @override
  String get authErrorEmailNotConfirmed =>
      'Please confirm your email first. Check your inbox.';

  @override
  String get authErrorWeakPassword =>
      'This password is too weak. Choose a stronger one.';

  @override
  String get authErrorRateLimited =>
      'Too many attempts. Please wait a moment and try again.';

  @override
  String get authErrorCodeExpired =>
      'This code is invalid or has expired. Request a new one.';

  @override
  String get authErrorSamePassword =>
      'Your new password must be different from the old one.';

  @override
  String get authErrorGoogleCancelled => 'Google sign-in was canceled.';

  @override
  String get reviewsTitle => 'Reviews';

  @override
  String get writeReview => 'Write a review';

  @override
  String get editYourReview => 'Edit your review';

  @override
  String get noReviewsBeFirst => 'No reviews yet. Be the first!';

  @override
  String get noReviewsYet => 'No reviews yet';

  @override
  String get editAction => 'Edit';

  @override
  String get readMore => 'Read more';

  @override
  String get showLess => 'Show less';

  @override
  String get deleteReviewTitle => 'Delete review?';

  @override
  String get deleteReviewMessage =>
      'This will permanently remove your review. This cannot be undone.';

  @override
  String get reviewDeleted => 'Review deleted';

  @override
  String get reviewDeleteFailed => 'Failed to delete review';

  @override
  String get reviewRatingRequired => 'Select a star rating to continue';

  @override
  String get reviewUpdated => 'Review updated';

  @override
  String get reviewThanks => 'Thanks for your review!';

  @override
  String get reviewSubmitFailed => 'Failed to submit review';

  @override
  String get reviewCommentHint => 'What did you like most?';

  @override
  String get postAnonymously => 'Post anonymously';

  @override
  String get postAnonymouslyHint =>
      'Your name won\'t be shown with this review';

  @override
  String get updateReview => 'Update review';

  @override
  String get submitReview => 'Submit review';

  @override
  String get tabOverview => 'Overview';

  @override
  String get tabMenu => 'Menu';

  @override
  String get socialsTitle => 'Socials';

  @override
  String get noMenuYet => 'No menu yet';

  @override
  String get menuLoadFailed => 'Failed to load menu';

  @override
  String get highlightsTitle => 'Highlights';

  @override
  String get mediaExterior => 'Exterior';

  @override
  String get mediaInterior => 'Interior';

  @override
  String get locationTitle => 'Location';

  @override
  String get dishCategoryOther => 'Other';

  @override
  String prepMinutes(int minutes) {
    return '~$minutes min';
  }

  @override
  String get websiteLabel => 'Website';

  @override
  String get mapCreditsLabel => 'Map data credits';

  @override
  String get viewDetails => 'View details';

  @override
  String get findingPlaces => 'Finding places…';

  @override
  String get placesNearYou => 'Places near you';

  @override
  String placesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get openFullMap => 'Open full map';

  @override
  String get myLocation => 'My location';

  @override
  String get filtersTitle => 'Filters';

  @override
  String get resetFilters => 'Reset';

  @override
  String get sortByLabel => 'Sort by';

  @override
  String get sortRecommended => 'Recommended';

  @override
  String get sortHighestRated => 'Highest rated';

  @override
  String get sortPriceLowToHigh => 'Price: low to high';

  @override
  String get sortPriceHighToLow => 'Price: high to low';

  @override
  String get pricePerPerson => 'Price per person';

  @override
  String priceUnderGel(int amount) {
    return 'Under $amount GEL';
  }

  @override
  String get cuisineAndDistrict => 'Cuisine & district';

  @override
  String get filterCuisine => 'Cuisine';

  @override
  String get filterDistrict => 'District';

  @override
  String get showResults => 'Show results';

  @override
  String hourlyRateRange(String min, String max) {
    return 'Hourly rate: $min to $max';
  }

  @override
  String get noVenuesYet => 'No venues yet';

  @override
  String get notifRemindersChannelName => 'Booking reminders';

  @override
  String get notifRemindersChannelDescription =>
      'An hour before a booking, asks if you are still coming';

  @override
  String get notifUpdatesChannelName => 'Booking updates';

  @override
  String get notifUpdatesChannelDescription =>
      'When a booking request is confirmed or declined';

  @override
  String get emailConfirmedWelcome => 'Email confirmed! Welcome to Booki.';

  @override
  String get emailConfirmedLogIn => 'Email confirmed. Log in to continue.';

  @override
  String get emailLinkExpired =>
      'This confirmation link has expired or was already used. Try logging in.';
}
