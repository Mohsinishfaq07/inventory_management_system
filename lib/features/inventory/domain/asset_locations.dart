/// Allowed asset site locations (Firestore rules + UI must stay in sync).
const List<String> assetLocationOptions = <String>[
  'PTB',
  'Interview room',
  'aviation',
  'kohsar block',
  'pttf',
];

/// Dropdown sentinel: pair with a free-text field for a custom place name.
const String assetLocationOther = 'Other';

/// Preset [assetLocationOptions] plus [assetLocationOther] for pickers that allow custom text.
List<String> get assetLocationOptionsWithOther =>
    <String>[...assetLocationOptions, assetLocationOther];
