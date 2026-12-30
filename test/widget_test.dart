import 'package:flutter_test/flutter_test.dart';
import 'package:trade_ledger/core/auth_identifier.dart';
import 'package:trade_ledger/core/formatters.dart';
import 'package:trade_ledger/data/ledger_repository.dart';
import 'package:trade_ledger/main.dart';
import 'package:trade_ledger/models/ledger_models.dart';
import 'package:trade_ledger/models/store_models.dart';
import 'package:trade_ledger/state/ledger_controller.dart';

void main() {
  group('3-Party Debt Engine Accounting', () {
    late LedgerController controller;

    setUp(() async {
      final emptySnapshot = LedgerSnapshot(
        contacts: [
          Contact(
            id: 'imp_1',
            name: 'Importer A',
            role: ContactRole.importer,
            phone: '+251911000001',
            createdAt: DateTime(2026, 1, 1),
          ),
          Contact(
            id: 'cust_1',
            name: 'Customer B',
            role: ContactRole.customer,
            phone: '+251911000002',
            createdAt: DateTime(2026, 1, 1),
          ),
        ],
        entries: [
          LedgerEntry(
            id: 'e_imp',
            type: LedgerEntryType.importerIntake,
            contactId: 'imp_1',
            itemSummary: 'Cement 100 bags',
            amount: 100000,
            issueDate: DateTime(2026, 12, 1),
            dueDate: DateTime(2026, 12, 15),
          ),
          LedgerEntry(
            id: 'e_cust',
            type: LedgerEntryType.customerSale,
            contactId: 'cust_1',
            linkedImporterId: 'imp_1',
            itemSummary: 'Cement 100 bags',
            amount: 112000,
            issueDate: DateTime(2026, 12, 2),
            dueDate: DateTime(2026, 12, 16),
          ),
        ],
        payments: const [],
        settings: const BusinessSettings(
          businessName: 'Test Trade',
          openingCash: 20000,
        ),
      );

      controller = LedgerController(MemoryLedgerRepository(emptySnapshot));
      await controller.init();
    });

    test('Pending direct-to-importer transfer does not reduce settled balances',
        () async {
      await controller.addPayment(
        type: PaymentType.directToImporter,
        amount: 100000,
        customerId: 'cust_1',
        importerId: 'imp_1',
        channel: PaymentChannel.cbe,
        referenceNo: 'FT12345',
        verificationStatus: VerificationStatus.pending,
        date: DateTime(2026, 12, 5),
      );

      expect(controller.totalReceivable, 112000);
      expect(controller.totalPayable, 100000);
      expect(controller.cashOnHand, 20000);
      expect(controller.pendingPassThroughTotal, 100000);
      expect(
        controller.customerBalances.first.projectedBalance,
        12000,
      );
      expect(
        controller.importerBalances.first.projectedBalance,
        0,
      );
    });

    test('Confirmed direct-to-importer lowers both debts and keeps cash flat',
        () async {
      await controller.addPayment(
        type: PaymentType.directToImporter,
        amount: 100000,
        customerId: 'cust_1',
        importerId: 'imp_1',
        channel: PaymentChannel.cbe,
        referenceNo: 'FT99999',
        verificationStatus: VerificationStatus.pending,
        date: DateTime(2026, 12, 5),
      );

      final payId = controller.payments.first.id;
      await controller.updateVerificationStatus(
        payId,
        VerificationStatus.confirmed,
      );

      expect(controller.totalReceivable, 12000);
      expect(controller.totalPayable, 0);
      expect(controller.cashOnHand, 20000); // unchanged!
      expect(controller.pendingPassThroughTotal, 0);
    });

    test('Customer paid to me and trader paid importer adjust cash accurately',
        () async {
      // Customer pays remaining margin (12,000) directly to trader
      await controller.addPayment(
        type: PaymentType.customerToTrader,
        amount: 12000,
        customerId: 'cust_1',
        channel: PaymentChannel.telebirr,
        verificationStatus: VerificationStatus.confirmed,
        date: DateTime(2026, 12, 6),
      );

      expect(controller.totalReceivable, 100000);
      expect(controller.totalPayable, 100000);
      expect(controller.cashOnHand, 32000); // 20,000 + 12,000

      // Trader pays importer 15,000 from own cash
      await controller.addPayment(
        type: PaymentType.traderToImporter,
        amount: 15000,
        importerId: 'imp_1',
        channel: PaymentChannel.cash,
        verificationStatus: VerificationStatus.confirmed,
        date: DateTime(2026, 12, 7),
      );

      expect(controller.totalPayable, 85000);
      expect(controller.cashOnHand, 17000); // 32,000 - 15,000
    });

    test('Disputed pass-through transfer never reduces official debt', () async {
      await controller.addPayment(
        type: PaymentType.directToImporter,
        amount: 50000,
        customerId: 'cust_1',
        importerId: 'imp_1',
        channel: PaymentChannel.awash,
        verificationStatus: VerificationStatus.disputed,
        date: DateTime(2026, 12, 8),
      );

      expect(controller.totalReceivable, 112000);
      expect(controller.totalPayable, 100000);
      expect(controller.disputedPassThroughs.length, 1);
    });
  });

  testWidgets('TradeLedger boots and toggles EN <-> Amharic', (tester) async {
    await tester.pumpWidget(
      TradeLedgerApp(repository: MemoryLedgerRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Customers Owe You'), findsOneWidget);
    expect(find.text('You Owe Importers'), findsOneWidget);
    expect(find.text('አማ'), findsOneWidget);

    await tester.tap(find.text('አማ'));
    await tester.pumpAndSettle();

    expect(find.text('ደንበኞች የሚከፍሉዎት'), findsOneWidget);
    expect(find.text('ለአስመጪዎች የሚከፍሉት'), findsOneWidget);
    expect(find.text('EN'), findsOneWidget);
  });

  group('Phase 1.5 Approval Limits & Receipt Duplicate Protection', () {
    test('Employee can approve under limit, blocked over limit & duplicates',
        () async {
      final controller = LedgerController(MemoryLedgerRepository());
      await controller.init();

      // Switch to Employee (Dawit, 20,000 ETB limit)
      await controller.setActiveMember('usr_staff_1');
      expect(controller.activeMember.isAdmin, isFalse);

      // 1) Under-limit clean receipt (15,000 ETB) -> Employee can approve
      final clean = controller.pendingReceipts
          .firstWhere((r) => r.id == 'rcpt_1');
      final okErr = await controller.approveReceipt(clean);
      expect(okErr, isNull);

      // 2) Over-limit receipt (95,000 ETB) -> Blocked for Employee
      final overLimit = controller.pendingReceipts
          .firstWhere((r) => r.id == 'rcpt_2');
      final limitErr = await controller.approveReceipt(overLimit);
      expect(limitErr, isNotNull);

      // 3) Switch to Co-Admin (multi-admin support!) -> Can approve 95,000 ETB
      await controller.setActiveMember('usr_coadmin');
      expect(controller.activeMember.isAdmin, isTrue);
      final adminErr = await controller.approveReceipt(overLimit);
      expect(adminErr, isNull);

      // 4) Duplicate reference (FT26348ABY91) -> Blocked even for Admin
      final dup = controller.pendingReceipts
          .firstWhere((r) => r.id == 'rcpt_3');
      final dupErr = await controller.approveReceipt(dup);
      expect(dupErr, isNotNull);
    });
  });

  group('AuthIdentifier normalization', () {
    test('normalizes Ethiopian phone, username, and email cleanly', () {
      expect(
        AuthIdentifier.toAuthEmail('0911245810'),
        'p_251911245810@tradeledger.local',
      );
      expect(
        AuthIdentifier.toAuthEmail('+251 911-245-810'),
        'p_251911245810@tradeledger.local',
      );
      expect(
        AuthIdentifier.toAuthEmail('Abel'),
        'u_abel@tradeledger.local',
      );
      expect(
        AuthIdentifier.toAuthEmail('Owner@Shop.com'),
        'owner@shop.com',
      );
      expect(AuthIdentifier.isValid('0911245810'), isTrue);
      expect(AuthIdentifier.isValid('ab'), isFalse);
      expect(AuthIdentifier.isValid('bad@email'), isFalse);
    });

    test('formats initials cleanly without parentheses', () {
      expect(AppFormatters.initials('Ahmed (Admin)'), 'AA');
      expect(AppFormatters.initials('Abebe (Owner)'), 'AO');
      expect(AppFormatters.initials('Dawit'), 'DA');
    });

    test('saves, updates, and deletes own business accounts', () async {
      final controller = LedgerController(MemoryLedgerRepository());
      await controller.init();
      expect(controller.settings.ownAccounts, isEmpty);

      final addErr = await controller.addOwnAccount(
        label: 'Shop CBE',
        channel: PaymentChannel.cbe,
        accountNumber: '1000238491023',
        holderName: 'Abdi Electronic',
      );
      expect(addErr, isNull);
      expect(controller.settings.ownAccounts.length, 1);

      final saved = controller.settings.ownAccounts.first;
      final restored = BusinessAccount.fromJson(saved.toJson());
      expect(restored.accountNumber, '1000238491023');
      expect(restored.channel, PaymentChannel.cbe);

      await controller.deleteOwnAccount(saved.id);
      expect(controller.settings.ownAccounts, isEmpty);
    });
  });

  group('Phase 1.7 Editable Receipts, Extra Accounts & Delete/Undo', () {
    test(
        'Editable approval overrides channel/parties, saves friend & extra accounts, and auto-matches future receipts',
        () async {
      final controller = LedgerController(MemoryLedgerRepository());
      await controller.init();

      // Switch to Owner (Admin)
      final cust = controller.customers.first;
      final imp = controller.importers.first;

      final sub = controller.pendingReceipts.firstWhere((r) => r.id == 'rcpt_1');
      final edited = sub.copyWith(
        suggestedPaymentType: PaymentType.directToImporter,
        channel: PaymentChannel.awash,
        matchedCustomerId: cust.id,
        matchedImporterId: imp.id,
        senderName: 'Dawit Friend Payer',
        senderAccount: '0132099887766',
        receiverName: 'Haji Brother Trading',
        receiverAccount: '10008877665544',
        amount: 14500,
        referenceNo: 'FT-EDITED-01',
      );

      final err = await controller.approveReceipt(
        edited,
        saveSenderToCustomer: true,
        saveReceiverToImporter: true,
      );
      expect(err, isNull);

      // Verify edited payment was recorded with overridden channel & amount
      final recorded = controller.payments
          .firstWhere((p) => p.referenceNo == 'FT-EDITED-01');
      expect(recorded.channel, PaymentChannel.awash);
      expect(recorded.amount, 14500);
      expect(recorded.customerId, cust.id);
      expect(recorded.importerId, imp.id);
      expect(recorded.source, 'telegram');

      // Verify friend account was saved onto Customer and alt account onto Importer
      final updatedCust = controller.contactById(cust.id)!;
      final updatedImp = controller.contactById(imp.id)!;
      expect(
        updatedCust.extraAccounts
            .any((a) => a.holderName == 'Dawit Friend Payer'),
        isTrue,
      );
      expect(
        updatedImp.extraAccounts
            .any((a) => a.accountNumber == '10008877665544'),
        isTrue,
      );

      // Future receipt from friend or to second account auto-matches!
      expect(
        controller
            .suggestContactForReceipt(
              isImporter: false,
              name: 'DAWIT FRIEND PAYER',
              account: '0132099887766',
            )
            ?.id,
        cust.id,
      );
      expect(
        controller
            .suggestContactForReceipt(
              isImporter: true,
              name: 'Haji Brother',
              account: '10008877665544',
            )
            ?.id,
        imp.id,
      );

      // JSON round-trip preserves extraAccounts
      final restored = Contact.fromJson(updatedImp.toJson());
      expect(restored.extraAccounts.length, updatedImp.extraAccounts.length);

      // Deleting the approved receipt removes the payment & frees the ref!
      final approvedSub = controller.receiptSubmissions
          .firstWhere((r) => r.id == 'rcpt_1');
      expect(approvedSub.createdPaymentId, recorded.id);
      final delErr = await controller.deleteApprovedReceipt(approvedSub);
      expect(delErr, isNull);
      expect(
        controller.payments.any((p) => p.id == recorded.id),
        isFalse,
      );
      expect(controller.hasDuplicateReference('FT-EDITED-01'), isFalse);
      expect(
        controller.receiptSubmissions.any((r) => r.id == 'rcpt_1'),
        isFalse,
      );
    });
  });

  group('Phase 2 StoreHouse Management', () {
    test(
        'Multi-item IN & OUT vouchers update stock, block over-withdrawals, reverse cleanly, and have zero ETB debt impact',
        () async {
      final controller = LedgerController(MemoryLedgerRepository());
      await controller.init();

      final initialReceivable = controller.totalReceivable;
      final initialPayable = controller.totalPayable;
      final initialCash = controller.cashOnHand;

      // Add 2 new materials
      final matA = await controller.addStoreMaterial(
        name: 'Iron Sheet',
        category: 'Roofing',
        unit: 'pcs',
        openingQty: 10,
        lowStockThreshold: 5,
      );
      final matB = await controller.addStoreMaterial(
        name: 'Nails 4inch',
        category: 'Hardware',
        unit: 'kg',
        openingQty: 2,
        lowStockThreshold: 4,
      );
      expect(matB.isLowStock, isTrue);

      // Multi-item IN voucher (optional empty From label)
      final inRes = await controller.createStoreVoucher(
        type: StoreMovementType.stockIn,
        lines: [
          (materialId: matA.id, variantId: null, qty: 20, unit: null, factorOverride: null),
          (materialId: matB.id, variantId: null, qty: 10, unit: null, factorOverride: null),
        ],
      );
      expect(inRes.error, isNull);
      expect(inRes.voucher!.voucherNo, startsWith('IN-'));
      expect(controller.materialById(matA.id)!.currentQty, 30);
      expect(controller.materialById(matB.id)!.currentQty, 12);

      // Block OUT voucher requesting more than left
      final badOut = await controller.createStoreVoucher(
        type: StoreMovementType.stockOut,
        partyLabel: 'To Shop',
        lines: [(materialId: matB.id, variantId: null, qty: 50, unit: null, factorOverride: null)],
      );
      expect(badOut.error, isNotNull);
      expect(controller.materialById(matB.id)!.currentQty, 12);

      // Valid multi-item OUT voucher (defaults to "To Shop")
      final outRes = await controller.createStoreVoucher(
        type: StoreMovementType.stockOut,
        partyLabel: 'To Shop',
        lines: [
          (materialId: matA.id, variantId: null, qty: 30, unit: null, factorOverride: null),
          (materialId: matB.id, variantId: null, qty: 5, unit: null, factorOverride: null),
        ],
      );
      expect(outRes.error, isNull);
      expect(outRes.voucher!.partyLabel, 'To Shop');
      expect(controller.materialById(matA.id)!.isFinished, isTrue);
      expect(controller.materialById(matB.id)!.currentQty, 7);

      // Zero ETB debt/cash side-effects!
      expect(controller.totalReceivable, initialReceivable);
      expect(controller.totalPayable, initialPayable);
      expect(controller.cashOnHand, initialCash);

      // Reverse/delete OUT voucher restores exact stock
      final delErr = await controller.deleteStoreVoucher(outRes.voucher!.id);
      expect(delErr, isNull);
      expect(controller.materialById(matA.id)!.currentQty, 30);
      expect(controller.materialById(matB.id)!.currentQty, 12);

      // JSON round-trip preserves storeMaterials and storeVouchers
      final backup = LedgerSnapshot.fromJson(
        (await MemoryLedgerRepository(
          LedgerSnapshot(
            contacts: controller.contacts,
            entries: controller.entries,
            payments: controller.payments,
            settings: controller.settings,
            storeMaterials: controller.storeMaterials,
            storeVouchers: controller.storeVouchers,
          ),
        ).load())
            .toJson(),
      );
      expect(backup.storeMaterials.length, controller.storeMaterials.length);
      expect(backup.storeVouchers.length, controller.storeVouchers.length);
    });

    test('Pack/unit conversion: enter 1 carton (24 pcs), exit 1 pcs -> 23 pcs left',
        () async {
      final controller = LedgerController(MemoryLedgerRepository());
      await controller.init();

      final bolts = await controller.addStoreMaterial(
        name: 'Anchor Bolts',
        category: 'Hardware',
        unit: 'pcs',
        packUnit: 'carton',
        unitsPerPack: 24,
        openingQty: 0,
        lowStockThreshold: 12,
      );

      // Enter 1 carton
      final inRes = await controller.createStoreVoucher(
        type: StoreMovementType.stockIn,
        lines: [
          (materialId: bolts.id, variantId: null, qty: 1, unit: 'carton', factorOverride: null),
        ],
      );
      expect(inRes.error, isNull);
      expect(controller.materialById(bolts.id)!.currentQty, 24);
      expect(
        inRes.voucher!.items.first.formatMovementQty(),
        '+1 carton (+24 pcs)',
      );
      expect(
        controller.materialById(bolts.id)!.formatStock(28),
        '1 carton + 4 pcs',
      );

      // Exit 1 pcs (NOT 1 carton!)
      final outRes = await controller.createStoreVoucher(
        type: StoreMovementType.stockOut,
        partyLabel: 'To Shop',
        lines: [
          (materialId: bolts.id, variantId: null, qty: 1, unit: 'pcs', factorOverride: null),
        ],
      );
      expect(outRes.error, isNull);
      expect(controller.materialById(bolts.id)!.currentQty, 23);
      expect(outRes.voucher!.items.first.formatMovementQty(), '−1 pcs');
      expect(
        controller.materialById(bolts.id)!.formatStock(23),
        '23 pcs',
      );
    });

    test('Variants under 1 parent material: Lead Roll 150g, 200g, 250g',
        () async {
      final controller = LedgerController(MemoryLedgerRepository());
      await controller.init();

      final leadRoll = await controller.addStoreMaterial(
        name: 'Lead Roll',
        category: 'Roofing',
        unit: 'roll',
        variants: const [
          StoreVariant(id: 'v150', label: '150g', currentQty: 10, lowStockThreshold: 3),
          StoreVariant(id: 'v200', label: '200g', currentQty: 5, lowStockThreshold: 3),
          StoreVariant(id: 'v250', label: '250g', currentQty: 0, lowStockThreshold: 3),
        ],
      );
      expect(leadRoll.effectiveQty, 15);
      expect(leadRoll.isLowStock, isTrue); // because 250g is 0!

      // Exit 4 of 150g and add 6 of 250g
      final outRes = await controller.createStoreVoucher(
        type: StoreMovementType.stockOut,
        partyLabel: 'To Shop',
        lines: [
          (materialId: leadRoll.id, variantId: 'v150', qty: 4, unit: 'roll', factorOverride: null),
        ],
      );
      expect(outRes.error, isNull);
      final updated = controller.materialById(leadRoll.id)!;
      expect(updated.variantById('v150')!.currentQty, 6);
      expect(updated.variantById('v200')!.currentQty, 5);
      expect(updated.effectiveQty, 11);
      expect(outRes.voucher!.items.first.displayName, 'Lead Roll (150g)');

      // Reverse restores 150g to 10
      await controller.deleteStoreVoucher(outRes.voucher!.id);
      expect(controller.materialById(leadRoll.id)!.variantById('v150')!.currentQty, 10);
    });

    test(
        '3-tier unit conversion (1 carton = 4 packet = 40 pcs), duplicate guard, and variant status counts',
        () async {
      final controller = LedgerController(MemoryLedgerRepository());
      await controller.init();

      final screws = await controller.addStoreMaterial(
        name: 'Self-Tapping Screws',
        category: 'Hardware',
        unit: 'pcs',
        midUnit: 'packet',
        unitsPerMid: 10,
        packUnit: 'carton',
        unitsPerPack: 40,
        openingQty: 0,
        lowStockThreshold: 20,
      );

      expect(screws.availableUnits.length, 3);
      expect(screws.conversionFormula, '1 carton = 4 packet = 40 pcs');
      expect(screws.formatConversionLine(200), '5 carton = 20 packet = 200 pcs');

      // Enter 2 carton (= 80 pcs)
      await controller.createStoreVoucher(
        type: StoreMovementType.stockIn,
        lines: [
          (materialId: screws.id, variantId: null, qty: 2, unit: 'carton', factorOverride: null),
        ],
      );
      expect(controller.materialById(screws.id)!.currentQty, 80);

      // Exit 1 packet (= 10 pcs) -> 70 pcs left
      final pktOut = await controller.createStoreVoucher(
        type: StoreMovementType.stockOut,
        lines: [
          (materialId: screws.id, variantId: null, qty: 1, unit: 'packet', factorOverride: null),
        ],
      );
      expect(pktOut.error, isNull);
      expect(controller.materialById(screws.id)!.currentQty, 70);
      expect(
        pktOut.voucher!.items.first.formatMovementQty(),
        '−1 packet (−10 pcs)',
      );

      // Exit 3 pcs -> 67 pcs left (1 carton + 2 packet + 7 pcs)
      await controller.createStoreVoucher(
        type: StoreMovementType.stockOut,
        lines: [
          (materialId: screws.id, variantId: null, qty: 3, unit: 'pcs', factorOverride: null),
        ],
      );
      expect(
        controller.materialById(screws.id)!.formatStock(67),
        '1 carton + 2 packet + 7 pcs',
      );

      // 2-tier formatting: 5 bag = 500 pcs
      final bagItem = await controller.addStoreMaterial(
        name: 'IC 1998',
        unit: 'pcs',
        packUnit: 'bag',
        unitsPerPack: 100,
        openingQty: 500,
      );
      expect(bagItem.formatConversionLine(500), '5 bag = 500 pcs');

      // Guard against accidental packUnit == unit (never duplicate options!)
      final badLegacy = StoreMaterial(
        id: 'legacy_1',
        name: 'Legacy Carton',
        unit: 'carton',
        packUnit: 'carton',
        unitsPerPack: 500,
        currentQty: 8,
        createdAt: DateTime(2026),
      );
      expect(badLegacy.hasPackUnit, isFalse);
      expect(badLegacy.availableUnits.length, 1);

      // Per-variant counts accuracy
      final backlight = StoreMaterial(
        id: 'bl_1',
        name: 'LG Back Light',
        unit: 'pcs',
        variants: const [
          StoreVariant(id: 'v1', label: '10 light', currentQty: 6, lowStockThreshold: 3),
          StoreVariant(id: 'v2', label: '8 light', currentQty: 2, lowStockThreshold: 3),
        ],
        createdAt: DateTime(2026),
      );
      expect(backlight.inStockVariantCount, 1);
      expect(backlight.lowVariantCount, 1);
      expect(backlight.finishedVariantCount, 0);
    });

    test(
        'Phase 2.3: bestDisplayUnit preserves pack unit on Edit & per-batch factorOverride handles 500 vs 350 pcs/carton',
        () async {
      // 1) bestDisplayUnit across 3 tiers (1 carton = 6 packet = 120 pcs)
      final tiered = StoreMaterial(
        id: 'm_tier',
        name: 'Panel Strip',
        unit: 'pcs',
        midUnit: 'packet',
        unitsPerMid: 20,
        packUnit: 'carton',
        unitsPerPack: 120,
        currentQty: 360,
        lowStockThreshold: 360,
        createdAt: DateTime(2026),
      );
      expect(tiered.bestDisplayUnit(360), (qty: 3.0, unit: 'carton'));
      expect(tiered.bestDisplayUnit(140), (qty: 7.0, unit: 'packet'));
      expect(tiered.bestDisplayUnit(145), (qty: 145.0, unit: 'pcs'));
      expect(tiered.bestDisplayUnit(0), (qty: 0.0, unit: 'carton'));

      // 2) Per-batch pack-size override (500 pcs/carton vs 350 pcs/carton)
      final controller = LedgerController(MemoryLedgerRepository());
      await controller.init();

      final connectors = await controller.addStoreMaterial(
        name: 'LED Connector',
        category: 'Lighting',
        unit: 'pcs',
        packUnit: 'carton',
        unitsPerPack: 500,
        openingQty: 0,
        lowStockThreshold: 200,
      );

      final res = await controller.createStoreVoucher(
        type: StoreMovementType.stockIn,
        lines: [
          (
            materialId: connectors.id,
            variantId: null,
            qty: 1,
            unit: 'carton',
            factorOverride: 500,
          ),
          (
            materialId: connectors.id,
            variantId: null,
            qty: 1,
            unit: 'carton',
            factorOverride: 350,
          ),
        ],
      );
      expect(res.error, isNull);
      expect(controller.materialById(connectors.id)!.currentQty, 850);
      expect(
        res.voucher!.items[0].formatMovementQty(),
        '+1 carton (+500 pcs)',
      );
      expect(
        res.voucher!.items[1].formatMovementQty(),
        '+1 carton (+350 pcs)',
      );
    });

    test(
        'Phase 2.4: per-variant pack sizes (500 vs 350 pcs/carton), JSON round-trip, and Amharic wording',
        () async {
      final controller = LedgerController(MemoryLedgerRepository());
      await controller.init();

      final connectors = await controller.addStoreMaterial(
        name: 'Wire Connector',
        category: 'Electrical',
        unit: 'pcs',
        packUnit: 'carton',
        unitsPerPack: 500,
        variants: const [
          StoreVariant(
            id: 'v_500',
            label: '500/ctn',
            currentQty: 0,
            lowStockThreshold: 500,
            unitsPerPack: 500,
          ),
          StoreVariant(
            id: 'v_350',
            label: '350/ctn',
            currentQty: 0,
            lowStockThreshold: 350,
            unitsPerPack: 350,
          ),
        ],
      );

      expect(connectors.hasCustomVariantPackSizes, isTrue);

      // Entering 1 carton into each variant uses EACH variant's own pack size automatically!
      final inRes = await controller.createStoreVoucher(
        type: StoreMovementType.stockIn,
        partyLabel: 'Supplier A',
        lines: [
          (
            materialId: connectors.id,
            variantId: 'v_500',
            qty: 1,
            unit: 'carton',
            factorOverride: null,
          ),
          (
            materialId: connectors.id,
            variantId: 'v_350',
            qty: 1,
            unit: 'carton',
            factorOverride: null,
          ),
        ],
      );
      expect(inRes.error, isNull);
      final updated = controller.materialById(connectors.id)!;
      final v500 = updated.variantById('v_500')!;
      final v350 = updated.variantById('v_350')!;
      expect(v500.currentQty, 500);
      expect(v350.currentQty, 350);
      expect(updated.formatStock(v500.currentQty, variant: v500), '1 carton');
      expect(updated.formatStock(v350.currentQty, variant: v350), '1 carton');
      expect(
        updated.formatConversionLine(v350.currentQty, variant: v350),
        '1 carton = 350 pcs',
      );
      expect(
        updated.bestDisplayUnit(v350.currentQty, variant: v350),
        (qty: 1.0, unit: 'carton'),
      );
      expect(inRes.voucher!.items[0].formatMovementQty(), '+1 carton (+500 pcs)');
      expect(inRes.voucher!.items[1].formatMovementQty(), '+1 carton (+350 pcs)');

      // JSON round-trip preserves custom per-variant unitsPerPack
      final restored = StoreMaterial.fromJson(updated.toJson());
      expect(restored.variantById('v_350')!.unitsPerPack, 350);
      expect(restored.variantById('v_500')!.unitsPerPack, 500);

      // Amharic wording & dynamic party label conversion check
      expect(controller.strings.displayStorePartyLabel('To Shop'), 'To Shop');
      expect(controller.strings.displayStorePartyLabel('ወደ ሱቅ'), 'To Shop');
      expect(controller.strings.displayStorePartyLabel('Biruk'), 'Biruk');
      await controller.toggleLanguage();
      expect(controller.strings.storePackOverrideToggle, 'የተለየ የእሽግ መጠን?');
      expect(controller.strings.displayStorePartyLabel('To Shop'), 'ወደ ሱቅ');
      expect(controller.strings.displayStorePartyLabel('ወደ ሱቅ'), 'ወደ ሱቅ');
      expect(controller.strings.displayStorePartyLabel('Biruk'), 'Biruk');
    });
  });

  testWidgets('StoreHouse navigation tabs switch cleanly without resetting',
      (tester) async {
    await tester.pumpWidget(
      TradeLedgerApp(repository: MemoryLedgerRepository()),
    );
    await tester.pumpAndSettle();

    // Jump to StoreHouse via the top pill button
    await tester.tap(find.text('Store'));
    await tester.pumpAndSettle();
    expect(find.text('StoreHouse'), findsOneWidget);

    // Tap Materials tab and verify it switches cleanly and stays on Materials
    await tester.tap(find.text('Materials'));
    await tester.pumpAndSettle();
    expect(find.text('Materials'), findsWidgets);
    expect(find.text('Total Items'), findsNothing);

    // Tap Movements tab
    await tester.tap(find.text('Movements'));
    await tester.pumpAndSettle();
    expect(find.text('Total Items'), findsNothing);

    // Tap Settings tab inside StoreHouse
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Language / ቋንቋ'), findsOneWidget);

    // Return to Overview tab
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();
    expect(find.text('Total Items'), findsOneWidget);

    // Go to Materials, switch back to Ledger via top pill, then return to Store
    await tester.tap(find.text('Materials'));
    await tester.pumpAndSettle();
    expect(find.text('Total Items'), findsNothing);

    await tester.tap(find.text('Ledger').first);
    await tester.pumpAndSettle();
    expect(find.text('Customers Owe You'), findsOneWidget);

    await tester.tap(find.text('Store'));
    await tester.pumpAndSettle();
    // Keep-alive preserves Materials tab cleanly
    expect(find.text('Total Items'), findsNothing);
  });
}
