/// @docImport 'collection.dart';
/// @docImport 'collection_controller.dart';
/// @docImport 'ui/collection_cards.dart';
/// @docImport 'ui/collection_table.dart';
library;

import 'package:flutter/foundation.dart';

/// Where a list stood as its view left the screen: how far its rows were
/// scrolled, and the row last opened, while it was still in sight. The view
/// that takes its place starts there, with the focus on that row.
///
/// A view makes one as it goes ([CollectionTable.onLeave],
/// [CollectionCards.onLeave]) and starts from one
/// ([CollectionTable.initialPosition], [CollectionCards.initialPosition]).
/// A [Collection] keeps it on its [CollectionController], which outlives the
/// view when the list gives its place to a record's page and gets it back.
@immutable
class const CollectionPosition({
  /// How far down the rows were scrolled.
  final double offset = 0,

  /// How far down the page of a sliver table was scrolled, while it had not
  /// reached the rows yet and [offset] says nothing; 0 once it had, and in
  /// a view that scrolls its own rows.
  final double pageOffset = 0,

  /// How far across a table was scrolled; 0 in a card view.
  final double crossOffset = 0,

  /// The row opened last, by its row key, or null when none was. A table
  /// also leaves it out once the row has been scrolled out of sight.
  final Object? opened,

  /// How far below the top of the rows [opened] sat. A table puts it back
  /// there, so rows that came or went above it while the list was away do
  /// not move it. In a sliver table, whose rows scroll with the page, it is
  /// measured from the top of the page instead.
  final double openedTop = 0,

  /// Whether the keyboard opened [opened]: a table that rings the row it
  /// comes back to only then ([CollectionTable.ringOnReturn] false) rings
  /// it.
  final bool openedByKeyboard = false,
}) {
  @override
  String toString() =>
      'CollectionPosition($offset, $crossOffset'
      '${pageOffset == 0 ? '' : ', page at $pageOffset'}, opened: $opened at '
      '$openedTop${openedByKeyboard ? ', by keyboard' : ''})';
}
