// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Swahili (`sw`).
class AppLocalizationsSw extends AppLocalizations {
  AppLocalizationsSw([String locale = 'sw']) : super(locale);

  @override
  String get appTitle => 'JOLINX Business OS';

  @override
  String get loginSubtitle => 'Ingia kwenye biashara yako';

  @override
  String get identifierLabel => 'Barua pepe au namba ya simu';

  @override
  String get identifierRequired => 'Weka barua pepe au namba ya simu';

  @override
  String get passwordLabel => 'Neno la siri';

  @override
  String get passwordRequired => 'Weka neno la siri';

  @override
  String get forgotPassword => 'Ulisahau neno la siri?';

  @override
  String get signIn => 'Ingia';

  @override
  String get noAccount => 'Huna akaunti? Jisajili';

  @override
  String get registerTitle => 'Jisajili';

  @override
  String get registerHeading => 'Anza biashara yako';

  @override
  String get businessNameOptional => 'Jina la biashara (si lazima)';

  @override
  String get businessNameHelper =>
      'Hujajaamua? Tutaweka jina la muda — libadilishe baadaye';

  @override
  String get fullNameLabel => 'Jina lako kamili';

  @override
  String get fullNameRequired => 'Weka jina lako';

  @override
  String get emailLabel => 'Barua pepe';

  @override
  String get emailRequired => 'Weka barua pepe';

  @override
  String get emailInvalid => 'Barua pepe si sahihi';

  @override
  String get phoneLabel => 'Namba ya simu';

  @override
  String get phoneHelper => 'Mfano: 0712345678 au +255712345678';

  @override
  String get phoneRequired => 'Weka namba ya simu';

  @override
  String get phoneInvalid => 'Namba ya simu si sahihi';

  @override
  String get passwordHelper =>
      'Angalau herufi 8 zenye herufi, namba na alama maalum';

  @override
  String get passwordTooShort => 'Neno la siri fupi mno (angalau herufi 8)';

  @override
  String get passwordRequiresUppercase =>
      'Neno la siri linapaswa kuwa na herufi kubwa (A-Z)';

  @override
  String get passwordRequiresLowercase =>
      'Neno la siri linapaswa kuwa na herufi ndogo (a-z)';

  @override
  String get passwordRequiresDigit =>
      'Neno la siri linapaswa kuwa na namba (0-9)';

  @override
  String get passwordRequiresSpecial =>
      'Neno la siri linapaswa kuwa na alama maalum (!@#\$%...)';

  @override
  String get passwordRuleLength => 'Angalau herufi 8';

  @override
  String get passwordRuleUppercase => 'Herufi kubwa (A-Z)';

  @override
  String get passwordRuleLowercase => 'Herufi ndogo (a-z)';

  @override
  String get passwordRuleDigit => 'Namba (0-9)';

  @override
  String get passwordRuleSpecial => 'Alama maalum (!@#\$%...)';

  @override
  String get confirmPasswordLabel => 'Rudia neno la siri';

  @override
  String get passwordsDiffer => 'Maneno ya siri hayafanani';

  @override
  String get acceptTermsPrefix => 'Nakubali ';

  @override
  String get acceptTermsLink => 'masharti na faragha';

  @override
  String get acceptTermsSuffix => ' ya huduma.';

  @override
  String get acceptTermsRequired => 'Kubali masharti ya huduma ili kuendelea.';

  @override
  String get createAccount => 'Fungua akaunti';

  @override
  String get registerStepIdentity => 'Utambulisho';

  @override
  String get registerStepSecurity => 'Usalama';

  @override
  String registerStepIndicator(int current, int total) {
    return 'Hatua $current kati ya $total';
  }

  @override
  String get nextStep => 'Endelea';

  @override
  String get previousStep => 'Rudi';

  @override
  String get emailAlreadyTaken => 'Barua pepe hii imeshasajiliwa.';

  @override
  String get phoneAlreadyTaken => 'Namba hii ya simu imeshasajiliwa.';

  @override
  String get checkingAvailability => 'Inakagua upatikanaji...';

  @override
  String get haveAccount => 'Una akaunti? Ingia';

  @override
  String get forgotTitle => 'Neno la siri liliosahaulika';

  @override
  String get forgotIntro =>
      'Weka barua pepe uliotumia kujisajili. Tutakutumia namba ya kuweka upya neno la siri.';

  @override
  String get sendCode => 'Tuma namba';

  @override
  String get backToLogin => 'Rudi kuingia';

  @override
  String get resetSentTitle => 'Angalia barua pepe yako';

  @override
  String get resetSentBody =>
      'Kama kuna akaunti yenye barua pepe hii, namba ya kuweka upya neno la siri imetumwa. Angalia kikasha chako (na folda ya barua taka).';

  @override
  String get enterResetCode => 'Weka namba ya kuweka upya';

  @override
  String get resendCode => 'Tuma namba tena';

  @override
  String get resetTitle => 'Weka upya neno la siri';

  @override
  String get resetIntro =>
      'Weka namba uliyotumiwa barua pepe na neno jipya la siri.';

  @override
  String get emailLabelPlain => 'Barua pepe';

  @override
  String get emailInvalidShort => 'Barua pepe si sahihi';

  @override
  String get resetCodeLabel => 'Namba ya kuweka upya';

  @override
  String get resetCodeDigits => 'Namba ina tarakimu 6';

  @override
  String get newPasswordLabel => 'Neno jipya la siri';

  @override
  String get resetSubmit => 'Weka upya';

  @override
  String get resetSuccess =>
      'Neno la siri limebadilishwa. Tafadhali ingia tena.';

  @override
  String get strengthWeak => 'Dhaifu';

  @override
  String get strengthFair => 'Wastani';

  @override
  String get strengthGood => 'Nzuri';

  @override
  String get strengthStrong => 'Imara';

  @override
  String get showPassword => 'Onyesha';

  @override
  String get hidePassword => 'Ficha';

  @override
  String get termsTitle => 'Masharti na Faragha';

  @override
  String get termsAccountTitle => 'Akaunti yako';

  @override
  String get termsAccountBody =>
      'Unawajibika kuhifadhi neno la siri lako. Shughuli zote zilizofanywa kwenye akaunti yako huchukuliwa kuwa ni zako.';

  @override
  String get termsDataTitle => 'Taarifa za biashara';

  @override
  String get termsDataBody =>
      'Jina la biashara, bidhaa, mauzo na wateja vinahifadhiwa kwa ajili ya biashara yako pekee. Wewe ndio mmiliki wa taarifa hizi.';

  @override
  String get termsPrivacyTitle => 'Faragha';

  @override
  String get termsPrivacyBody =>
      'Hatuziuzi e-mail au namba ya simu yako kwa watu wengine. Tunatumia taarifa zako kuendesha huduma hii tu.';

  @override
  String get termsPaymentsTitle => 'Malipo';

  @override
  String get termsPaymentsBody =>
      'Kama biashara yako italipia huduma, malipo yanashughulikiwa na mtoa huduma wa malipo aliyeidhinishwa — hatuhifadhi namba za kadi au PIN zako.';

  @override
  String get termsOk => 'Sawa';

  @override
  String get languageSwahili => 'SW';

  @override
  String get languageEnglish => 'EN';

  @override
  String get registerTabOwner => 'Mmiliki';

  @override
  String get registerTabStaff => 'Mfanyakazi';

  @override
  String get inviteCodeLabel => 'Namba ya mwaliko';

  @override
  String get inviteCodeHelper => 'Mweajiri amekupa namba hii';

  @override
  String get inviteCodeRequired => 'Weka namba ya mwaliko';

  @override
  String get inviteCodeShort => 'Namba ya mwaliko ina herufi 8';

  @override
  String get staffTitle => 'Wafanyakazi';

  @override
  String get staffHeading => 'Alika mfanyakazi';

  @override
  String get staffSubtitle =>
      'Tengeneza namba ya mara moja na umpe mfanyakazi wako. Ataiingiza wakati wa kujisajili na kujiunga moja kwa moja na biashara yako.';

  @override
  String get generateCode => 'Tengeneza namba mpya';

  @override
  String get generatingCode => 'Inatengenezwa…';

  @override
  String get yourInviteCode => 'Namba yako ya mwaliko';

  @override
  String get inviteCodeExpires => 'Inamalizika';

  @override
  String get inviteCodeCopied => 'Imenakiliwa kwenye clipboard';

  @override
  String get copyCode => 'Nakili namba';

  @override
  String get staffNote =>
      'Namba hii ni halali kwa saa 72 na inaweza kutumika mara moja tu.';

  @override
  String get navDashboard => 'Dastbodi';

  @override
  String get navProducts => 'Bidhaa';

  @override
  String get navStock => 'Stock';

  @override
  String get navPOS => 'Uza';

  @override
  String get navReports => 'Ripoti';

  @override
  String get navMore => 'Zaidi';

  @override
  String get navSettings => 'Mipangilio';

  @override
  String get navProfile => 'Wasifu';

  @override
  String get navUsers => 'Watumiaji';

  @override
  String get navRoles => 'Majukumu';

  @override
  String get navCustomers => 'Wateja';

  @override
  String get navSuppliers => 'Watoa Huduma';

  @override
  String get navPurchases => 'Manunuzi';

  @override
  String get navExpenses => 'Matumizi';

  @override
  String get navInventory => 'Hesabu';

  @override
  String get navSalesHistory => 'Mauzo';

  @override
  String get dashboardTitle => 'Dastbodi';

  @override
  String get dashboardTodaySales => 'Mauzo ya Leo';

  @override
  String get dashboardTotalProducts => 'Bidhaa';

  @override
  String get dashboardRevenue => 'Mapato';

  @override
  String get dashboardQuickActions => 'Kitendo Haraka';

  @override
  String get dashboardLowStock => 'Stokisi Chini';

  @override
  String get dashboardRecentActivity => 'Shughuli za Hivi Karibuni';

  @override
  String get dashboardSellNow => 'Uza sasa';

  @override
  String get dashboardAddCustomer => 'Ongeza mteja';

  @override
  String get dashboardAddExpense => 'Ongeza gharama';

  @override
  String get dashboardAddPurchase => 'Ongeza manunuzi';

  @override
  String get dashboardViewStock => 'Hesabu';

  @override
  String get dashboardDays7 => 'Siku 7';

  @override
  String get dashboardDays30 => 'Siku 30';

  @override
  String get dashboardBranchInfo => 'Tawi';

  @override
  String get dashboardRevenueTrend => 'Mwenendo wa Mapato';

  @override
  String get dashboardItemsLeft => 'vifaa vilivyobaki';

  @override
  String get dashboardNoActivity => 'Hakuna shughuli za hivi karibuni';

  @override
  String get dashboardErrorLoading => 'Haiwezi kupakia dastbodi';

  @override
  String get dashboardTryAgain => 'Jaribu tena';

  @override
  String get dashboardGreetingMorning => 'Habari za asubuhi';

  @override
  String get dashboardGreetingAfternoon => 'Habari za mchana';

  @override
  String get dashboardGreetingEvening => 'Habari za jioni';

  @override
  String get dashboardDefaultBranch => 'Duka Lako';

  @override
  String get dashboardPeriodDay => 'Siku';

  @override
  String get dashboardPeriodWeek => 'Wiki';

  @override
  String get dashboardPeriodMonth => 'Mwezi';

  @override
  String get dashboardPeriodYear => 'Mwaka';

  @override
  String get dashboardPeriodToday => 'Leo';

  @override
  String get dashboardPeriodThisMonth => 'Mwezi huu';

  @override
  String get dashboardRevenueLabel => 'Mapato';

  @override
  String get dashboardTransactionsLabel => 'Mauzo';

  @override
  String get dashboardTopProducts => 'Bidhaa Bora';

  @override
  String get dashboardLowStockAlert => 'Hazijatosha';

  @override
  String get dashboardOutOfStock => 'Imeisha';

  @override
  String dashboardItemsRemaining(int count) {
    return '$count imebaki';
  }

  @override
  String dashboardActivityAdded(String entity) {
    return 'Imeongezwa $entity';
  }

  @override
  String dashboardActivityUpdated(String entity) {
    return 'Imebadilishwa $entity';
  }

  @override
  String dashboardActivityDeleted(String entity) {
    return 'Imefutwa $entity';
  }

  @override
  String dashboardActivityDefault(String action, String entity) {
    return '$action $entity';
  }

  @override
  String dashboardUnitsSold(int count) {
    return 'vipimo $count';
  }

  @override
  String get dashboardEmptyTitle => 'Karibu JOLINX!';

  @override
  String get dashboardEmptyMessage =>
      'Anza kuongeza bidhaa na kufanya mauzo.\nTaarita zitaonekana hapa.';

  @override
  String get dashboardItemUnits => 'vipimo';

  @override
  String get dashboardCachedBanner =>
      'Unaangalia taarifa za awali (bila intaneti). Vuta chini kuonyesha upya ukiwa hewani.';

  @override
  String get dashboardUpdatedJustNow => 'Hivi sasa';

  @override
  String get posTitle => 'Mauzo';

  @override
  String get posSearchProducts => 'Tafuta bidhaa...';

  @override
  String get posNoProducts => 'Hakuna bidhaa bado';

  @override
  String get posNoProductsOffline => 'Bidhaa zitaonekana ukiwa mtandaoni';

  @override
  String get posNoSearchResults => 'Bidhaa haijapatikana';

  @override
  String get posOutOfStock => 'Stoo imeisha';

  @override
  String get posNoPrice => 'Hakuna bei';

  @override
  String get posItemsInCart => 'bidhaa';

  @override
  String get posPay => 'Lipa';

  @override
  String get posTotal => 'Jumla';

  @override
  String get posPaymentMethod => 'Njia ya malipo';

  @override
  String get posCash => 'Fedha';

  @override
  String get posMobileMoney => 'Pesa ya Simu';

  @override
  String get posSaleComplete => 'Muamala umekamilika';

  @override
  String get posSellAgain => 'Uza tena';

  @override
  String get posPrintReceipt => 'Chapisha risiti';

  @override
  String get posShare => 'Shiriki';

  @override
  String get posReceipt => 'Risiti';

  @override
  String get posAmountPaid => 'Kiasi kilicholipwa';

  @override
  String get posCashReceived => 'Fedha ulizopokea';

  @override
  String get posChange => 'Baki';

  @override
  String get posChangeDue => 'Baki';

  @override
  String get posCashReceivedHint => 'Weka fedha uliyopokea';

  @override
  String get posCart => 'Kikapu';

  @override
  String get posIncrease => 'Ongeza';

  @override
  String get posDecrease => 'Punguza';

  @override
  String get posRemove => 'Ondoa';

  @override
  String get posQuantity => 'Idadi';

  @override
  String get posSetQuantity => 'Weka idadi';

  @override
  String get posCartTotal => 'Jumla';

  @override
  String get posContinueToPayment => 'Endelea na malipo';

  @override
  String get posOfflineSale =>
      'Mauzo ya offline — yatasawazishwa internet ikirudi';

  @override
  String get posQuickSale => 'Uza Haraka';

  @override
  String get posQuickSaleName => 'Jina la bidhaa';

  @override
  String get posQuickSaleNameRequired => 'Weka jina la bidhaa hii.';

  @override
  String get posQuickSaleAmount => 'Bei';

  @override
  String get posQuickSaleAdd => 'Weka kwenye kikapu';

  @override
  String get posQuickSaleAddAnother => 'Ongeza nyingine';

  @override
  String get posQuickSaleSell => 'UZA';

  @override
  String get posQuickSaleSaveProduct => 'Rekodi kama bidhaa';

  @override
  String get posQuickSaleRecent => 'Hivi karibuni';

  @override
  String posQuickSaleAddedCount(int count) {
    return '$count zimeongezwa';
  }

  @override
  String get posQuickSaleProductSaved => 'Bidhaa imerekodiwa';

  @override
  String get posQuickSaleProductExists =>
      'Bidhaa hii ipo tayari — hakuna haja ya kuirekodi tena.';

  @override
  String posQuickSaleProductSaveFailed(String message) {
    return 'Haikuweza kurekodi bidhaa: $message';
  }

  @override
  String get posQuickSaleAmountRequired => 'Weka bei zaidi ya sifuri.';

  @override
  String get posQuickSaleNetFirstTime =>
      'Washa mtandao mara ya kwanza unayotumia \'Uza Haraka\'.';

  @override
  String get posQuickSaleHint =>
      'Uza kitu chochote bila bidhaa — weka bei mwenyewe';

  @override
  String get posCredit => 'Mkopo';

  @override
  String get posCreditCustomer => 'Mteja';

  @override
  String get posCreditCustomerHint => 'Tafuta mteja...';

  @override
  String get posCreditReceived => 'Malipo ya awali';

  @override
  String get posCreditOutstanding => 'Mkopo unaobaki';

  @override
  String get posCreditCustomerRequired => 'Chagua mteja kwa mauzo ya mkopo.';

  @override
  String get posCreditNoCustomers =>
      'Hakuna mteja aliyepatikana. Ongeza wateja kwenye kichupo cha Wateja.';

  @override
  String get posCreditCustomersOffline => 'Washa mtandao ili kuchagua mteja.';

  @override
  String get posEditPrice => 'Badilisha bei';

  @override
  String get posEditPriceHint => 'Weka bei mpya';

  @override
  String get posAddCustomer => 'Ongeza mteja';

  @override
  String get posAddCustomerName => 'Jina la mteja';

  @override
  String get posAddCustomerPhone => 'Nambari ya simu (si lazima)';

  @override
  String get posAddCustomerSave => 'Hifadhi';

  @override
  String get saleVoid => 'Tengua muuzo';

  @override
  String get saleVoidFailed => 'Imeshindikana kutengua muuzo. Jaribu tena.';

  @override
  String get saleVoided => 'Muuzo umetenguliwa';

  @override
  String get saleVoidConfirmTitle => 'Tengua muuzo huu?';

  @override
  String get saleVoidConfirmMessage =>
      'Hifadhi itarejeshwa na muuzo utaondolewa kwenye jumla. Namba ya risiti itaendelea kuwa kwenye rekodi.';

  @override
  String get saleVoidReasonHint => 'Sababu (inahitajika)';

  @override
  String get saleVoidReasonRequired => 'Weka sababu kabla ya kutengua.';

  @override
  String get saleDetailTitle => 'Mauzo';

  @override
  String get saleDetailLoadFailed =>
      'Imeshindikana kupakia risiti. Jaribu tena.';

  @override
  String get saleSummarySubtotal => 'Jumla ndogo';

  @override
  String get saleSummaryDiscount => 'Punguzo';

  @override
  String get saleSummaryTotal => 'JUMLA';

  @override
  String get saleSummaryChange => 'Baki';

  @override
  String get salePendingNumber => 'Itakamilika baadaye';

  @override
  String get receiptTitle => 'Risiti';

  @override
  String get receiptCopy => 'Nakili';

  @override
  String get receiptSave => 'Hifadhi';

  @override
  String get receiptCopied => 'Risiti imenakiliwa.';

  @override
  String receiptSaved(String path) {
    return 'Risiti imehifadhiwa: $path';
  }

  @override
  String get receiptSaveFailed => 'Imeshindikana kuhifadhi risiti.';

  @override
  String get posSyncPending => 'Inasubiri kusawazishwa';

  @override
  String get posOfflineProducts => 'Bidhaa zitaonekana ukiwa mtandaoni';

  @override
  String get productsTitle => 'Bidhaa';

  @override
  String get productsAdd => 'Ongeza bidhaa';

  @override
  String get productsSearch => 'Tafuta bidhaa...';

  @override
  String get productsEmpty => 'Hakuna bidhaa bado';

  @override
  String get productsEmptyMessage =>
      'Ongeza bidhaa yako ya kwanza kuanza kuuza';

  @override
  String get productsNoResults => 'Hakuna bidhaa zinazofanana';

  @override
  String get productsPrice => 'Bei';

  @override
  String get productsPriceNotSet => 'Bei bado haijawekwa';

  @override
  String get productsStock => 'Hesabu';

  @override
  String get productsNoStock => 'Hakuna stoo';

  @override
  String get productsOutOfStock => 'Stoo imeisha';

  @override
  String productsStockLabel(int count) {
    return 'Stock: $count';
  }

  @override
  String get productsClosed => 'Imefungwa';

  @override
  String get productsSKU => 'SKU';

  @override
  String get productsAddStock => 'Ongeza stock';

  @override
  String get productsStockHub => 'Stoo';

  @override
  String get productsTotalStock => 'Jumla ya Stoo';

  @override
  String get productsLowStockCount => 'Stokisi Chini';

  @override
  String get productsZeroStockCount => 'Bila Stoo';

  @override
  String get productsDetailsTitle => 'Maelezo ya Bidhaa';

  @override
  String get productsNotFound => 'Bidhaa haijapatikana';

  @override
  String get productsRetailPrice => 'Bei ya Rejareja';

  @override
  String get productsWholesalePrice => 'Bei ya Jumla';

  @override
  String get productsType => 'Aina';

  @override
  String get productsCategory => 'Category';

  @override
  String get productsBrand => 'Brand';

  @override
  String get productsUnit => 'Ukubwa';

  @override
  String get productsDescription => 'Maelezo';

  @override
  String get addStockTitle => 'Ongeza stock';

  @override
  String addStockProduct(String name) {
    return 'Bidhaa: $name';
  }

  @override
  String get addStockQuantity => 'Kiasi';

  @override
  String get addStockWarehouse => 'Ghala: Main Store';

  @override
  String get addStockSave => 'Hifadhi';

  @override
  String get addStockInvalidQuantity => 'Weka idadi sahihi (zaidi ya sifuri).';

  @override
  String get addStockWarehouseUnavailable =>
      'Mahali pa kuhifadhi hakipatikani. Jaribu tena.';

  @override
  String get stockPageTitle => 'Stoo';

  @override
  String get stockPageEmpty => 'Hakuna stoo bado. Anza kwa kuongeza bidhaa.';

  @override
  String get stockPageRetry => 'Jaribu tena';

  @override
  String get openingStockTitle => 'Stoo ya Mwanzo';

  @override
  String get openingStockReason => 'Stoo ya mwanzo';

  @override
  String get openingStockDuplicate =>
      'Stoo ya mwanzo imesharekodiwa kwa bidhaa hii.';

  @override
  String get productFormTitleNew => 'Bidhaa mpya';

  @override
  String get productFormTitleEdit => 'Hariri bidhaa';

  @override
  String get productFormName => 'Jina la bidhaa';

  @override
  String get productFormNameHint => 'Mfano: Mchele';

  @override
  String get productFormNameRequired => 'Jina linahitajika.';

  @override
  String get productFormPrice => 'Bei ya kuuza';

  @override
  String get productFormPriceRequired => 'Weka bei sahihi (zaidi ya sifuri).';

  @override
  String get productFormUnit => 'Kipimo';

  @override
  String get productFormUnitRequired => 'Chagua kipimo.';

  @override
  String get productFormGoods => 'Bidhaa';

  @override
  String get productFormService => 'Huduma';

  @override
  String get productFormAdvanced => 'Zaidi (hiari)';

  @override
  String get productFormWholesalePrice => 'Bei ya jumla';

  @override
  String get productFormCategory => 'Aina ya bidhaa';

  @override
  String get productFormBrand => 'Chapa';

  @override
  String get productFormSku => 'SKU';

  @override
  String get productFormBarcode => 'Barcode';

  @override
  String get productFormOptional => 'Hiari';

  @override
  String get productFormDescription => 'Maelezo';

  @override
  String get productFormSave => 'Hifadhi';

  @override
  String get productFormSaveEdit => 'Hifadhi mabadiliko';

  @override
  String get productFormSaved => 'Imehifadhiwa!';

  @override
  String get productFormDuplicate =>
      'Bidhaa yenye SKU au Barcode hii ipo tayari.';

  @override
  String get productFormForbidden => 'Hauna kibali cha kubadilisha bidhaa.';

  @override
  String get productFormNetwork =>
      'Hakuna mtandao. Angalia muunganisho kisha jaribu tena.';

  @override
  String get customersTitle => 'Wateja';

  @override
  String get customersAdd => 'Ongeza mteja';

  @override
  String get customersSearch => 'Tafuta wateja...';

  @override
  String get customersEmpty => 'Huna wateja bado';

  @override
  String get customersEmptyMessage =>
      'Ongeza mteja wako wa kwanza kufuatilia mauzo';

  @override
  String get customersDebtors => 'Nani ananidai?';

  @override
  String get reportsTitle => 'Ripoti';

  @override
  String get reportsSalesSummary => 'Muhtasari wa Mauzo';

  @override
  String get reportsPeriodToday => 'Leo';

  @override
  String get reportsPeriodThisWeek => 'Juma hili';

  @override
  String get reportsPeriodThisMonth => 'Mwezi huu';

  @override
  String get reportsPeriodLastMonth => 'Mwezi uliopita';

  @override
  String get reportsRevenue => 'Mapato';

  @override
  String get reportsAverageSale => 'Wastani wa mauzo';

  @override
  String get reportsSaleCount => 'Idadi ya mauzo';

  @override
  String get reportsTrendLast7Days => 'Siku 7 zilizopita';

  @override
  String get reportsSoldLabel => 'zimeuzwa';

  @override
  String get reportsProfitLabel => 'Faida';

  @override
  String get reportsLossLabel => 'Hasara';

  @override
  String get reportsCostLabel => 'Gharama';

  @override
  String get reportsTopProducts => 'Bidhaa Maarufu';

  @override
  String get reportsSeeAll => 'Ona zote';

  @override
  String get reportsNoSalesData => 'Hakuna data ya mauzo bado';

  @override
  String get reportsQuickActions => 'Hatua za Haraka';

  @override
  String get reportsPurchases => 'Manunuzi';

  @override
  String get reportsExpenses => 'Matumizi';

  @override
  String get salesHistoryTitle => 'Mauzo';

  @override
  String get salesHistoryToday => 'Leo';

  @override
  String get salesHistoryYesterday => 'Jana';

  @override
  String get salesHistoryPickDate => 'Chagua tarehe';

  @override
  String get salesHistorySearchHint => 'Tafuta namba ya risiti';

  @override
  String get salesHistoryEmptyDay => 'Hakuna mauzo siku hii.';

  @override
  String get salesHistoryEmptySearch =>
      'Hakuna mauzo yanayolingana na utafutaji.';

  @override
  String get salesHistoryNoNumber => '(risiti)';

  @override
  String get settingsTitle => 'Mipangilio';

  @override
  String get settingsBusinessInfo => 'Taarifa za Biashara';

  @override
  String get settingsBusinessName => 'Jina la biashara';

  @override
  String get settingsAddress => 'Anwani';

  @override
  String get settingsPhone => 'Simu';

  @override
  String get settingsEmail => 'Barua Pepe';

  @override
  String get settingsTIN => 'TIN';

  @override
  String get settingsCountry => 'Nchi';

  @override
  String get settingsCurrency => 'Sarafu';

  @override
  String get settingsPersonalInfo => 'Taarifa za Kibinafsi';

  @override
  String get settingsProfile => 'Wasifu';

  @override
  String get settingsEditProfile => 'Hariri wasifu wako';

  @override
  String get settingsChangePassword => 'Badilisha Nenosiri';

  @override
  String get settingsUpdatePassword => 'Sasisha nenosiri lako';

  @override
  String get settingsApp => 'Programu';

  @override
  String get settingsLanguage => 'Lugha';

  @override
  String get settingsNotifications => 'Arifa';

  @override
  String get settingsAbout => 'Kuhusu';

  @override
  String get settingsSave => 'Hifadhi';

  @override
  String get settingsEditBusiness => 'Hariri taarifa za biashara';

  @override
  String get settingsSaved => 'Umefanikiwa!';

  @override
  String get moreTitle => 'Zaidi';

  @override
  String get moreQuickAccess => 'Upatikanaji wa Haraka';

  @override
  String get moreManagement => 'Usimamizi';

  @override
  String get moreTeam => 'Timu';

  @override
  String get moreLogout => 'Toka';

  @override
  String get moreLogoutConfirm => 'Toka?';

  @override
  String get moreLogoutPendingSales =>
      'Mauzo yanasubiri intaneti. Yatahifadhiwa na kusawazishwa ukirudi.';

  @override
  String get moreLogoutMessage => 'Unataka kutoka kwenye akaunti?';

  @override
  String get moreLogoutStay => 'Baki';

  @override
  String get moreCopyright => '2026 Jolinx Business OS';

  @override
  String get moreTagline => 'Mfumo wa biashara wako, popote ulipo.';

  @override
  String get commonRetry => 'Jaribu tena';

  @override
  String get commonClear => 'Futa';

  @override
  String get commonLoading => 'Inapakia...';

  @override
  String get commonError => 'Kuna kosa limetokea';

  @override
  String get commonSuccess => 'Umefanikiwa';

  @override
  String get commonSave => 'Hifadhi';

  @override
  String get commonCancel => 'Ghairi';

  @override
  String get commonDelete => 'Futa';

  @override
  String get commonEdit => 'Hariri';

  @override
  String get commonAdd => 'Ongeza';

  @override
  String get commonSearch => 'Tafuta';

  @override
  String get commonBack => 'Rudi';

  @override
  String get commonNext => 'Endelea';

  @override
  String get commonDone => 'Imekamilika';

  @override
  String get commonYes => 'Ndiyo';

  @override
  String get commonNo => 'Hapana';

  @override
  String get mfaTitle => 'Uthibitisho wa pili';

  @override
  String mfaCodeForAccount(Object email) {
    return 'Weka msimamizi wa $email';
  }

  @override
  String get mfaCodePrompt =>
      'Weka msimamizi kutoka programu yako ya uthibitisho.';

  @override
  String get mfaCodeLabel => 'Namba ya uthibitisho';

  @override
  String get mfaRecoveryCodeLabel => 'Namba ya kurekebisha';

  @override
  String get mfaRecoveryCodeHint =>
      'Kila namba ya kurekebisha inatumika mara moja tu.';

  @override
  String get mfaTotpHint => 'Msimamizi unabadilika kila sekunde 30.';

  @override
  String get mfaUseAuthenticator => 'Ninatumia programu ya uthibitisho';

  @override
  String get mfaUseRecoveryCode => 'Nimechalwa? Tumia namba ya kurekebisha';

  @override
  String get mfaBackToLogin => 'Rudi kwenye ingia';

  @override
  String get securityTitle => 'Usalama';

  @override
  String get securityTwoFactorSection => 'Uthibitisho wa pili';

  @override
  String get securityTwoFactorOn => 'Imewashwa';

  @override
  String get securityTwoFactorOff => 'Haimewashwa';

  @override
  String securityTwoFactorSince(Object date) {
    return 'Imewashwa tarehe $date';
  }

  @override
  String get securityTwoFactorRecommended => 'Inaruhusu kwa jukumu lako';

  @override
  String get securityTwoFactorTurnOn => 'Washa';

  @override
  String get securityTwoFactorTurnOff => 'Zima';

  @override
  String get securityTwoFactorSetupTitle =>
      'Wanda programu yako ya uthibitisho';

  @override
  String get securityTwoFactorScanTitle =>
      'Changanua hii kwenye programu yako ya uthibitisho';

  @override
  String get securityTwoFactorManualKey =>
      'Huwezi kuchanganua? Weka ufunguo huu kwa mkono:';

  @override
  String get securityTwoFactorThenConfirm =>
      'Kisha weka msimamizi wa tarakimu 6 unaoonyesha.';

  @override
  String get securityTwoFactorEnabled => 'Uthibitisho wa pili umewashwa.';

  @override
  String get securityTwoFactorDisabled => 'Uthibitisho wa pili haujawashwa.';

  @override
  String get securityRecoveryCodesTitle => 'Namba za kurekebisha';

  @override
  String get securityRecoveryCodesIntro =>
      'Zihifadhi mahali salama. Kila moja hukuingisha mara moja ikiwa utapoteza kifaa chako.';

  @override
  String get securityRecoveryCodesSaved => 'Nimehifadhi namba zangu';

  @override
  String securityRecoveryCodesLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Namba $count zimebaki',
      one: 'Namba 1 imebaki',
      zero: 'Hakuna namba zilizobaki',
    );
    return '$_temp0';
  }

  @override
  String get securitySessionsSection => 'Vifaa vilivyoinishwa';

  @override
  String get securitySessionsIntro => 'Ukione kifaa usichozi kuju, kitafishe.';

  @override
  String get securitySessionCurrent => 'Kifaa hiki';

  @override
  String get securitySessionSignOut => 'Toka';

  @override
  String get securitySessionSignOutAll => 'Toka kwenye vifaa vyote';

  @override
  String get securitySessionsEmpty => 'Hakuna vifaa vingine vilivyoingia.';

  @override
  String get securityDisableConfirm => 'Weka msimamizi wa sasa ili kuzima.';

  @override
  String get splashStarting => 'Inaanza...';

  @override
  String get splashAppName => 'JOLINX Business OS';

  @override
  String get splashTagline => 'Biashara yako, njia yako';

  @override
  String get splashOffline => 'Mtandaoni';

  @override
  String get splashOfflineMessage => 'Bidhaa zitaonekana ukiwa mtandaoni';

  @override
  String get expenseTitle => 'Matumizi';

  @override
  String get expenseSearchHint => 'Tafuta matumizi...';

  @override
  String get expenseToday => 'Leo';

  @override
  String get expenseYesterday => 'Jana';

  @override
  String get expenseThisMonth => 'Huu mwezi';

  @override
  String get expenseAllTime => 'Miezi yote';

  @override
  String get expensePickRange => 'Chagua muda';

  @override
  String get expenseSummaryTitle => 'Muhtasari wa matumizi';

  @override
  String get expenseSummaryEmpty => 'Hakuna matumizi katika kipindi hiki';

  @override
  String get expenseEmpty => 'Huna matumizi bado';

  @override
  String get expenseEmptyMessage =>
      'Rekodi matumizi yako ya kila siku na fuatilia pesa zako.';

  @override
  String get expenseEmptySearch =>
      'Hakuna matumizi yanayolingana na utaftaji wako';

  @override
  String get expenseAdd => 'Ongeza Matumizi';

  @override
  String get expenseAddTitle => 'Ongeza Matumizi';

  @override
  String get expenseEditTitle => 'Hariri Matumizi';

  @override
  String get expenseDescription => 'Maelezo *';

  @override
  String get expenseDescriptionRequired => 'Maelezo yanahitajika';

  @override
  String get expenseAmount => 'Kiasi *';

  @override
  String get expenseAmountRequired => 'Kiasi kinahitajika';

  @override
  String get expenseAmountInvalid => 'Kiasi kibaya';

  @override
  String get expenseDate => 'Tarehe';

  @override
  String get expenseCategory => 'Aina ya gharama';

  @override
  String get expenseCategoryNone => 'Bila aina';

  @override
  String get expenseCategoryAdd => 'Ongeza aina';

  @override
  String get expenseNewCategoryTitle => 'Aina mpya';

  @override
  String get expenseCategoryName => 'Jina la aina';

  @override
  String get expenseCategoryRequired => 'Jina la aina linahitajika';

  @override
  String get expensePaymentMethod => 'Njia ya Malipo';

  @override
  String get expenseReference => 'Reference';

  @override
  String get expenseNotes => 'Maelezo ya Ziada';

  @override
  String get expenseDeleteConfirmTitle => 'Futa matumizi haya?';

  @override
  String get expenseDeleteConfirmMessage => 'Huwezi kurejesha.';

  @override
  String get expenseSaved => 'Umefanikiwa!';

  @override
  String get expenseLoadMore => 'Inaendelea...';

  @override
  String get posPrintSuccess => 'Risiti imetumwa kwa printa.';

  @override
  String get posPrintFailed =>
      'Kuchapisha kumeshindikana. Angalia muunganisho wa printa.';

  @override
  String get posShareText => 'Nakili risiti (text)';

  @override
  String get reportsHubTitle => 'Ripoti';

  @override
  String get reportsBusinessOverview => 'Muhtasari wa Biashara';

  @override
  String get reportsSales => 'Mauzo';

  @override
  String get reportsStock => 'Stoo';

  @override
  String get reportsMoney => 'Pesa';

  @override
  String get reportsPurchasesReport => 'Manunuzi';

  @override
  String get reportsExpensesReport => 'Matumizi';

  @override
  String get reportsGrossProfit => 'Faida Ghafi';

  @override
  String get reportsExpensesLabel => 'Matumizi';

  @override
  String get reportsMoneyBalance => 'Salio la Pesa';

  @override
  String get reportsSalesPerformance => 'Utendaji wa Mauzo';

  @override
  String get reportsStockOverview => 'Muhtasari wa Stoo';

  @override
  String get reportsMoneyMovement => 'Mzunguko wa Pesa';

  @override
  String get reportsPurchasesOverview => 'Muhtasari wa Manunuzi';

  @override
  String get reportsExpensesOverview => 'Muhtasari wa Matumizi';

  @override
  String get reportsByPaymentMethod => 'Kwa Njia ya Malipo';

  @override
  String get reportsByCategory => 'Kwa Aina';

  @override
  String get reportsByStaff => 'Kwa Wafanyakazi';

  @override
  String get reportsByCustomer => 'Kwa Wateja';

  @override
  String get reportsBySupplier => 'Kwa Wauzaji';

  @override
  String get reportsStartingBalance => 'Salio la Mwisho';

  @override
  String get reportsMoneyIn => 'Pesa Zilizoingia';

  @override
  String get reportsMoneyOut => 'Pesa Zilizotoka';

  @override
  String get reportsCurrentBalance => 'Salio la Sasa';

  @override
  String get reportsTotalPurchased => 'Jumla ya Manunuzi';

  @override
  String get reportsSuppliers => 'Wauzaji';

  @override
  String get reportsItemsReceived => 'Bidhaa Zilizopokelewa';

  @override
  String get reportsTopSupplier => 'Mauzaji Mkuu';

  @override
  String get reportsPendingOrders => 'Oda Zinazosubiri';

  @override
  String get reportsReceivedOrders => 'Oda Zilizopokelewa';

  @override
  String get reportsTotalExpenses => 'Jumla ya Matumizi';

  @override
  String get reportsCategoryBreakdown => 'Mgawanyo wa Aina';

  @override
  String get reportsTrend => 'Mwenendo';

  @override
  String get reportsStockSummary => 'Muhtasari wa Stoo';

  @override
  String get reportsOpening => 'Ufunguzi';

  @override
  String get reportsPurchased => 'Manunuzi';

  @override
  String get reportsSold => 'Uzaji';

  @override
  String get reportsAdjusted => ' marekebisho';

  @override
  String get reportsClosing => 'Kufunga';

  @override
  String get reportsLowStock => 'Stoo Ndogo';

  @override
  String get reportsStockVelocity => 'Kasi ya Stoo';

  @override
  String get reportsMovementType => 'Aina ya Mzunguko';

  @override
  String get reportsMovementCount => 'Idadi';

  @override
  String get reportsTotalQuantity => 'Jumla ya Kiasi';

  @override
  String get reportsOnHand => 'Ipo';

  @override
  String get reportsVelocityPerDay => 'Kwa Siku';

  @override
  String get reportsExportCsv => 'Hamisha CSV';

  @override
  String get reportsExportPdf => 'Hamisha PDF';

  @override
  String get reportsNoData => 'Hakuna data';

  @override
  String get reportsComparedTo => 'ikilinganishwa na';

  @override
  String get reportsPreviousPeriod => 'kipindi kilichopita';

  @override
  String get reportsSeeDetails => 'Ona maelezo';

  @override
  String get reportsViewAll => 'Ona zote';

  @override
  String get reportsFilterPeriod => 'Kipindi';

  @override
  String get reportsFilterLocation => 'Eneo';

  @override
  String get reportsFilterStaff => 'Wafanyakazi';

  @override
  String get reportsFilterCategory => 'Aina';

  @override
  String get reportsFilterPayment => 'Malipo';

  @override
  String get reportsAllLocations => 'Maeneo Yote';

  @override
  String get reportsAllStaff => 'Wafanyakazi Wote';

  @override
  String get reportsAllCategories => 'Aina Zote';

  @override
  String get reportsAllMethods => 'Njia Zote';

  @override
  String get reportsCustomRange => 'Kipindi Maalum';

  @override
  String get reportsReceipt => 'Risiti';

  @override
  String get reportsCustomer => 'Mteja';

  @override
  String get reportsAmount => 'Kiasi';

  @override
  String get reportsProduct => 'Bidhaa';

  @override
  String get reportsQuantity => 'Idadi';

  @override
  String get reportsRevenueLabel => 'Mapato';

  @override
  String get reportsCash => 'Pesa Taslimu';

  @override
  String get reportsMobileMoney => 'Pesa Mtandao';

  @override
  String get reportsCredit => 'Mkopo';

  @override
  String get reportsWalkIn => 'Mgeni';

  @override
  String get stockReasonRequired => 'Tafadhali chagua sababu ya kuongeza stock';

  @override
  String get stockReasonLabel => 'Sababu';

  @override
  String get stockUnitCostOptional => 'Bei ya kununua kwa kitu (hiari)';

  @override
  String get productFormCostPrice => 'Bei ya kununua';

  @override
  String get productFormCostPriceHint => 'Unalipa bei gani kununua bidhaa hii';

  @override
  String get productFormCostPriceInvalid =>
      'Bei ya kununua haiwezi kuwa chini ya sifuri';

  @override
  String get productFormCostPriceGuidance =>
      'Inahitajika ili kukokotoa faida halisi na thamani ya stoo.';

  @override
  String get navHome => 'Mwanzo';

  @override
  String get navPos => 'Uza';

  @override
  String get navInvoices => 'Ankara';

  @override
  String get invoicesTitle => 'Ankara';

  @override
  String get invoicesEmpty => 'Hana ankara bado';

  @override
  String get invoicesEmptyMessage =>
      'Ankara unayotoa kwa wateja wako zitaonekana hapa.';

  @override
  String get invoicesAdd => 'Ankara mpya';

  @override
  String get invoicesSearch => 'Tafuta mteja au namba';

  @override
  String get invoicesFilterAll => 'Zote';

  @override
  String get invoiceStatusUnpaid => 'Haidulizwi';

  @override
  String get invoiceStatusPartial => 'Imelipwa kiasi';

  @override
  String get invoiceStatusPaid => 'Imelipwa';

  @override
  String get invoiceStatusVoid => 'Imfutwa';

  @override
  String get invoiceNumber => 'Namba';

  @override
  String get invoiceCustomer => 'Mteja';

  @override
  String get invoiceWalkIn => 'Mteja mgeni';

  @override
  String get invoiceBalance => 'Salio';

  @override
  String get invoiceTotal => 'Jumla';

  @override
  String get invoiceNewTitle => 'Ankara mpya';

  @override
  String get invoiceLineDescription => 'Maelezo';

  @override
  String get invoiceLineQuantity => 'Idadi';

  @override
  String get invoiceLineUnitPrice => 'Bei kimoja';

  @override
  String get invoiceAddLine => 'Ongeza kipengele';

  @override
  String get invoiceRemoveLine => 'Ondoa kipengele';

  @override
  String get invoiceNotes => 'Maelezo ya ziada';

  @override
  String get invoiceDueDate => 'Tarehe ya malipo';

  @override
  String get invoiceSave => 'Hifadhi ankara';

  @override
  String get invoiceDetailTitle => 'Ankara';

  @override
  String get invoiceRecordPayment => 'Andika malipo';

  @override
  String get invoicePaymentAmount => 'Kiasi kilicholipwa';

  @override
  String get invoicePaymentMethod => 'Njia';

  @override
  String get invoicePaymentReference => 'Kumbukumbu';

  @override
  String get invoiceVoid => 'Futa ankara';

  @override
  String get invoiceVoidConfirm =>
      'Unafuta ankara hii? Kiasi bado kilichobaki kinafutwa.';

  @override
  String get packagesTitle => 'Nyongeza';

  @override
  String get packagesActive => 'Nyongeza zinazotumika';

  @override
  String get packagesAvailable => 'Nyongeza zinazopatikana';

  @override
  String get packagesActivate => 'Washa';

  @override
  String get packagesRemove => 'Ondoa';

  @override
  String get packagesNone => 'Hakuna nyongeza inayotumika kwa kinao hiki.';

  @override
  String get packagesInvoiceManagerName => 'Ankara';

  @override
  String get packagesInvoiceManagerDescription =>
      'Weka ankara kwa wateja, pokea malipo kwa sehemu na futa makosa.';

  @override
  String get packagesRequiresBillingManage =>
      'Unahitaji kibali cha Billing.Manage kubadilisha nyongeza.';

  @override
  String get moduleLockedTitle => 'Moduli haipo';

  @override
  String get moduleLockedMessage =>
      'Sehemu hii inahitaji nyongeza ambayo haiamiliki kwa kinao hiki.';

  @override
  String get moduleLockedGoToBilling => 'Nenda kwenye malipo';

  @override
  String get moduleLockedBack => 'Rudi';

  @override
  String get capabilitiesOffline => 'Inaonyesha moduli za mwisho ulizozisync.';

  @override
  String get packageInvoiceManagerRequired =>
      'Ankara zinahitaji nyongeza ya invoice-manager.';

  @override
  String get commonOther => 'Nyingine';

  @override
  String get commonTotal => 'Jumla';

  @override
  String get commonChange => 'Baki';

  @override
  String get commonAmount => 'Kiasi';

  @override
  String commonWithError(String error) {
    return 'Hitilafu: $error';
  }

  @override
  String get profileTitle => 'Wasifu Wangu';

  @override
  String get profileChangeName => 'Badilisha Jina';

  @override
  String get profileChangeNameTitle => 'Badilisha Jina';

  @override
  String get profileCurrentName => 'Jina la Sasa';

  @override
  String get profileNameLabel => 'Jina';

  @override
  String get profileNameRequired => 'Jina linahitajika';

  @override
  String get profileAddPhone => 'Ongeza Simu';

  @override
  String get profileBusiness => 'Biashara';

  @override
  String get profileSignOut => 'Toka';

  @override
  String get profileChangePhoneTitle => 'Badilisha Simu';

  @override
  String get profileCurrentPhone => 'Simu ya Sasa';

  @override
  String get profilePhoneRequired => 'Namba ya simu inahitajika';

  @override
  String get profileChangePasswordTitle => 'Badilisha Nenosiri';

  @override
  String get profileCurrentPassword => 'Nenosiri la Sasa';

  @override
  String get profileNewPassword => 'Nenosiri Jipya';

  @override
  String get profileRepeatPassword => 'Thibitisha Nenosiri';

  @override
  String get profilePasswordsMismatch => 'Nenosiri hazifanani au ni tupu';

  @override
  String get profileChangeAction => 'Badilisha';

  @override
  String get profileSaved => 'Umefanikiwa!';

  @override
  String get settingsAppearance => 'Muonekano';

  @override
  String get settingsThemeSystem => 'Fuata mpangilio wa simu';

  @override
  String get settingsThemeLight => 'Nuru';

  @override
  String get settingsThemeDark => 'Giza';

  @override
  String get settingsTimezone => 'Muda';

  @override
  String get settingsPhoneEmail => 'Simu na Barua Pepe';

  @override
  String get settingsAppearancePicker => 'Chagua Muonekano';

  @override
  String get settingsThemeAlwaysLight => 'Daima nuru';

  @override
  String get settingsThemeAlwaysDark => 'Daima giza';

  @override
  String get settingsLanguagePicker => 'Chagua Lugha';

  @override
  String get purchasesTitle => 'Manunuzi';

  @override
  String get purchasesSearchHint => 'Tafuta manunuzi...';

  @override
  String get purchasesAdd => 'Ongeza Manunuzi';

  @override
  String get purchasesReference => 'Reference';

  @override
  String get purchasesNotes => 'Maelezo';

  @override
  String get purchasesEmptyLines => 'Bado hakuna bidhaa';

  @override
  String get purchasesLinesRequired => 'Ongeza angalau bidhaa moja';

  @override
  String get purchasesSupplier => 'Mtoaji *';

  @override
  String get purchasesSupplierRequired => 'Mtoaji anahitajika';

  @override
  String get purchasesOffice => 'Ofisi *';

  @override
  String get purchasesOfficeRequired => 'Ofisi inahitajika';

  @override
  String get purchasesLineQuantity => 'Idadi';

  @override
  String get purchasesLineUnitPrice => 'Bei ya Kitengo';

  @override
  String get purchasesSaved => 'Imefanikiwa!';

  @override
  String get purchasesDetailTitle => 'Maelezo ya Manunuzi';

  @override
  String get purchasesDetailNotFound => 'Manunuzi haijapatikana';

  @override
  String get purchasesOrderLabel => 'Aga';

  @override
  String get purchasesEmpty => 'Huna manunuzi bado';

  @override
  String get purchasesEmptyMessage =>
      'Anza kununua bidhaa kutoka kwa watoa huduma.';

  @override
  String get purchasesDetailDate => 'Tarehe';

  @override
  String get purchasesDetailOffice => 'Ofisi';

  @override
  String get purchasesDetailProducts => 'Bidhaa';

  @override
  String get purchasesSubmit => 'Wasilisha';

  @override
  String get purchasesSubmitted => 'Imewasilishwa!';

  @override
  String get purchasesCancelled => 'Imeghairiwa!';

  @override
  String get pinSave => 'Hifadhi PIN';

  @override
  String get pinUnlock => 'Fungua';

  @override
  String get pinTitle => 'Weka PIN yako';

  @override
  String get pinUnlockTitle => 'Ingia kwa PIN';

  @override
  String get pinSetupTitle => 'Weka PIN ya ufunguo';

  @override
  String get pinSetupHint =>
      'PIN hii inafungua app kwa haraka. Haitumiwi kwa akaunti ya mtandao.';

  @override
  String get pinLabel => 'PIN';

  @override
  String get pinHint => 'Weka PIN yako ya tarakimu 4 hadi 6.';

  @override
  String get pinRepeat => 'Rudia PIN';

  @override
  String get pinMismatch => 'PIN hazifanani.';

  @override
  String get pinLengthError => 'PIN lazima iwe tarakimu 4 hadi 6.';

  @override
  String get pinRequired => 'Weka PIN yako.';

  @override
  String get pinSaved => 'PIN imehifadhiwa.';

  @override
  String get supplierFormTitleAdd => 'Ongeza Mtoaji';

  @override
  String get supplierFormTitleEdit => 'Hariri Mtoaji';

  @override
  String get supplierFormName => 'Jina la Mtoaji *';

  @override
  String get supplierFormNameRequired => 'Jina linahitajika';

  @override
  String get supplierFormContact => 'Jina la Mwasiliani';

  @override
  String get suppliersSearchHint => 'Tafuta watoa huduma...';

  @override
  String get supplierFormSaved => 'Umefanikiwa!';

  @override
  String get suppliersTitle => 'Watoa Huduma';

  @override
  String get suppliersAdd => 'Ongeza Mtoaji';

  @override
  String get suppliersEmpty => 'Huna watoa huduma bado';

  @override
  String get suppliersEmptyMessage =>
      'Ongeza watoa huduma kuanza kununua bidhaa.';

  @override
  String get customerFormTitleAdd => 'Ongeza Mteja';

  @override
  String get customerFormTitleEdit => 'Hariri Mteja';

  @override
  String get customerFormName => 'Jina la Mteja *';

  @override
  String get customerFormNameRequired => 'Jina linahitajika';

  @override
  String get customerFormSaved => 'Umefanikiwa!';

  @override
  String get customerDetailTitle => 'Maelezo ya Mteja';

  @override
  String get customerDetailNotFound => 'Mteja haijapatikana';

  @override
  String get customerDetailDebt => 'Deni';

  @override
  String get customerDetailDebtTitle => 'Deni la Mteja';

  @override
  String get customerDetailLimit => 'Kiwango';

  @override
  String get customerDetailNoNotes => 'Hakuna maelezo';

  @override
  String get customerDetailPayDebt => 'Lipisha Deni';

  @override
  String get customerDetailSales => 'Mauzo ya Mteja';

  @override
  String get customerDetailNoSales => 'Hakuna mauzo bado';

  @override
  String get customerDetailAddSale => 'Ongeza sale';

  @override
  String get customerDebtPaid => 'Deni limelipwa';

  @override
  String get userFormTitleAdd => 'Ongeza Mtumiaji';

  @override
  String get userFormTitleEdit => 'Hariri Mtumiaji';

  @override
  String get userFormEmail => 'Barua Pepe *';

  @override
  String get userFormEmailRequired => 'Barua pepe inahitajika';

  @override
  String get userFormName => 'Jina Kamili *';

  @override
  String get userFormNameRequired => 'Jina linahitajika';

  @override
  String get userFormNameTooLong => 'Jina ni ndefu sana';

  @override
  String get userFormRoles => 'Majukumu';

  @override
  String get userFormNoRoles => 'Hakuna majukumu yaliyopatikana';

  @override
  String get userFormSaved => 'Umefanikiwa!';

  @override
  String get roleFormTitleAdd => 'Ongeza Jukumu';

  @override
  String get roleFormTitleEdit => 'Hariri Jukumu';

  @override
  String get roleFormName => 'Jina la Jukumu *';

  @override
  String get roleFormNameRequired => 'Jina linahitajika';

  @override
  String get roleFormDescription => 'Maelezo';

  @override
  String get roleFormPermissions => 'Ruhusa';

  @override
  String get roleFormNoPermissions => 'Hakuna ruhusa zilizopatikana';

  @override
  String get roleFormSystemAdminNote =>
      'Administrator ni jukumu la mfumo. Huwezi kubadilisha jina lake au kulifuta. Badilisha ruhusa kwa uangalifu; kuondoa ruhusa za usimamizi kunaweza kukuzuia kusimamia biashara.';

  @override
  String get roleFormSystemNote =>
      'Hili ni jukumu la mfumo. Huwezi kubadilisha jina lake au kulifuta, lakini unaweza kurekebisha ruhusa zake.';

  @override
  String get roleFormSaved => 'Umefanikiwa!';

  @override
  String get usersTitle => 'Watumiaji';

  @override
  String get usersActivate => 'Washa';

  @override
  String get usersDeactivate => 'Sima';

  @override
  String get usersDelete => 'Futa';

  @override
  String get usersDeleteTitle => 'Futa Mtumiaji?';

  @override
  String usersDeleteMessage(String name) {
    return 'Una uhakika unataka kufuta $name?';
  }

  @override
  String get usersDeleteConfirm => 'Futa';

  @override
  String get rolesStarterBadge =>
      'Jukumu la kuanzia — unaweza kulihariri au kulifuta';

  @override
  String rolesPermissionCount(String count) {
    return '$count ruhusa';
  }

  @override
  String get rolesDeleteTitle => 'Futa Jukumu?';

  @override
  String rolesDeleteMessage(String name) {
    return 'Una uhakika unataka kufuta jukumu \"$name\"? Watumiaji walio na jukumu hili wataondolewa.';
  }

  @override
  String get recordIncomeTitle => 'Weka Mapato';

  @override
  String get recordExpenseTitle => 'Weka Gharama';

  @override
  String get recordExpenseSuccess => 'Gharama imerekodiwa';

  @override
  String get recordIncomeSuccess => 'Mapato yamerekodiwa';

  @override
  String get recordAmountLabel => 'Kiasi (TSh) *';

  @override
  String get recordAmountRequired => 'Weka kiasi';

  @override
  String get recordAmountPositive => 'Kiasi lazima kiwe chanya';

  @override
  String get recordDescriptionLabel => 'Maelezo *';

  @override
  String get recordDescriptionRequired => 'Weka maelezo';

  @override
  String get recordNotes => 'Maelezo';

  @override
  String get recordPaymentTitle => 'Lipisha Deni';

  @override
  String get recordPaymentAmountLabel => 'Kiasi (TSh)';

  @override
  String get recordPaymentExceeds => 'Kiasi hakikizwi na deni';

  @override
  String get recordPaymentConfirm => 'Thibitisha Malipo';

  @override
  String get recordPay => 'Lipisha';

  @override
  String get recordPaymentSuccess => 'Malipo yamerekodiwa';

  @override
  String get outstandingTitle => 'Nani Ananidai?';

  @override
  String get outstandingEmpty => 'Hakuna deni bado';

  @override
  String get outstandingTotal => 'Jumla ya Deni';

  @override
  String outstandingCustomer(String id) {
    return 'Mteja $id';
  }

  @override
  String outstandingLastPayment(String date) {
    return 'Lipisha mwisho: $date';
  }

  @override
  String get outstandingError => 'Imeshindikana kupakia deni.';

  @override
  String get outstandingPay => 'Lipisha';

  @override
  String get verifyTitle => 'Thibitisha';

  @override
  String get verifyProgress => 'Inathibitisha…';

  @override
  String get verifyResend => 'Tuma tena';

  @override
  String verifyResendIn(int seconds) {
    return 'Tuma tena kwa ${seconds}s';
  }

  @override
  String get verifyCodeHint => 'Weka namba iliyotumwa kwenye barua pepe yako';

  @override
  String get verifyIncorrect => 'Akaunti yako bado haijathibitishwa.';

  @override
  String get createBusinessTitle => 'Anzisha Biashara';

  @override
  String get createBusinessName => 'Jina la Biashara *';

  @override
  String get createBusinessNameRequired => 'Jina la biashara linahitajika';

  @override
  String get createBusinessType => 'Aina ya Biashara';

  @override
  String get createBusinessTypeRequired => 'Chagua aina ya biashara';

  @override
  String get createBusinessCountry => 'Nchi';

  @override
  String get createBusinessCurrency => 'Sarafu';

  @override
  String get createBusinessPhone => 'Simu ya mawasiliano';

  @override
  String get createBusinessTin => 'TIN (hiari)';

  @override
  String get createBusinessStart => 'Kamilisha';

  @override
  String get createBusinessSaved => 'Umefanikiwa!';

  @override
  String get businessTypeRetail => 'Maduka (Rejareja)';

  @override
  String get businessTypeWholesale => 'Jumla';

  @override
  String get businessTypeServices => 'Huduma';

  @override
  String get businessTypeHospitality => 'Usafiri na Mapumziko';

  @override
  String get businessTypeAgriculture => 'Kilimo';

  @override
  String get businessTypeOther => 'Nyingine';

  @override
  String get businessSetupTitle => 'Tuanzishe biashara yako';

  @override
  String get businessSetupWelcome => 'Karibu! Biashara yako imeandikishwa.';

  @override
  String get businessSetupBusiness => 'Biashara';

  @override
  String get businessSetupType => 'Aina';

  @override
  String get businessSetupUnitsReady =>
      'Vipimo na mahali pa kuhifadhi viko tayari.';

  @override
  String get businessSetupUnitsFailed =>
      'Imeshindikana kuandaa vipimo. Jaribu tena baadaye.';

  @override
  String get businessSetupPreparing => 'Tunaandaa vipimo vya kawaida…';

  @override
  String get businessSetupAddProducts => 'Anza kuongeza bidhaa';

  @override
  String get businessSetupLater => 'Baadaye';

  @override
  String get businessSetupSuccess => 'Umefanikiwa!';

  @override
  String get zeroWorkspaceTitle => 'Hujaanzisha biashara bado';

  @override
  String get zeroWorkspaceBody =>
      'Anza kwa kujaza maelezo ya biashara yako — jina, aina ya biashara, nchi na sarafu utakayotumia.';

  @override
  String get zeroWorkspaceStart => 'Anza Biashara';

  @override
  String get workspacePickerTitle => 'Biashara zako';

  @override
  String get workspacePickerIncomplete => 'Haijakamilika';

  @override
  String get splashNetworkError => 'Hitilafu ya Mtandao';

  @override
  String get loginAnotherUser => 'Mtu mwingine? ';

  @override
  String get loginUseBiometricPin => 'Tumia Kidole au PIN';

  @override
  String get loginOtherAccount => 'Mtu mwingine? Ingia kwa akaunti yako';

  @override
  String loginGreeting(String name) {
    return 'Habari, $name!';
  }

  @override
  String get loginWelcomeBack => 'Karibu tena';

  @override
  String get loginVerifyIdentity => 'Thibitisha utambulisho wako ili kuingia';

  @override
  String get lockWelcomeBack => 'Karibu';

  @override
  String get lockLocked => 'App imefungwa kwa usalama';

  @override
  String get lockVerifyToContinue =>
      'Thibitisha utambulisho wako ili kuendelea';

  @override
  String get lockUnlockFailed => 'Hakuna uwezo wa kufungua. Jaribu neno siri.';

  @override
  String get lockSignInPassword => 'Ingia kwa nenosiri';

  @override
  String get lockPasswordOrPin => 'Ingia kwa nenosiri/PIN';

  @override
  String get lockUsePin => 'Tumia PIN';

  @override
  String get lockUseFingerprint => 'Tumia Kidole';

  @override
  String get lockSwitchMethod => 'Badilisha njia';

  @override
  String get fastUnlockFingerprint => 'Fungua kwa Kidole';

  @override
  String get fastUnlockVerifying => 'Inathibitisha…';

  @override
  String get fastUnlockBiometricHint => 'Tumia alama ya vidole au uso';

  @override
  String get fastUnlockOrPin => 'au ingiza PIN yako';

  @override
  String get fastUnlockEnterPin => 'Ingiza PIN yako';

  @override
  String get verifyEmailTitle => 'Thibitisha barua pepe';

  @override
  String get verifyEmailIntro => 'Tumetuma namba ya uthibitisho kwenye:';

  @override
  String get verifyEmailCodeLabel => 'Namba ya uthibitisho';

  @override
  String get verifyEmailCodeInvalid => 'Weka namba zenye tarakimu 6';

  @override
  String get verifyEmailResendNew => 'Omba namba nyingine';

  @override
  String verifyEmailResendNewCountdown(String seconds) {
    return 'Omba namba nyingine (${seconds}s)';
  }

  @override
  String get verifyEmailNewCodeSent =>
      'Namba mpya imetumwa kwenye barua pepe yako.';

  @override
  String get verifyEmailRateLimited =>
      'Tafadhali subiri kabla ya kuomba namba nyingine.';

  @override
  String get syncStatusAvailable => 'Internet: Ipo';

  @override
  String get syncStatusOffline => 'Internet: Offline';

  @override
  String get syncStatusUnreachable => 'Internet: Haifiki kwa sasa';

  @override
  String get syncStatusChecking => 'Internet: Inaangaliwa...';

  @override
  String get posCard => 'Kadi';

  @override
  String get posBankTransfer => 'Benki';

  @override
  String get posOther => 'Nyingine';

  @override
  String get entitySale => 'Mauzo';

  @override
  String get entityProduct => 'Bidhaa';

  @override
  String get entityCustomer => 'Mteja';

  @override
  String get entityExpense => 'Gharama';

  @override
  String get entityPurchase => 'Ununuzi';

  @override
  String get permAccounting => 'Hesabu';

  @override
  String get permAudit => 'Ukaguzi';

  @override
  String get permBranches => 'Matawi';

  @override
  String get permBrands => 'Chapa';

  @override
  String get permCategories => 'Makundi';

  @override
  String get permCustomers => 'Wateja';

  @override
  String get permDashboard => 'Dashibodi';

  @override
  String get permExpenses => 'Matumizi';

  @override
  String get permInventory => 'Stok';

  @override
  String get permOrganizations => 'Biashara';

  @override
  String get permPricing => 'Bei';

  @override
  String get permProducts => 'Bidhaa';

  @override
  String get permPurchasing => 'Manunuzi';

  @override
  String get permReceipts => 'Risiti';

  @override
  String get permRoles => 'Majukumu';

  @override
  String get permSales => 'Mauzo';

  @override
  String get permUnits => 'Vipimo';

  @override
  String get permUsers => 'Watumiaji';

  @override
  String get permWarehouses => 'Maghala';

  @override
  String get moneyAccountsTitle => 'Akaunti za Pesa';

  @override
  String get moneyAccountsSearchHint => 'Tafuta akaunti...';

  @override
  String get moneyAccountsTotalBalance => 'Jumla ya Salio';

  @override
  String get moneyAccountsEmpty => 'Huna akaunti za pesa bado';

  @override
  String get moneyAccountsEmptyMessage =>
      'Ongeza akaunti ya pesa taslimu, M-Pesa, au benki.';

  @override
  String get moneyAccountsInactive => 'Haifungii';

  @override
  String get moneyAccountTitle => 'Akaunti';

  @override
  String get moneyAccountNotFound => 'Akaunti haijapatikana';

  @override
  String get moneyAccountInactive => 'Akaunti haifungii';

  @override
  String get moneyAccountRecentActivity => 'Miamala ya Hivi Karibuni';

  @override
  String get moneyAccountAddIncome => 'Weka Mapato';

  @override
  String get moneyAccountAddExpense => 'Weka Gharama';

  @override
  String get moneyAccountTransfer => 'Hamisha Pesa';

  @override
  String get moneyAccountUpdate => 'Sasisha';

  @override
  String get moneyAccountNoActivity => 'Hakuna miamala bado';

  @override
  String get moneyAccountBalance => 'Salio';

  @override
  String get moneyAccountSaved => 'Akaunti imeongezwa!';

  @override
  String get moneyTransactionIncoming => 'Kuingia';

  @override
  String get moneyTransactionOutgoing => 'Kutoka';

  @override
  String get moneyTransactionTransfer => 'Uhamisho';

  @override
  String get cashTitle => 'Kipindi cha Pesa';

  @override
  String get cashOpenNew => 'Fungua Kipindi Kipya';

  @override
  String get cashCloseDialogHint => 'Weka kiasi cha pesa taslimu ulichobaki.';

  @override
  String get cashOpenInstructions =>
      'Weka kiasi cha pesa taslimu ulicho nacho kabla ya kuanza kuuza.';

  @override
  String get cashOpenBadge => 'Kipindi Kilipo Wazi';

  @override
  String get cashOpeningAmount => 'Pesa ya Kufungulia';

  @override
  String cashOpenedAt(String time) {
    return 'Imefunguliwa: $time';
  }

  @override
  String get cashCloseSession => 'Funga Kipindi';

  @override
  String get cashClosedHeader => 'Kipindi Kilipofungwa';

  @override
  String get cashClosedBadge => 'Kimefungwa';

  @override
  String get cashClosingAmount => 'Pesa ya Kufunga';

  @override
  String get cashExpected => 'Pesa Inayotarajiwa';

  @override
  String get cashDifference => 'Tofauti';

  @override
  String cashClosedAt(String time) {
    return 'Imefungwa: $time';
  }

  @override
  String get cashAmountRequired => 'Weka kiasi';

  @override
  String get cashAmountInvalid => 'Kiasi kibaya';

  @override
  String get cashNotesOptional => 'Maelezo (Hiari)';

  @override
  String get cashOpeningInput => 'Pesa ya Kufungulia (TSh) *';

  @override
  String get cashClosingInput => 'Pesa ya Kufunga (TSh) *';

  @override
  String get cashCloseButton => 'Funga';

  @override
  String get cashOpenedSuccess => 'Kipindi kimefunguliwa!';

  @override
  String get cashClosedBalanced => 'Kipindi kimefungwa. Salio ni sawa!';

  @override
  String cashClosedVariance(String amount) {
    return 'Kipindi kimefungwa. Tofauti: $amount';
  }

  @override
  String get createAccountTitle => 'Ongeza Akaunti';

  @override
  String get createAccountNameLabel => 'Jina la Akaunti *';

  @override
  String get createAccountNameHint => 'mf. M-Pesa Shop, Benki Ya Taifa';

  @override
  String get createAccountNameRequired => 'Jina linahitajika';

  @override
  String get createAccountTypeLabel => 'Aina ya Akaunti';

  @override
  String get createAccountReferenceLabel => 'Nambari ya Akaunti (Hiari)';

  @override
  String get createAccountReferenceHint => 'mf. 0712345678, 1234567890';

  @override
  String get createAccountSave => 'Ongeza Akaunti';

  @override
  String get transferTitle => 'Hamisha Pesa';

  @override
  String get transferAmountLabel => 'Kiasi (TSh) *';

  @override
  String get transferAmountRequired => 'Weka kiasi';

  @override
  String get transferAmountPositive => 'Kiasi lazima kiwe chanya';

  @override
  String get transferFromLabel => 'Akaunti ya Kutoa *';

  @override
  String get transferFromRequired => 'Chagua akaunti ya kutoa';

  @override
  String get transferToLabel => 'Akaunti ya Kuweka *';

  @override
  String get transferToRequired => 'Chagua akaunti ya kuweka';

  @override
  String get transferDescriptionLabel => 'Maelezo *';

  @override
  String get transferDescriptionRequired => 'Weka maelezo';

  @override
  String get transferSubmit => 'Hamisha Pesa';

  @override
  String get transferSuccess => 'Umehamisha pesa!';

  @override
  String get navBilling => 'Mfumo';

  @override
  String get billingTitle => 'Mfumo na malipo';

  @override
  String get billingIntro =>
      'Simba mpango wako, onyesha upya ufikiaji, na angalia risiti.';

  @override
  String get billingCurrentPlan => 'Mpango wa sasa';

  @override
  String get billingStatus => 'Hali';

  @override
  String get billingStatusTrial => 'Jaribio';

  @override
  String get billingStatusActive => 'Hai';

  @override
  String get billingStatusDebt => 'Inahitaji malipo';

  @override
  String get billingFullAccess => 'Ufikiaji kamili';

  @override
  String get billingBackstopAccess => 'Ufikiaji wa POS na hesabu';

  @override
  String get billingNextDue => 'Inastahili mwisho';

  @override
  String get billingNoDueDate => 'Hakuna malipo yaliyotarajiwa';

  @override
  String get billingPlans => 'Mipango';

  @override
  String get billingFree => 'Bure';

  @override
  String get billingPro => 'Pro';

  @override
  String get billingPerMonth => 'kwa mwezi';

  @override
  String get billingVoucherTitle => 'Tumia kadi';

  @override
  String get billingVoucherIntro => 'Weka msimbo uliokupa na malipo.';

  @override
  String get billingVoucherLabel => 'Msimbo wa kadi';

  @override
  String get billingVoucherHint => 'XXXX-XXXX-XXXX';

  @override
  String get billingRedeem => 'Tumia';

  @override
  String get billingInvoices => 'Risiti';

  @override
  String get billingNoInvoices => 'Hakuna risiti bado';

  @override
  String get billingInvoiceOpen => 'Imefungwa';

  @override
  String get billingInvoicePaid => 'Imelipwa';

  @override
  String get billingInvoiceCancelled => 'Imeghairiwa';

  @override
  String get billingShare => 'Shiriki PDF';

  @override
  String get billingEvaluate => 'Angalia mfumo';

  @override
  String get billingChecking => 'Inaangalia...';

  @override
  String get billingLoading => 'Inapakia mfumo...';

  @override
  String get billingLoadError => 'Haiwezi kupakia taarifa za malipo.';

  @override
  String get billingRetry => 'Jaribu tena';

  @override
  String billingQuotaBranches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Matawi $count',
      one: 'Tawi 1',
    );
    return '$_temp0';
  }

  @override
  String billingQuotaUsers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Watumiaji $count',
      one: 'Mtumiaji 1',
    );
    return '$_temp0';
  }

  @override
  String billingQuotaProducts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bidhaa $count',
      one: 'Bidhaa 1',
    );
    return '$_temp0';
  }

  @override
  String get billingBackstopMessage =>
      'POS na hesabu zinabaki zinapatikana wakati malipo yanasubiri.';

  @override
  String get billingVoucherRequired => 'Weka msimbo wa kadi.';

  @override
  String get billingVoucherSuccess => 'Kadi imetumika kwa mafanikio.';

  @override
  String get billingShareSuccess => 'Risiti iko tayari kushirikiwa.';

  @override
  String get billingShareError => 'Haiwezi kushiriki risiti hii.';

  @override
  String get billingInvoiceIssued => 'Imetolewa';

  @override
  String get billingInvoicePeriod => 'Kipindi';

  @override
  String get billingInvoiceNumber => 'Nambari ya risiti';

  @override
  String get billingInvoiceDescription => 'Maelezo';

  @override
  String get billingInvoiceAmountDue => 'Kiasi kinachodaiwa';

  @override
  String get billingInvoiceReference => 'Kumbukumbu ya malipo';

  @override
  String get billingInvoicePaidAt => 'Imelipwa tarehe';

  @override
  String get billingPriceLocked => 'Bei ya uuzaji (inahitaji kuendeshwa)';

  @override
  String get billingPriceLockedMessage =>
      'Endelea mpango wako ili kuweka bei za uuzaji na rejareja.';

  @override
  String get dismiss => 'Funga';

  @override
  String get productFormPriceOptional => 'Bei ya kuuza (Si lazima)';

  @override
  String get productFormPriceOptionalHint =>
      'Acha wazi au 0 kuweka bei wakati wa kuuza POS';

  @override
  String get posOpenPriceBadge => 'Weka Bei';

  @override
  String posEnterPriceTitle(String name) => 'Weka Bei ya $name';

  @override
  String get posEnterPriceSubmit => 'Weka Kwenye Kikapu';

  @override
  String get barcodeScannerTitle => 'Skana Barcode';

  @override
  String get barcodeScannerPrompt => 'Elekeza kamera kwenye barcode au QR kodi';

  @override
  String get barcodeScanContinuous => 'Hali ya Kuendelea';

  @override
  String get barcodeScanSingle => 'Scan Moja';

  @override
  String get barcodeTorchOn => 'Washa Tochi';

  @override
  String get barcodeTorchOff => 'Zima Tochi';

  @override
  String get barcodeGenerate => 'Tengeneza Barcode';

  @override
  String get barcodeGenerateCode128 => 'Code 128 (Herufi na Namba)';

  @override
  String get barcodeGenerateEan13 => 'EAN-13 (Kawaida ya Mauzo)';

  @override
  String get barcodeSymbology => 'Aina ya Barcode';

  @override
  String get barcodeCustomPrefix => 'Kiambishi cha Mwanzo';

  @override
  String get barcodeSettingsTitle => 'Barcode na Lebo';

  @override
  String get barcodeSettingsSubtitle =>
      'Weka mtindo wa barcode na vipimo vya lebo';

  @override
  String get barcodePrintLabel => 'Chapa Lebo';

  @override
  String get barcodePrintLabels => 'Chapa Lebo';

  @override
  String get barcodeLabelSize => 'Ukubwa wa Lebo';

  @override
  String get barcodeLabelWidth => 'Upana (mm)';

  @override
  String get barcodeLabelHeight => 'Kimo (mm)';

  @override
  String get barcodeLabelQuantity => 'Idadi ya Nakala';

  @override
  String get barcodeLabelPrintBluetooth => 'Chapa kupitia Bluetooth';

  @override
  String get barcodeLabelPrintPdf => 'Chapa / Tuma PDF';

  @override
  String get barcodeLabelCustomSize => 'Ukubwa Maalum (mm)';

  @override
  String get barcodeDigitalStockroomTitle => 'Tafuta Mahali pa Stock';

  @override
  String get barcodeAisleBin => 'Uchochoro / Rafu / Boksi';

  @override
  String get barcodeAisleBinHint => 'mf. Rafu 3, Boksi B-12';

  @override
  String get barcodeLocation => 'Mahali';

  @override
  String get barcodeMultiBranchStock => 'Stock Katika Matawi Yote';

  @override
  String get barcodeFastMover => 'Inayotoka Haraka';

  @override
  String get barcodeLowStockWarning => 'Tahadhari ya Stock Ndogo';

  @override
  String get barcodeScanProduct => 'Skana Barcode';

  @override
  String barcodeNotFound(String code) =>
      'Bidhaa haikupatikana kwa barcode: $code';

  @override
  String barcodeItemAdded(String name) => '$name imeongezwa kwenye kikapu';

  @override
  String get invoiceGenerateDeliveryNote => 'Toa Delivery Note';

  @override
  String get invoiceDeliveryNoteSubtitle =>
      'Tengeneza waraka rasmi wa kusafirisha bidhaa kwa mteja';

  @override
  String get deliveryNoteDriver => 'Jina la Dereva / Msafirishaji';

  @override
  String get deliveryNoteDriverHint => 'mf. John Mwita';

  @override
  String get deliveryNoteVehicle => 'Namba ya Gari / Chombo';

  @override
  String get deliveryNoteVehicleHint => 'mf. T 123 ABC';

  @override
  String get deliveryNoteDestination => 'Eneo la Kushusha / Kufikisha';

  @override
  String get deliveryNoteDestinationHint => 'mf. Soko la Kariakoo, Mtaa wa 4';

  @override
  String get deliveryNoteItemsToDeliver => 'Bidhaa za Kusafirisha';

  @override
  String get deliveryNoteConfirmCreate => 'Tengeneza & Chapisha Delivery Note';

  @override
  String get deliveryNoteSuccess => 'Delivery Note imetengenezwa kikamilifu';

  @override
  String get deliveryNoteQuantity => 'Idadi';

  @override
  String get invoicePrefix => 'Kiambishi cha Namba ya Ankara';

  @override
  String get invoicePrefixHint => 'mf. INV au herufi za biashara yako';

  @override
  String get invoicePrefixSubtitle =>
      'Badilisha herufi zinazotangulia namba ya ankara (mf. INV-2026-0001)';

  @override
  String get invoicePrefixStandard => 'Kawaida (INV)';

  @override
  String get invoicePrefixCustomer => 'Ankara ya Mteja (CINV)';

  @override
  String get invoicePrefixCustom => 'Herufi Maalum';

  @override
  String get invoiceCurrency => 'Sarafu';

  @override
  String get invoiceExchangeRate => 'Kiwango cha kubadili';

  @override
  String invoiceRateHelper(String invoiceCurrency, String baseCurrency) {
    return '1 $invoiceCurrency = ? $baseCurrency';
  }

  @override
  String invoiceConvertedFromBase(String baseAmount) {
    return 'Msingi: $baseAmount';
  }

  @override
  String invoiceBaseEquivalent(String baseAmount) {
    return '≈ $baseAmount';
  }
}
