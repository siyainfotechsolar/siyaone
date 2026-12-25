class SolarPresets {
  SolarPresets._();

  static const String defaultCompanyName = 'My Solar Business';

  static const String defaultTermsAndConditions =
      '1. Proposal validity is as mentioned above.\n'
      '2. Components will be supplied according to specifications in this proposal.\n'
      '3. Installation and commissioning will be carried out as mutually agreed.\n'
      '4. Additional work outside the approved scope may be charged separately.\n'
      '5. Government subsidy is subject to eligibility and approval by the concerned authorities.\n'
      '6. Net metering and DISCOM approvals are subject to applicable rules and procedures.\n'
      '7. Payment terms will be as mutually agreed.\n'
      '8. Subsidy disbursement timelines are controlled by the relevant authorities.';

  static const String subsidyDisclaimer =
      'Government subsidy is subject to applicable PM Surya Ghar scheme guidelines, '
      'consumer eligibility, system capacity, technical compliance, inspection and '
      'approval by the concerned authorities. Actual subsidy amount and disbursement '
      'are not guaranteed by the solar vendor.';

  static const String defaultWhatsAppMessage =
      'Dear Customer,\n'
      'Please find attached your Solar Proposal / Invoice.\n'
      'Thank you for choosing us!';

  static String proposalWhatsAppMessage({
    required String customerName,
    required String proposalNumber,
    String companyName = '',
  }) {
    final greeting = customerName.trim().isEmpty
        ? 'Dear Customer,'
        : 'Dear ${customerName.trim()},';
    final sender =
        companyName.trim().isEmpty ? 'Solar Team' : companyName.trim();
    return '$greeting\n'
        'Greetings from $sender!\n'
        'Please find attached your Solar Proposal ($proposalNumber).\n'
        'Thank you for choosing $sender.\n'
        'Regards,\n'
        '$sender';
  }

  static String invoiceWhatsAppMessage({
    required String customerName,
    required String invoiceNumber,
    String companyName = '',
  }) {
    final greeting = customerName.trim().isEmpty
        ? 'Dear Customer,'
        : 'Dear ${customerName.trim()},';
    final sender =
        companyName.trim().isEmpty ? 'Solar Team' : companyName.trim();
    return '$greeting\n'
        'Greetings from $sender!\n'
        'Please find attached your Invoice ($invoiceNumber).\n'
        'Thank you for choosing $sender.\n'
        'Regards,\n'
        '$sender';
  }

  static const List<String> systemTypes = ['On-grid', 'Off-grid', 'Hybrid'];

  static const List<String> panelBrands = [
    'Waaree',
    'Adani Solar',
    'Tata Power Solar',
    'Vikram Solar',
    'Luminous',
    'RenewSys',
    'Goldi Solar',
    'Saatvik',
    'Other',
  ];

  static const List<String> inverterBrands = [
    'Growatt',
    'Deye',
    'Sungrow',
    'Luminous',
    'UTL',
    'Polycab',
    'Havells',
    'Solis',
    'GoodWe',
    'Other',
  ];

  static const List<String> structureTypes = [
    'Standard GI Hot-Dip',
    'Elevated GI Structure',
    'Tin-Shed Rail Mount',
    'Aluminium Anodized',
    'Ground Mount GI',
    'Custom Structure',
  ];

  static const List<String> units = [
    'Nos',
    'Set',
    'kW',
    'Watt',
    'Meter',
    'Lot',
    'Box',
    'Unit',
    'As Required',
  ];

  static const List<double> commonGstRates = [5.0, 12.0, 18.0, 28.0];

  static const List<String> commonHsnCodes = [
    '8541', // Solar PV Modules / Complete Solar System
    '8504', // Solar Inverter / PCU
    '7308', // Mounting Structure
    '8544', // Solar DC / AC Cables
    '8537', // ACDB / DCDB Protection Box
    '8535', // Earthing / Lightning Arrester
    '9954', // Installation & Commissioning Services (SAC)
  ];

  /// Returns a standard Indian GST HSN/SAC code suggestion for a solar item.
  static String suggestHsnCode(String description, {String category = ''}) {
    final text = '$description $category'.toLowerCase();
    if (text.contains('inverter') || text.contains('pcu')) return '8504';
    if (text.contains('cable') || text.contains('wire') || text.contains('connector')) {
      return '8544';
    }
    if (text.contains('structure') || text.contains('mounting')) return '7308';
    if (text.contains('acdb') || text.contains('dcdb') || text.contains('mcb') || text.contains('spd')) {
      return '8537';
    }
    if (text.contains('earthing') || text.contains('lightning')) return '8535';
    if (text.contains('install') ||
        text.contains('commission') ||
        text.contains('metering') ||
        text.contains('labour') ||
        text.contains('service') ||
        text.contains('transport')) {
      return '9954';
    }
    return '8541';
  }
}
