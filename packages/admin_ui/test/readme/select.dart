// The sample under "Picking one value" in README.md, verbatim from
// `regionFilter` down. docs_barrels_readme_test.dart fails when the two
// differ.

import 'package:admin_ui/admin_ui.dart';
import 'package:material_ui/material_ui.dart';

class Region {
  final String name;
  final String continent;

  const Region(this.name, this.continent);
}

class Filters {
  Region? region;
}

const regions = [
  Region('Flanders', 'Europe'),
  Region('Kyushu', 'Asia'),
  Region('Ontario', 'North America'),
];

Widget regionFilter(Filters filters, StateSetter setState) => Select<Region?>(
  value: filters.region,
  options: [
    for (final region in regions)
      SelectOption(value: region, label: region.name, group: region.continent),
  ],
  hint: 'Any region',
  clearable: true,
  width: 200,
  onChanged: (region) => setState(() => filters.region = region),
);
