import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sunurja_solar/data/db/database_helper.dart';
import 'package:sunurja_solar/data/models/customer.dart';
import 'package:sunurja_solar/data/models/customer_site.dart';
import 'package:sunurja_solar/data/models/proposal.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late DatabaseHelper db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('siya_phase3_test_');
    db = DatabaseHelper.forTest(
      p.join(tempDir.path, 'phase3_test.db'),
      vendorId: 'vendor-p3-1',
    );
    await db.database;
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Extended Customer fields persist & search covers village, taluka, consumer no',
      () async {
    final id = await db.insertCustomer(
      const Customer(
        name: 'Rameshbhai Patel',
        mobile: '9825012345',
        alternateMobile: '9825054321',
        address: 'Plot 12, Patel Nagar',
        village: 'Karamsad',
        taluka: 'Anand',
        district: 'Anand',
        consumerNumber: 'MGVCL-998877',
        sanctionLoad: '5 kW',
        monthlyUnits: 420,
        customerType: 'Residential',
        remarks: 'East-facing RCC roof',
      ),
    );
    final loaded = await db.getCustomerById(id);
    expect(loaded, isNotNull);
    expect(loaded!.alternateMobile, '9825054321');
    expect(loaded.effectiveVillage, 'Karamsad');
    expect(loaded.taluka, 'Anand');
    expect(loaded.sanctionLoad, '5 kW');
    expect(loaded.monthlyUnits, 420);
    expect(loaded.customerType, 'Residential');
    expect(loaded.remarks, 'East-facing RCC roof');

    final byTaluka = await db.getCustomers(query: 'Anand');
    expect(byTaluka.length, 1);
    final byConsumer = await db.getCustomers(query: 'MGVCL-998877');
    expect(byConsumer.length, 1);
  });

  test('CustomerSite DC capacity formula, structure estimator & multiple sites per customer',
      () async {
    expect(CustomerSite.calculateTotalDcKw(550, 6), 3.3);
    expect(CustomerSite.calculateTotalDcKw(600, 10), 6.0);

    final structure = CustomerSite.estimateStructureFromSite(
      roofType: 'RCC',
      roofLengthFt: 25,
      roofWidthFt: 12,
      panelQty: 6,
      structureHeightFt: 5,
      panelGapIn: 1,
    );
    expect(structure.giPipe40x40, greaterThan(0));
    expect(structure.giPipe80x40, greaterThan(0));
    expect(structure.totalPipeQty, greaterThan(0));
    expect(structure.estimatedPipeWeight, greaterThan(0));

    final custId = await db.insertCustomer(
      const Customer(name: 'Multi Site Owner', mobile: '9911223344'),
    );

    final s1Id = await db.saveCustomerSite(
      CustomerSite(
        customerId: custId,
        siteName: 'Residence Terrace',
        roofType: 'RCC',
        roofLength: 25,
        roofWidth: 15,
        panelBrand: 'Waaree',
        panelModel: 'Bi-550',
        panelWattage: 550,
        panelQuantity: 6,
        totalDcKw: CustomerSite.calculateTotalDcKw(550, 6),
        inverterBrand: 'Growatt',
        inverterAcKw: '3 kW',
        giPipe40x40: structure.giPipe40x40,
        giPipe80x40: structure.giPipe80x40,
        totalPipeQty: structure.totalPipeQty,
        estimatedPipeWeight: structure.estimatedPipeWeight,
        structureCost: structure.structureCost,
        electricalMaterials: ElectricalMaterialItem.defaultChecklist(),
        materialCost: 45000,
        labourCost: 6000,
        totalSiteCost: 51000,
        agreedAmount: 195000,
      ),
    );
    final s2Id = await db.saveCustomerSite(
      CustomerSite(
        customerId: custId,
        siteName: 'Farm Borewell Shed',
        roofType: 'Tin Shed',
        panelBrand: 'Adani',
        panelWattage: 540,
        panelQuantity: 10,
        totalDcKw: CustomerSite.calculateTotalDcKw(540, 10),
        agreedAmount: 290000,
      ),
    );

    expect(s1Id, isPositive);
    expect(s2Id, isPositive);

    final sitesForCustomer = await db.getCustomerSites(customerId: custId);
    expect(sitesForCustomer.length, 2);
    final residence = sitesForCustomer.firstWhere(
      (s) => s.siteName == 'Residence Terrace',
    );
    expect(residence.totalDcKw, 3.3);
    expect(residence.electricalMaterials.length, 8);
  });

  test('Component Master seeds Section 9 categories', () async {
    final cats = await db.getCategories(includeInactive: true);
    final names = cats.map((c) => c.name).toSet();
    expect(
      names,
      containsAll([
        'Solar Panels',
        'Inverters',
        'Structure',
        'ACDB / DCDB',
        'Cables',
        'Earthing',
        'Electrical Accessories',
        'Installation',
        'Other Components',
      ]),
    );
  });

  test('Panel & Inverter-only proposal copy keeps non-panel/inverter items & original intact',
      () async {
    final origId = await db.saveProposal(
      const Proposal(
        proposalNumber: 'SS-PROP-2026-0001',
        proposalDate: '2026-12-01',
        validityDate: '2026-12-16',
        customerName: 'Kiranbhai Shah',
        customerMobile: '9898112233',
        systemCapacityKw: 3.3,
        panelBrand: 'Waaree',
        panelModel: '550Wp Mono',
        panelWattage: 550,
        panelQuantity: 6,
        inverterBrand: 'Polycab',
        inverterCapacity: '3 kW',
        grandTotal: 185000,
        items: [
          ProposalItem(
            description: 'Solar PV Modules',
            brandName: 'Waaree',
            quantity: 6,
            unit: 'Nos',
            rate: 14000,
            amount: 84000,
            itemCategory: 'Solar Panels',
          ),
          ProposalItem(
            description: 'On-Grid Solar Inverter',
            brandName: 'Polycab',
            quantity: 1,
            unit: 'Nos',
            rate: 32000,
            amount: 32000,
            itemCategory: 'Inverters',
          ),
          ProposalItem(
            description: 'GI Hot-Dip Structure',
            brandName: 'Apollo',
            quantity: 1,
            unit: 'Set',
            rate: 18000,
            amount: 18000,
            itemCategory: 'Structure',
          ),
          ProposalItem(
            description: 'ACDB / DCDB Protection Box',
            quantity: 1,
            unit: 'Set',
            rate: 4500,
            amount: 4500,
            itemCategory: 'ACDB / DCDB',
          ),
        ],
      ),
    );

    final orig = await db.getProposalById(origId);
    expect(orig, isNotNull);
    expect(orig!.items[0].isPanelOrInverter, true);
    expect(orig.items[1].isPanelOrInverter, true);
    expect(orig.items[2].isPanelOrInverter, false);
    expect(orig.items[3].isPanelOrInverter, false);

    final draft = await db.prepareClonedProposal(orig);
    expect(draft.id, isNull);
    expect(draft.proposalNumber, isNot(orig.proposalNumber));
    expect(draft.copiedFromProposalId, origId);

    // Replace only panel & inverter details
    final updatedItems = [
      draft.items[0].copyWith(
        brandName: 'Tata Power Solar',
        quantity: 6,
        rate: 15500,
        amount: 93000,
      ),
      draft.items[1].copyWith(
        brandName: 'Growatt',
        rate: 35000,
        amount: 35000,
      ),
      draft.items[2],
      draft.items[3],
    ];
    final newId = await db.saveProposal(
      draft.copyWith(
        panelBrand: 'Tata Power Solar',
        inverterBrand: 'Growatt',
        grandTotal: 197000,
        items: updatedItems,
      ),
    );

    final origAfter = await db.getProposalById(origId);
    final copiedAfter = await db.getProposalById(newId);

    expect(origAfter!.panelBrand, 'Waaree');
    expect(origAfter.inverterBrand, 'Polycab');
    expect(origAfter.grandTotal, 185000);

    expect(copiedAfter!.panelBrand, 'Tata Power Solar');
    expect(copiedAfter.inverterBrand, 'Growatt');
    expect(copiedAfter.copiedFromProposalId, origId);
    expect(copiedAfter.items[2].description, 'GI Hot-Dip Structure');
    expect(copiedAfter.items[2].rate, 18000);
    expect(copiedAfter.items[3].rate, 4500);
  });
}
