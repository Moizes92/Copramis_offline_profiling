import 'package:copramis_tool/app/shared/widgets/forms/standard_dropdown_menu.dart';

/// Dropdown options for farm form
class FarmDropdownOptions {
  static const List<DropdownOption> sizeUnits = [
    DropdownOption(value: 'ACRES', label: 'Acres'),
    DropdownOption(value: 'HECTARES', label: 'Hectares'),
  ];

  static const List<DropdownOption> landOwnership = [
    DropdownOption(value: 'OWN', label: 'Own'),
    DropdownOption(value: 'LEASE', label: 'Lease'),
    DropdownOption(value: 'COMMUNAL', label: 'Communal'),
    DropdownOption(value: 'OTHER', label: 'Other'),
  ];

  static const List<DropdownOption> currentLandUse = [
    DropdownOption(value: 'FALLOW', label: 'Fallow'),
    DropdownOption(value: 'CROP', label: 'Crop'),
    DropdownOption(value: 'PASTURE', label: 'Pasture'),
    DropdownOption(value: 'MIXED', label: 'Mixed'),
  ];

  static const List<DropdownOption> soilTypes = [
    DropdownOption(value: 'SANDY', label: 'Sandy'),
    DropdownOption(value: 'LOAMY', label: 'Loamy'),
    DropdownOption(value: 'CLAY', label: 'Clay'),
    DropdownOption(value: 'OTHER', label: 'Other'),
  ];

  static const List<DropdownOption> farmingTypes = [
    DropdownOption(value: 'MIXED', label: 'Mixed Farming'),
    DropdownOption(value: 'CROP_ONLY', label: 'Crop Only Farming'),
    DropdownOption(value: 'LIVESTOCK_ONLY', label: 'Livestock Only Farming'),
    DropdownOption(value: 'ORGANIC', label: 'Organic Farming'),
    DropdownOption(value: 'INTENSIVE', label: 'Intensive Farming'),
    DropdownOption(value: 'SUBSISTENCE', label: 'Subsistence Farming'),
    DropdownOption(value: 'COMMERCIAL', label: 'Commercial Farming'),
    DropdownOption(value: 'AGROFORESTRY', label: 'Agroforestry'),
    DropdownOption(value: 'OTHER', label: 'Other'),
  ];

  static const List<DropdownOption> attachmentTypes = [
    DropdownOption(value: 'TITLE_DEED', label: 'Title Deed'),
    DropdownOption(value: 'CUSTOMARY_DEED', label: 'Customary Deed'),
    DropdownOption(
      value: 'INTRODUCTION_LETTER_VEO_MEO',
      label: 'Introduction Letter from VEO/MEO',
    ),
  ];
}
