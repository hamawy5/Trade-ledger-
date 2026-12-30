import '../models/ledger_models.dart';

/// Bilingual dictionary for instant English ↔ አማርኛ (Amharic) switching.
/// Structured cleanly so it can be migrated to ARB/gen-l10n if needed later.
class AppStrings {
  const AppStrings(this.lang);

  final AppLanguage lang;

  bool get isAm => lang == AppLanguage.am;

  String _t(String en, String am) => isAm ? am : en;

  // Brand & Navigation
  String get appName => _t('TradeLedger', 'ትሬድሌጀር');
  String get navHome => _t('Home', 'መነሻ');
  String get navLedger => _t('Ledger', 'እዳዎች');
  String get navContacts => _t('Contacts', 'ሰዎች');
  String get navSettings => _t('Settings', 'ቅንብሮች');
  String get languageToggle => isAm ? 'EN' : 'አማ';

  // Common Actions
  String get cancel => _t('Cancel', 'ሰርዝ');
  String get save => _t('Save', 'አስቀምጥ');
  String get add => _t('Add', 'ጨምር');
  String get edit => _t('Edit', 'አርትዕ');
  String get delete => _t('Delete', 'ሰርዝ');
  String get confirm => _t('Confirm', 'አረጋግጥ');
  String get dispute => _t('Dispute', 'ተቃወም / ችግር');
  String get reopenPending => _t('Set Pending', 'በመጠበቅ ላይ');
  String get copy => _t('Copy', 'ቅዳ');
  String get copied => _t('Copied to clipboard', 'ተቀድቷል');
  String get seeAll => _t('See all', 'ሁሉንም እይ');
  String get searchHint => _t('Search name, phone, item, ref...', 'ስም፣ ስልክ፣ እቃ ወይም ማጣቀሻ ፈልግ...');
  String get quickEntry => _t('Quick Entry', 'ፈጣን መዝገብ');

  // Home Overview
  String get overviewSubtitle => _t('3-Party Debt & Cash Overview', 'የ3-ወገን እዳ እና የገንዘብ ሁኔታ');
  String get customersOweYou => _t('Customers Owe You', 'ደንበኞች የሚከፍሉዎት');
  String get youOweImporters => _t('You Owe Importers', 'ለአስመጪዎች የሚከፍሉት');
  String get cashOnHand => _t('Cash on Hand', 'በእጅዎ ያለ ገንዘብ');
  String get pendingChecks => _t('Pending Verifications', 'ማረጋገጫ የሚጠብቁ');
  String get netSpread => _t('Net Position', 'የተጣራ ቀሪ');
  String get netSpreadHint => _t('Receivable − Payable', 'የሚከፈልዎት − የሚከፍሉት');
  String get quickActions => _t('Quick Actions', 'ፈጣን ተግባራት');
  String get actionRecordPayment => _t('Record Payment', 'ክፍያ መዝግብ');
  String get actionDirectTransfer => _t('Direct to Importer', 'ቀጥታ ለአስመጪ');
  String get actionCreditSale => _t('Credit Sale', 'በእዳ ሽያጭ');
  String get actionStockCredit => _t('Receive Goods', 'እቃ ተቀበል (በእዳ)');
  String get needsConfirmation => _t('Transfers Waiting Confirmation', 'ማረጋገጫ የሚጠብቁ ዝውውሮች');
  String get overdueFollowUp => _t('Overdue Follow-Ups', 'የዘገዩ እዳዎች');
  String get recentActivity => _t('Recent Activity', 'የቅርብ እንቅስቃሴ');
  String get allCaughtUp => _t('No overdue debts right now', 'የዘገየ እዳ የለም');
  String get noPendingTransfers => _t('All direct transfers are verified', 'ሁሉም ቀጥታ ዝውውሮች ተረጋግጠዋል');
  String get demoBanner => _t('Sample data loaded · Clear anytime in Settings', 'የሙከራ መረጃ ተጭኗል · በቅንብሮች መሰረዝ ይችላሉ');

  // Ledger Tabs & Statuses
  String get tabCustomers => _t('Customers', 'ደንበኞች');
  String get tabImporters => _t('Importers', 'አስመጪዎች');
  String get tabPassThrough => _t('Transfers', 'ዝውውር');
  String get filterAll => _t('All', 'ሁሉም');
  String get filterActive => _t('Active', 'ያልተዘጋ');
  String get filterOverdue => _t('Overdue', 'የዘገየ');
  String get filterSettled => _t('Settled', 'የተዘጋ');
  String get filterPending => _t('Pending', 'በመጠበቅ ላይ');
  String get filterConfirmed => _t('Confirmed', 'ተረጋግጧል');
  String get filterDisputed => _t('Disputed', 'ችግር አለበት');

  String get statusPending => _t('Pending Confirmation', 'ማረጋገጫ በመጠበቅ ላይ');
  String get statusConfirmed => _t('Confirmed', 'ተረጋግጧል');
  String get statusDisputed => _t('Disputed', 'ችግር አለበት');
  String get statusOverdue => _t('Overdue', 'የዘገየ');
  String get statusSettled => _t('Settled', 'ተዘግቷል');
  String get statusActive => _t('Active', 'በመካሄድ ላይ');
  String get advanceCredit => _t('Advance credit', 'ቅድመ ክፍያ');
  String daysOverdue(int days) => _t('${days}d overdue', '$days ቀን ዘግይቷል');
  String pendingAmount(String formatted) => _t('$formatted pending verify', '$formatted ማረጋገጫ ይጠብቃል');
  String get expectedAfterConfirm => _t('After confirmation', 'ከተረጋገጠ በኋላ');

  // Payment Types (3-Party Engine)
  String get payDirectToImporter => _t('Direct to Importer', 'ቀጥታ ለአስመጪ');
  String get payDirectDesc => _t(
    'Customer sends straight to Importer (0 change to your cash)',
    'ደንበኛው ቀጥታ ለአስመጪ ይልካል (በእጅዎ ገንዘብ አይቀይርም)',
  );
  String get payCustomerToMe => _t('Paid to Me', 'በቀጥታ የተቀበልኩት');
  String get payCustomerToMeDesc => _t(
    'Customer pays you directly (+ increases your cash)',
    'ደንበኛው ለእርስዎ ይከፍላል (+ በእጅዎ ገንዘብ ይጨምራል)',
  );
  String get payMeToImporter => _t('I Pay Importer', 'ለአስመጪ የከፈልኩት');
  String get payMeToImporterDesc => _t(
    'You pay importer from your cash/bank (− decreases cash)',
    'ከእርስዎ ገንዘብ ለአስመጪ ይከፍላሉ (− ገንዘብ ይቀንሳል)',
  );

  String paymentTypeLabel(PaymentType type) {
    switch (type) {
      case PaymentType.directToImporter:
        return payDirectToImporter;
      case PaymentType.customerToTrader:
        return payCustomerToMe;
      case PaymentType.traderToImporter:
        return payMeToImporter;
    }
  }

  String channelLabel(PaymentChannel channel) {
    switch (channel) {
      case PaymentChannel.cbe:
        return 'CBE';
      case PaymentChannel.telebirr:
        return 'Telebirr';
      case PaymentChannel.awash:
        return 'Awash';
      case PaymentChannel.abyssinia:
        return 'Abyssinia';
      case PaymentChannel.cash:
        return _t('Cash', 'ጥሬ ገንዘብ');
      case PaymentChannel.other:
        return _t('Other', 'ሌላ');
    }
  }

  String roleLabel(ContactRole role) {
    switch (role) {
      case ContactRole.customer:
        return _t('Customer', 'ደንበኛ');
      case ContactRole.importer:
        return _t('Importer', 'አስመጪ');
      case ContactRole.both:
        return _t('Both', 'ሁለቱም');
    }
  }

  String entryTypeLabel(LedgerEntryType type) {
    switch (type) {
      case LedgerEntryType.importerIntake:
        return _t('Goods from Importer', 'ከአስመጪ የተወሰደ እቃ');
      case LedgerEntryType.customerSale:
        return _t('Credit Sale', 'በእዳ የተሸጠ እቃ');
    }
  }

  // Forms
  String get fieldCustomer => _t('Customer', 'ደንበኛ');
  String get fieldImporter => _t('Importer', 'አስመጪ');
  String get fieldAmount => _t('Amount (ETB)', 'መጠን (ብር)');
  String get fieldChannel => _t('Payment Channel', 'የክፍያ መንገድ');
  String get fieldReference => _t('Reference / Receipt No.', 'የማጣቀሻ / ደረሰኝ ቁጥር');
  String get fieldDate => _t('Date', 'ቀን');
  String get fieldDueDate => _t('Due Date', 'የመክፈያ ቀን');
  String get fieldNote => _t('Note (optional)', 'ማስታወሻ (አማራጭ)');
  String get fieldItem => _t('Goods / Item Summary', 'የእቃው ዝርዝር');
  String get fieldLinkedImporter => _t('Source Importer (optional)', 'የእቃው አስመጪ (አማራጭ)');
  String get fieldName => _t('Full Name / Business', 'ሙሉ ስም / ድርጅት');
  String get fieldRole => _t('Contact Type', 'የግንኙነት አይነት');
  String get fieldPhone => _t('Phone Number', 'ስልክ ቁጥር');
  String get fieldAddress => _t('Location / Market', 'አድራሻ / ገበያ');
  String get fieldCreditLimit => _t('Credit Limit (ETB)', 'የእዳ ገደብ (ብር)');
  String get fieldBankInfo => _t('Bank / Telebirr Details', 'የባንክ / ቴሌብር መረጃ');
  String get markAlreadyConfirmed => _t('Importer already confirmed receipt', 'አስመጪው መቀበሉን አረጋግጧል');
  String get balanceImpactPreview => _t('Balance Impact', 'የሂሳብ ተጽዕኖ');
  String get noChangeToCash => _t('Cash unchanged (0 ETB)', 'በእጅዎ ገንዘብ አይቀየርም (0 ብር)');
  String get requiredField => _t('Required', 'የግድ መሞላት አለበት');
  String get invalidAmount => _t('Enter a valid amount', 'ትክክለኛ መጠን ያስገቡ');
  String get paymentSaved => _t('Payment recorded', 'ክፍያው ተመዝግቧል');
  String get debtSaved => _t('Credit entry recorded', 'እዳው ተመዝግቧል');
  String get contactSaved => _t('Contact saved', 'መረጃው ተቀምጧል');
  String get statusUpdated => _t('Verification status updated', 'የማረጋገጫ ሁኔታ ተቀይሯል');
  String get addCustomerFirst => _t('Add a customer first', 'መጀመሪያ ደንበኛ ይጨምሩ');
  String get addImporterFirst => _t('Add an importer first', 'መጀመሪያ አስመጪ ይጨምሩ');

  // Contact Detail & Statement
  String get totalCharged => _t('Total Goods', 'ጠቅላላ እቃ');
  String get totalConfirmed => _t('Confirmed Paid', 'የተረጋገጠ ክፍያ');
  String get remainingBalance => _t('Remaining Balance', 'ቀሪ እዳ');
  String get creditUsage => _t('Credit Limit Usage', 'የእዳ ገደብ አጠቃቀም');
  String get timeline => _t('Transaction Timeline', 'የግብይት ታሪክ');
  String get shareStatement => _t('Statement', 'መግለጫ');
  String get statementTitle => _t('Account Statement', 'የሂሳብ መግለጫ');
  String get reminderMessage => _t('Reminder Message', 'የማስታወሻ መልእክት');
  String get copyStatement => _t('Copy Statement', 'መግለጫ ቅዳ');
  String get copyReminder => _t('Copy Reminder', 'ማስታወሻ ቅዳ');
  String get noTransactionsYet => _t('No transactions recorded yet', 'እስካሁን ግብይት አልተመዘገበም');
  String get noContactsMatch => _t('No contacts match your filter', 'ከፍለጋዎ ጋር የሚዛመድ ሰው የለም');
  String get noTransfersMatch => _t('No pass-through transfers found', 'ቀጥታ ዝውውር አልተገኘም');

  // Contacts
  String get addContact => _t('Add Contact', 'ሰው ጨምር');
  String get editContact => _t('Edit Contact', 'መረጃ አርትዕ');
  String get receivablesShort => _t('Receivable', 'የሚከፈልዎት');
  String get payablesShort => _t('Payable', 'የሚከፍሉት');

  // Settings
  String get settingsBusiness => _t('Business Profile', 'የንግድ መረጃ');
  String get businessName => _t('Business Name', 'የንግድ ስም');
  String get languageLabel => _t('Language / ቋንቋ', 'ቋንቋ / Language');
  String get defaultCreditDays => _t('Default Credit Period (days)', 'መደበኛ የእዳ ጊዜ (ቀናት)');
  String get openingCash => _t('Opening Cash Balance (ETB)', 'መነሻ በእጅ ያለ ገንዘብ (ብር)');
  String get settingsData => _t('Local Data & Backup', 'የመረጃ ጥበቃ እና ምትኬ');
  String get exportJson => _t('Copy JSON Backup', 'JSON ምትኬ ቅዳ');
  String get exportJsonDesc => _t('Copy all local records to save safely or restore later', 'ሁሉንም መረጃዎች በደህንነት ለማስቀመጥ ይቅዱ');
  String get restoreDemo => _t('Load Demo Data', 'የሙከራ መረጃ ጫን');
  String get restoreDemoDesc => _t('Replace with sample Ethiopian trading records', 'በምሳሌ የኢትዮጵያ የንግድ መረጃ ይተካ');
  String get clearAllData => _t('Clear All & Start Fresh', 'ሁሉንም ሰርዝ እና አዲስ ጀምር');
  String get clearAllDesc => _t('Remove all contacts, debts, and payments permanently', 'ሁሉንም ሰዎች፣ እዳዎች እና ክፍያዎች ያጥፋ');
  String get confirmClearTitle => _t('Start Fresh?', 'ሁሉንም መሰረዝ ይፈልጋሉ?');
  String get confirmClearBody => _t(
    'This deletes all current contacts, credit entries, and payments on this device.',
    'በዚህ ስልክ ላይ ያሉትን ሁሉንም ሰዎች፣ እዳዎች እና ክፍያዎች ይሰርዛል።',
  );
  String get confirmDemoTitle => _t('Load Sample Data?', 'የሙከራ መረጃ ይጫን?');
  String get confirmDemoBody => _t(
    'This replaces your current data with realistic demo importers, customers, and 3-party transfers.',
    'አሁን ያለዎትን መረጃ በምሳሌ አስመጪዎች፣ ደንበኞች እና ቀጥታ ዝውውሮች ይተካል።',
  );
  String get roadmapTitle => _t('Upcoming Phases', 'ቀጣይ ደረጃዎች');
  String get phase1Done => _t('Phase 1 · Active — 3-Party Debt, Cash & Contacts', 'ደረጃ 1 · ዝግጁ — የ3-ወገን እዳ፣ ገንዘብ እና ሰዎች');
  String get phase2Next => _t('Phase 2 · Next — New Stock, Finished Items & Sales', 'ደረጃ 2 · ቀጣይ — አዲስ እቃ፣ ያለቀ እቃ እና ሽያጭ');
  String get phase3Later => _t('Phase 3 · Later — Trending Analytics, Expenses & Cloud', 'ደረጃ 3 · በኋላ — ተፈላጊ እቃዎች፣ ወጪ እና ክላውድ');
  String get backupCopied => _t('JSON backup copied to clipboard', 'የJSON ምትኬ ተቀድቷል');
  String get demoLoaded => _t('Demo data loaded', 'የሙከራ መረጃ ተጭኗል');
  String get dataCleared => _t('All records cleared', 'ሁሉም መረጃ ተሰርዟል');
  String get settingsSaved => _t('Settings saved', 'ቅንብሮች ተቀምጠዋል');

  // Record Debt Sheet
  String get recordCreditTitle => _t('Record Credit Entry', 'አዲስ እዳ መዝግብ');
  String get creditSaleTab => _t('Credit Sale', 'በእዳ ሽያጭ');
  String get importerIntakeTab => _t('From Importer', 'ከአስመጪ እቃ');

  // Validation / Deletion
  String get deleteEntryTitle => _t('Delete transaction?', 'ይህ ግብይት ይሰረዝ?');
  String get deleteEntryBody => _t(
    'Balances will automatically recalculate after deleting.',
    'ከተሰረዘ በኋላ ቀሪ ሂሳቡ በራስ-ሰር ይስተካከላል።',
  );

  // Phase 1.5 — Approvals, Telegram Receipts & Multi-Admin
  String get navApprovals => _t('Approvals', 'ማረጋገጫ');
  String get approvalsTitle => _t('Receipt Approvals', 'የደረሰኝ ማረጋገጫዎች');
  String get approvalsSubtitle => _t(
    'Telegram OCR queue · Human approval required',
    'ከቴሌግራም የመጡ ደረሰኞች · ማረጋገጫ ያስፈልጋል',
  );
  String get receiptFrom => _t('Sender', 'ላኪ');
  String get receiptTo => _t('Receiver', 'ተቀባይ');
  String get receiptDateTime => _t('Paid At', 'የተከፈለበት ቀን/ሰዓት');
  String get receiptRef => _t('Ref No.', 'ማጣቀሻ');
  String get receiptConfidence => _t('OCR Match', 'ንባብ እርግጠኝነት');
  String get approveAndRecord => _t('Approve & Record', 'አረጋግጥና መዝግብ');
  String get reject => _t('Reject', 'ውድቅ አድርግ');
  String get receiptApproved => _t('Receipt approved & added to ledger', 'ደረሰኙ ጸድቆ ተመዝግቧል');
  String get receiptRejected => _t('Receipt rejected', 'ደረሰኙ ውድቅ ተደርጓል');
  String get noPendingReceipts => _t('No receipts waiting for approval', 'ማረጋገጫ የሚጠብቅ ደረሰኝ የለም');
  String get adminRequiredBadge => _t('Admin Only', 'አስተዳዳሪ ብቻ');
  String get adminRequiredNotice => _t(
    'Exceeds your approval limit or has a risk flag. Ask an Admin to approve.',
    'ከእርስዎ የማረጋገጫ ገደብ በላይ ነው ወይም ማስጠንቀቂያ አለው። አስተዳዳሪ ማረጋገጥ አለበት።',
  );
  String get duplicateRefBlocked => _t(
    'Duplicate reference number already exists in ledger!',
    'ይህ የማጣቀሻ ቁጥር ቀደም ብሎ ተመዝግቧል!',
  );
  String get teamTitle => _t('Team & Approval Limits', 'ቡድን እና የማረጋገጫ ገደብ');
  String get teamSubtitle => _t(
    'Multiple Admins · Employee ETB limits · Telegram IDs',
    'ብዙ አስተዳዳሪዎች · የሰራተኛ ገደብ · ቴሌግራም መለያ',
  );
  String get defaultLimitLabel => _t('Default Employee Limit (ETB)', 'መደበኛ የሰራተኛ ገደብ (ብር)');
  String get roleAdmin => _t('Admin', 'አስተዳዳሪ');
  String get roleEmployee => _t('Employee', 'ሰራተኛ');
  String get unlimitedApproval => _t('Unlimited (Admin)', 'ያልተገደበ (አስተዳዳሪ)');
  String limitLabel(String formatted) => _t('Limit: $formatted', 'ገደብ: $formatted');
  String get activeUserBanner => _t('Acting As', 'አሁን የገቡት እንደ');
  String get addTeamMember => _t('Add Team Member', 'አባል ጨምር');
  String get telegramIdLabel => _t('Telegram User ID', 'የቴሌግራም መለያ (ID)');
  String get customLimitLabel => _t('Custom Limit (optional)', 'የግል ገደብ (አማራጭ)');
  String get memberSaved => _t('Team member saved', 'የቡድን አባል ተቀምጧል');
  String get cloudStatusTitle => _t('Cloud & Telegram Bot', 'ክላውድ እና ቴሌግራም ቦት');
  String get cloudConnected => _t('Supabase connected · Live multi-device sync', 'Supabase ተገናኝቷል · ቀጥታ ስምምነት');
  String get cloudDemoMode => _t(
    'Local demo mode · Connect Supabase keys to enable live multi-phone sync & Telegram bot',
    'የሙከራ ሞድ · በብዙ ስልኮች እና ቴሌግራም ለመጠቀም Supabase ያገናኙ',
  );
  String get statusApprovedLabel => _t('Approved', 'ጸድቋል');
  String get statusRejectedLabel => _t('Rejected', 'ውድቅ');
  String get statusPendingReview => _t('Needs Approval', 'ማረጋገጫ ይፈልጋል');

  String riskFlagLabel(String code) {
    switch (code) {
      case 'duplicate_ref':
        return _t('Duplicate Ref', 'ተደጋጋሚ ማጣቀሻ');
      case 'duplicate_image':
        return _t('Duplicate Image', 'ተደጋጋሚ ፎቶ');
      case 'receiver_mismatch':
        return _t('Receiver Mismatch', 'ተቀባይ አልተዛመደም');
      case 'exceeds_limit':
        return _t('Over Limit', 'ከገደብ በላይ');
      case 'old_receipt':
        return _t('>24h Old', 'ከ24 ሰዓት በላይ');
      case 'future_timestamp':
        return _t('Future Date', 'የወደፊት ቀን');
      case 'missing_timestamp':
        return _t('No Date/Time', 'ቀን የለም');
      case 'check_direction':
        return _t('Check Direction', 'አቅጣጫውን ያረጋግጡ');
      default:
        return code;
    }
  }

  // Simple Auth & Live Sync
  String get authSignIn => _t('Sign In', 'ግባ');
  String get authSignUp => _t('Create Account', 'መለያ ፍጠር');
  String get authSubtitle => _t(
    'Sync debts, approvals & Telegram receipts live across phones',
    'እዳዎችን፣ ማረጋገጫዎችን እና የቴሌግራም ደረሰኞችን በብዙ ስልኮች በቀጥታ ያገናኙ',
  );
  String get authIdentifierLabel =>
      _t('Phone, Username, or Email', 'ስልክ ቁጥር፣ የተጠቃሚ ስም ወይም ኢሜይል');
  String get authIdentifierHint =>
      _t('e.g. 0911245810 or abel', 'ለምሳሌ 0911245810 ወይም abel');
  String get authPasswordLabel => _t('Password', 'የይለፍ ቃል');
  String get authFullNameLabel => _t('Your Name', 'የእርስዎ ስም');
  String get authBusinessNameLabel => _t('Business Name', 'የንግድ ስም');
  String get authPasswordShort =>
      _t('Password must be at least 6 characters', 'የይለፍ ቃል ቢያንስ 6 ፊደላት መሆን አለበት');
  String get authIdentifierInvalid =>
      _t('Enter a valid phone, username, or email', 'ትክክለኛ ስልክ፣ ስም ወይም ኢሜይል ያስገቡ');
  String get authTryDemo => _t('Explore Demo Mode', 'በሙከራ ሞድ እይ');
  String get authSignOut => _t('Sign Out', 'ውጣ');
  String get authSignedInAs => _t('Signed in', 'ገብተዋል');
  String get authConfirmEmailHint => _t(
    'Account created! If sign-in asks for confirmation, turn OFF "Confirm email" in Supabase Auth settings.',
    'መለያው ተፈጥሯል! ማረጋገጫ ከጠየቀ በSupabase Auth ውስጥ "Confirm email" ያጥፉ።',
  );
  String get liveSyncNow => _t('Sync Now', 'አሁን አስምር');
  String get syncedJustNow => _t('Synced with Supabase', 'ከSupabase ጋር ተስማምቷል');
  String get noAccountYet => _t('New here? Create account', 'አዲስ ነዎት? መለያ ይፍጠሩ');
  String get alreadyHaveAccount => _t('Have an account? Sign in', 'መለያ አለዎት? ይግቡ');

  // My Business Accounts (for smart bot direction detection)
  String get myAccountsTitle => _t('My Bank & Telebirr Accounts', 'የእኔ ባንክ እና ቴሌብር ሂሳቦች');
  String get myAccountsSubtitle => _t(
    'Helps the bot detect Paid to Me vs. I Paid Importer vs. Direct Transfer',
    'ቦቱ ለእኔ የተከፈለ፣ እኔ የከፈልኩት ወይም ቀጥታ ዝውውር መሆኑን እንዲለይ ያግዛል',
  );
  String get addMyAccount => _t('Add Account', 'ሂሳብ ጨምር');
  String get editMyAccount => _t('Edit Account', 'ሂሳብ አርትዕ');
  String get accountLabelField => _t('Label (e.g. Shop CBE, Personal Telebirr)', 'ስም (ለምሳሌ የሱቅ CBE)');
  String get accountNumberField => _t('Account / Phone Number', 'የሂሳብ / ስልክ ቁጥር');
  String get accountHolderField => _t('Account Holder Name', 'የሂሳቡ ባለቤት ስም');
  String get noOwnAccountsYet => _t(
    'No accounts added yet. Add your CBE, Telebirr, Awash or Abyssinia accounts so the bot knows when a payment is to or from you.',
    'እስካሁን ሂሳብ አልተጨመረም። ቦቱ ለእርስዎ ወይም ከእርስዎ የተከፈለውን እንዲለይ የባንክ እና ቴሌብር ሂሳቦችዎን ያስገቡ።',
  );
  String accountsCountLabel(int n) =>
      n == 1 ? _t('1 account saved', '1 ሂሳብ ተመዝግቧል') : _t('$n accounts saved', '$n ሂሳቦች ተመዝግበዋል');
  String get accountSaved => _t('Account saved', 'ሂሳቡ ተቀምጧል');

  // Phase 1.7 — Team Invite Codes, Extra Accounts, Editable Receipts & Delete
  String get inviteTeamTitle => _t('Invite Admins & Employees', 'አስተዳዳሪዎችን እና ሰራተኞችን ይጋብዙ');
  String get inviteTeamDesc => _t(
    'Share this 6-character code so others can join your live ledger.',
    'ሌሎች ከእርስዎ የቀጥታ መዝገብ ጋር እንዲቀላቀሉ ይህን ባለ 6-ፊደል ኮድ ያጋሩ።',
  );
  String get joinCodeLabel => _t('Join Code', 'የመቀላቀያ ኮድ');
  String get joinCodeOptional => _t('Join Code (optional)', 'የመቀላቀያ ኮድ (አማራጭ)');
  String get joinCodeHint => _t(
    'Leave empty to start a new business as Admin',
    'አዲስ ንግድ እንደ አስተዳዳሪ ለመጀመር ባዶ ይተዉት',
  );
  String get joiningBusinessHint => _t(
    'You will join this business as Employee (Admin can promote you later)',
    'እንደ ሰራተኛ ይቀላቀላሉ (አስተዳዳሪ በኋላ ወደ Admin ማሳደግ ይችላል)',
  );
  String get regenerateCode => _t('New Code', 'አዲስ ኮድ');
  String get codeRegenerated => _t('Join code updated', 'የመቀላቀያ ኮድ ተቀይሯል');
  String get inviteStep1 => _t('1. Partner/staff opens app & taps Create Account', '1. ባልደረባው መተግበሪያውን ከፍቶ መለያ ፍጠር ይጫናል');
  String get inviteStep2 => _t('2. They enter this Join Code during signup', '2. ሲመዘገቡ ይህን የመቀላቀያ ኮድ ያስገባሉ');
  String get inviteStep3 => _t('3. Promote to Admin or set ETB limit & Telegram ID below', '3. ከታች ወደ Admin ያሳድጉ ወይም የብር ገደብና Telegram ID ያስገቡ');
  String get inviteMigrationNeeded => _t(
    'Run supabase/migrations/0003_phase17_invites_and_accounts.sql in Supabase SQL Editor to enable Join Codes.',
    'የመቀላቀያ ኮድ ለማንቃት 0003_phase17_invites_and_accounts.sql በSupabase SQL Editor ያሂዱ።',
  );

  String get extraAccountsTitle => _t('Extra Accounts & Payer Aliases', 'ተጨማሪ ሂሳቦች እና የሌላ ሰው ስሞች');
  String get extraAccountsDesc => _t(
    'Add other bank accounts or friend names so Telegram receipts auto-match this contact.',
    'የቴሌግራም ደረሰኞች በራስ-ሰር እንዲዛመዱ ተጨማሪ የባንክ ሂሳቦችን ወይም የጓደኛ ስሞችን ያስገቡ።',
  );
  String get addExtraAccount => _t('Add Account / Alias', 'ሂሳብ / ስም ጨምር');
  String get editExtraAccount => _t('Edit Account / Alias', 'ሂሳብ / ስም አርትዕ');
  String get aliasLabelField => _t('Label (e.g. Brother CBE, Friend Telebirr)', 'መለያ (ለምሳሌ የወንድም CBE)');

  String get editAndApprove => _t('Edit & Approve', 'አርትዕና አረጋግጥ');
  String get reviewReceiptTitle => _t('Review & Edit Receipt', 'ደረሰኙን ይመልከቱ እና ያርትዑ');
  String get noneUnlinked => _t('— Not linked —', '— አልተገናኘም —');
  String get senderNameOcr => _t('Sender Name (on receipt)', 'የላኪ ስም (በደረሰኙ ላይ)');
  String get receiverNameOcr => _t('Receiver Name (on receipt)', 'የተቀባይ ስም (በደረሰኙ ላይ)');
  String get receiverAccountOcr => _t('Receiver Account', 'የተቀባይ ሂሳብ ቁጥር');
  String get saveSenderToCustomer => _t(
    'Save sender name/account to this customer for future receipts',
    'ለቀጣይ ደረሰኞች የላኪውን ስም/ሂሳብ በዚህ ደንበኛ ስር አስቀምጥ',
  );
  String get saveReceiverToImporter => _t(
    'Save receiver account to this importer for future receipts',
    'ለቀጣይ ደረሰኞች የተቀባዩን ሂሳብ በዚህ አስመጪ ስር አስቀምጥ',
  );

  String get deleteUndo => _t('Delete / Undo', 'ሰርዝ / መልስ');
  String get deleteApprovedTitle => _t('Delete approved receipt?', 'የጸደቀውን ደረሰኝ ይሰረዝ?');
  String get deleteApprovedBody => _t(
    'This removes the recorded payment from your balances and frees the reference number so it can be re-submitted or corrected.',
    'ይህ የተመዘገበውን ክፍያ ከቀሪ ሂሳብዎ ላይ ያነሳል እና የማጣቀሻ ቁጥሩን ነጻ ያደርጋል።',
  );
  String get receiptDeleted => _t('Receipt deleted & balances updated', 'ደረሰኙ ተሰርዞ ሂሳቡ ተስተካክሏል');
  String get adminOnlyDelete => _t('Only an Admin can delete receipts', 'ደረሰኝ መሰረዝ የሚችለው አስተዳዳሪ ብቻ ነው');
  String get paymentDetailsTitle => _t('Payment Details', 'የክፍያ ዝርዝር');
  String get entryDetailsTitle => _t('Entry Details', 'የእዳ ዝርዝር');
  String get sourceTelegram => _t('Telegram receipt', 'የቴሌግራም ደረሰኝ');
  String get sourceManual => _t('Recorded in app', 'በመተግበሪያው የተመዘገበ');
  String get unlinkedParty => _t('Unlinked contact', 'ያልተገናኘ ሰው');
  String get suggestedMatchHint => _t('Auto-matched via saved account/alias', 'በተቀመጠ ሂሳብ/ስም ተዛምዷል');
  String get deletePendingReceiptTitle => _t('Delete receipt entry?', 'ይህን ደረሰኝ ይሰረዝ?');

  // Phase 2 — StoreHouse (Pure Store Management)
  String get storeAppName => _t('StoreHouse', 'መጋዘን');
  String get storeSwitchLabel => _t('Store', 'መጋዘን');
  String get ledgerSwitchLabel => _t('Ledger', 'እዳዎች');
  String get storeSubtitle => _t('Materials in, out & left on shelf', 'የገቡ፣ የወጡ እና የቀሩ እቃዎች');
  String get storeNavOverview => _t('Overview', 'ማጠቃለያ');
  String get storeNavMaterials => _t('Materials', 'እቃዎች');
  String get storeNavMovements => _t('Movements', 'እንቅስቃሴ');
  String get swipeHintToStore => _t('Swipe → Store', 'ወደ መጋዘን →');

  String get storeTotalItems => _t('Total Items', 'ጠቅላላ እቃዎች');
  String get storeInStock => _t('In Stock', 'በመጋዘን ያለ');
  String get storeLowStock => _t('Low Stock', 'እያለቀ ያለ');
  String get storeFinished => _t('Finished', 'ያለቀ');
  String get storeLeftSuffix => _t('left', 'ቀሪ');

  String get storeActionIn => _t('Materials In', 'እቃ ገባ');
  String get storeActionInDesc => _t('Register new goods entering the store', 'ወደ መጋዘን የገቡ አዲስ እቃዎችን መዝግብ');
  String get storeActionOut => _t('Materials Out', 'እቃ ወጣ');
  String get storeActionOutDesc => _t('Record items taken out to shop or buyer', 'ከመጋዘን ወደ ሱቅ ወይም ገዢ የወጡ እቃዎችን መዝግብ');
  String get storeActionAdjust => _t('Adjust Stock', 'ቆጠራ አስተካክል');
  String get storeActionAdjustDesc => _t('Fix damaged, returned, or recounted qty', 'የተበላሸ፣ የተመለሰ ወይም የቆጠራ ልዩነት አስተካክል');
  String get storeNewMaterial => _t('New Material', 'አዲስ እቃ');
  String get storeEditMaterial => _t('Edit Material', 'እቃ አርትዕ');
  String get storeRestock => _t('Restock', 'ጨምር');
  String get storeTakeOut => _t('Take Out', 'አውጣ');
  String get storeNeedsAttention => _t('Low & Finished Materials', 'ያለቁና እያለቁ ያሉ እቃዎች');
  String get storeAllStockHealthy => _t('All materials are well stocked', 'ሁሉም እቃዎች በበቂ ሁኔታ አሉ');
  String get storeMostMoved => _t('Most Moved (30d)', 'በብዛት የተንቀሳቀሱ (30 ቀን)');
  String get storeRecentVouchers => _t('Recent Vouchers', 'የቅርብ ደረሰኞች');
  String get storeNoMaterials => _t('No materials registered yet', 'እስካሁን እቃ አልተመዘገበም');
  String get storeNoVouchers => _t('No store movements recorded yet', 'እስካሁን የመጋዘን እንቅስቃሴ የለም');
  String get storeSearchHint => _t('Search material, category, voucher...', 'እቃ፣ ምድብ ወይም ደረሰኝ ፈልግ...');

  String get storeFieldName => _t('Material Name', 'የእቃው ስም');
  String get storeFieldCategory => _t('Category (optional)', 'ምድብ (አማራጭ)');
  String get storeFieldUnit => _t('Unit', 'መለኪያ');
  String get storeFieldOpeningQty => _t('Opening Qty in Store', 'አሁን መጋዘን ውስጥ ያለ ብዛት');
  String get storeFieldAlertAt => _t('Low-Stock Alert At', 'ማስጠንቀቂያ ገደብ');
  String get storeFieldFromOptional => _t('From (optional)', 'ከየት / ከማን (አማራጭ)');
  String get storeFieldFromHint => _t('e.g. Haji Ahmed or Truck 12', 'ለምሳሌ ሃጂ አህመድ ወይም መኪና 12');
  String get storeFieldToOptional => _t('To (optional)', 'ወዴት / ለማን (አማራጭ)');
  String get storeDefaultToShop => _t('To Shop', 'ወደ ሱቅ');
  /// Translates saved default party labels ("To Shop" / "ወደ ሱቅ") dynamically
  /// when switching language, while leaving custom supplier/buyer names intact.
  String displayStorePartyLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed == 'To Shop' || trimmed == 'ወደ ሱቅ') {
      return storeDefaultToShop;
    }
    return trimmed;
  }
  String get storePickContact => _t('Pick contact', 'ሰው ምረጥ');
  String get storeAddItemLine => _t('Add Material', 'እቃ ጨምር');
  String get storeVoucherNoteHint => _t('Optional note (no ETB debt created)', 'ማስታወሻ (ምንም የብር እዳ አይመዘግብም)');
  String get storeSelectMaterial => _t('Select material', 'እቃ ይምረጡ');
  String get storeQtyLabel => _t('Qty', 'ብዛት');
  String get storeAddOneLineError => _t('Add at least one material with quantity > 0', 'ቢያንስ አንድ እቃና ብዛት ያስገቡ');
  String storeNotEnoughStock(String name, String avail) =>
      _t('Not enough $name in store ($avail left)', '$name በቂ የለም ($avail ብቻ ቀርቷል)');
  String get storeSavedMaterial => _t('Material saved', 'እቃው ተቀምጧል');
  String storeSavedVoucher(String no) => _t('Voucher $no recorded', 'ደረሰኝ $no ተመዝግቧል');
  String get storeDeleteVoucherTitle => _t('Reverse & delete voucher?', 'ይህን ደረሰኝ መሰረዝ ይፈልጋሉ?');
  String get storeDeleteVoucherBody => _t(
    'Material quantities in the store will be restored automatically.',
    'የመጋዘን እቃዎች ብዛት በራስ-ሰር ወደ ቀድሞው ይመለሳል።',
  );
  String get storeVoucherDeleted => _t('Voucher reversed & stock restored', 'ደረሰኙ ተሰርዞ ብዛቱ ተመልሷል');
  String get storeDeleteMaterialTitle => _t('Delete material?', 'እቃው ይሰረዝ?');
  String get storeDeleteMaterialBody => _t(
    'Past voucher history will keep the material name for reference.',
    'ያለፉ ደረሰኞች የእቃውን ስም ለታሪክ ይይዛሉ።',
  );
  String get storeAdjustmentQtyHint => _t('Use + to add, − to subtract', 'ለመጨመር +፣ ለመቀነስ − ይጠቀሙ');
  String get storeMovementHistory => _t('Stock History', 'የእንቅስቃሴ ታሪክ');
  String get storeQuickActions => _t('Quick Store Actions', 'ፈጣን የመጋዘን ተግባራት');
  String get storeFilterEntered => _t('Entered (IN)', 'የገባ (IN)');
  String get storeFilterExited => _t('Exited (OUT)', 'የወጣ (OUT)');
  String get storeFilterAdjusted => _t('Adjusted', 'የተስተካከለ');
  String storeMovementTypeLabel(String type) {
    switch (type) {
      case 'stockIn':
        return _t('Entered Store', 'ወደ መጋዘን ገባ');
      case 'stockOut':
        return _t('Exited Store', 'ከመጋዘን ወጣ');
      default:
        return _t('Adjusted', 'ተስተካከለ');
    }
  }
  String storeAfterPreview(String after, String unit) =>
      _t('→ $after $unit left', '→ $after $unit ይቀራል');
  String storeItemsCount(int count) =>
      count == 1 ? _t('1 item', '1 እቃ') : _t('$count items', '$count እቃዎች');

  // Phase 2.1 — Pack/Unit Conversion & Variants
  String get storePackUnitSection => _t('Pack / Box Conversion (optional)', 'የካርቶን / ጥቅል ልወጣ (አማራጭ)');
  String get storePackUnitDesc => _t(
    'Enter by carton/box and exit by pcs — stock converts automatically.',
    'በካርቶን አስገብተው በፍሬ ማውጣት ይችላሉ — ቆጠራው በራስ-ሰር ይቀየራል።',
  );
  String get storeBaseUnitLabel => _t('Smallest Unit (e.g. pcs, kg)', 'ትንሹ መለኪያ (ለምሳሌ pcs, kg)');
  String get storePackUnitLabel => _t('Bulk Unit (e.g. carton, box)', 'ትልቁ መለኪያ (ለምሳሌ carton, box)');
  String storePerPackLabel(String pack, String base) =>
      _t('How many $base in 1 $pack?', 'በ1 $pack ውስጥ ስንት $base አለ?');
  String get storeVariantsSection => _t('Variants / Sizes (optional)', 'መጠኖች / አይነቶች (አማራጭ)');
  String get storeVariantsDesc => _t(
    'Group sizes under one material (e.g. Lead Roll: 150g, 200g, 250g).',
    'የተለያዩ መጠኖችን በአንድ እቃ ስር ይመዝግቡ (ለምሳሌ 150g, 200g, 250g)።',
  );
  String get storeAddVariant => _t('Add Variant', 'መጠን ጨምር');
  String get storeVariantLabelHint => _t('e.g. 150g, 200g, 12mm', 'ለምሳሌ 150g, 200g, 12mm');
  String get storeSelectVariant => _t('Select size / variant', 'መጠን / አይነት ይምረጡ');
  String get storeUnitLabel => _t('Unit', 'መለኪያ');
  String get storeTotalLabel => _t('Total', 'ጠቅላላ');

  // Phase 2.2 — 3-Tier Units & Expandable Variants
  String get storeSingleUnitMode => _t('Single Unit', 'አንድ መለኪያ');
  String get storePackConversionMode => _t('Pack Conversion', 'የጥቅል / ካርቶን ልወጣ');
  String get storeOuterUnitLabel => _t('Outer / Bulk Unit', 'ትልቁ መለኪያ');
  String get storeMiddleUnitToggle => _t('Add inner packet / box level', 'የውስጥ ፓኬት / ሳጥን ደረጃ ጨምር');
  String get storeMiddleUnitLabel => _t('Inner Pack Unit', 'የውስጥ ጥቅል መለኪያ');
  String get storeSmallestUnitLabel => _t('Smallest Unit', 'ትንሹ መለኪያ');
  String storeCountPerUnit(String inner, String outer) =>
      _t('$inner per 1 $outer', 'በ1 $outer ውስጥ ስንት $inner');
  String get storeUnitsMustDiffer => _t(
    'Each unit level must be different (e.g. carton, packet, pcs)',
    'እያንዳንዱ መለኪያ የተለያየ መሆን አለበት (ለምሳሌ carton, packet, pcs)',
  );
  String get storeEnterCountGreaterOne => _t(
    'Enter a number greater than 1',
    'ከ1 የሚበልጥ ቁጥር ያስገቡ',
  );
  String storeVariantCount(int n) =>
      n == 1 ? _t('1 variant', '1 አይነት') : _t('$n variants', '$n አይነቶች');
  String storeLowCount(int n) => _t('$n low', '$n እያለቀ');
  String storeOutCount(int n) => _t('$n finished', '$n አልቋል');
  String storeInStockCount(int n) => _t('$n ok', '$n አለ');
  String get storeVariantNameLabel => _t('Variant / Size Name', 'የመጠን / አይነት ስም');
  String get storeThresholdLabel => _t('Alert At', 'ማስጠንቀቂያ');
  String get storeCustomUnitHint => _t('Or type custom unit', 'ወይም ሌላ መለኪያ ይጻፉ');
  String get storeLivePreview => _t('Conversion Preview', 'የልወጣ ምሳሌ');
  String get storeShowVariants => _t('Show variants', 'አይነቶችን አሳይ');
  String get storeHideVariants => _t('Hide variants', 'አይነቶችን ደብቅ');

  // Phase 2.3 — Alert At unit selector & per-batch pack-size override
  String storeAlertPreview(String text) =>
      _t('Low stock alert at $text', 'ማስጠንቀቂያ: $text ሲቀር');
  String get storePackOverrideToggle =>
      _t('Different pack size?', 'የተለየ የእሽግ መጠን?');
  String storePackSizeThisVoucher(String base, String pack) =>
      _t('Actual $base per 1 $pack (this batch)', 'በዚህ ጭነት በ1 $pack ውስጥ ያለ $base');
  String get storeResetDefault => _t('Default', 'መደበኛ');

  // Phase 2.4 — Per-variant pack sizes & Voucher Detail sheet
  String get storeVariantCustomPack =>
      _t('Custom pack size for this variant', 'ለዚህ አይነት የተለየ የእሽግ መጠን');
  String storeVariantPackDefault(String formula) =>
      _t('Default: $formula', 'መደበኛ: $formula');
  String storeVariantPackLabel(String base, String pack) =>
      _t('$base in 1 $pack', 'በ1 $pack ውስጥ ስንት $base');
  String get storeVoucherDetails => _t('Voucher Details', 'የደረሰኝ ዝርዝር');
  String get storeVoucherDate => _t('Date & Time', 'ቀን እና ሰዓት');
  String get storeVoucherParty => _t('From / To', 'ከ / ወደ');
  String get storeVoucherLineItems => _t('Materials', 'እቃዎች');
  String get storeVoucherSummary => _t('Summary', 'ማጠቃለያ');
  String get storeVoucherReverseDelete =>
      _t('Reverse & Delete Voucher', 'ደረሰኙን ሰርዝና ብዛት መልስ');
  String get storeTapForDetails => _t('Tap for details', 'ዝርዝር ለማየት ይንኩ');
  String get storeVoucherTotalMoved => _t('Total Base Units', 'ጠቅላላ መጠን');
}
