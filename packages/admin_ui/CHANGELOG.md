# Changelog

## 0.2.0

- A list can keep what it shows in its page's address, with the new
  `CollectionAddress`: the filters, the sort, the search, the page, the rows
  per page and the saved view, as in
  `/orders?status.in=paid~packed&sort=-placedAt&page=2`. A reload and the
  browser's back button find the list as it was, where it went back to its
  first page with no filter, and a copied link opens the same list for someone
  else. It works with any router: the page hands it the address's query
  parameters and writes back the ones it gives. "A list in its address" in the
  README shows how. `CollectionAddress.parametersOf` makes a link to a
  filtered list.
- `CollectionController.setQuery` replaces the filters, the sort, the search
  and the page at once, and reads the rows once.
- A `FilterBar` no longer fails on a condition of another kind than its field,
  such as one in a view saved before the field changed. The field shows as not
  set.
- The browser's tab is named after the page, "Order 1042 · My admin", where
  every page had the app's name alone and open records could not be told
  apart. So are the entries of the browser's history and a bookmark. A
  `PageScaffold` gives its `title`, followed by the `title` of your
  `MaterialApp`, and nothing is to be done. `PageScaffold.browserTitle` gives
  the tab another name, for a page that greets the user or that has no title,
  and `BrowserTitle` names a page or a side sheet outside a `PageScaffold`. An
  app whose `MaterialApp` has no `title`, or that names its tab itself, with
  Flutter's `Title` or otherwise, sees no change.
- A `FieldBinder` can take over an `AssetRefField`, or add to it, with the new
  `bindAsset`: a translation lens shows the picture's alternative text in the
  form, where the field edits it in a dialog. It answers null by default,
  which keeps the field as it was.
- A `FieldBinder` can do the same to a gallery, an `AssetListField`, with the
  new `bindAssetList`, which gets the gallery's pictures in order.
- A divider of a `SplitView` with sizes (`initialSizes`, `firstSize` or
  `secondSize`) stays under the pointer. It fell behind when several moves came
  in one frame, as from a fast mouse: only the last one counted.
- Moving a divider of a `SplitView` with two or more sized panes, in a view too
  small for them, resizes the panes beside it alone. The other sized pane took
  the room, so the divider went too far and Enter could not restore the pane it
  had collapsed. The panes now keep the sizes on screen from then on, and no
  longer grow back to their earlier ones as the view widens.
- What opens a page can be a link in a browser. Give it the page's address
  beside its callback: `Collection.rowUri`, `CollectionTable.rowUri`,
  `SliverCollectionTable.rowUri`, `CollectionCards.cardUri`,
  `KanbanBoard.cardUri`, and `uri` on `NavItem`, `StatCard`, `AttentionItem`,
  `ListRow`, `TextLink`, `Crumb` and `Tappable`. ⌘ or Ctrl and a click, a
  middle click, or ⌘ or Ctrl and Enter then open the page in another tab,
  Shift and a click in another window, a right-click offers to copy the
  address, and the browser shows it in its status bar. A plain click calls the
  callback as before, through your router and the leave guards. A checkbox or
  a button in a row keeps its own clicks.
- A `rowMenu` over rows that are links starts with "Open in new tab" and "Copy
  link" in a browser, whose own menu it covers
  (`CollectionMessages.openInNewTab` and `copyLink`, new in every language).
- A form's text field saves what is typed again after its text was replaced
  while all of it was selected, by Discard for instance. Where the new text was
  shorter, the field showed what was typed next and the form never got it, with
  Save still disabled. Removing a row of a `RecordListField` that way could put
  an error in place of the next row's field.
- `SelectOption` takes `enabled`. False greys the option out and refuses it, in
  a `Select` and in a `MultiSelectBody`, whichever way they are drawn: a choice
  that exists but can't be made now, with its `description` to say why. The
  keys pass over it, and a screen reader hears it as disabled. A `Select` whose
  value is disabled shows it and changes to another; a multi-choice neither
  adds nor removes one.
- A `SaveCluster` too wide for its row cuts Save's label (else the commit's)
  once its status has no message left to give. Only a compact one did: beside
  a Cancel button, a long label at a large text size ran past the edge of its
  dialog.
- Shift ticks a run of rows, in `CollectionTable`, `SliverCollectionTable` and
  `CollectionCards`: Shift and a click on a box, or Shift+Space, takes every
  row from the last one ticked to that one, where it ticked that one alone.
  After a box was cleared it clears them. Shift again on another row moves the
  end of the run. In a table, Shift+↑/↓ ticks row by row; it only moved the
  focused cell. `onSelectionChanged` is called once for the whole run.
- Ctrl+A or ⌘A ticks every row of the page while the keyboard is in a list
  that ticks rows, and Escape clears them, on every page. Ctrl+A selected the
  page's text, and Escape did nothing. In a dialog, the first Escape clears
  the ticks and the next one closes it.
- A mouse click on a card of a `CollectionCards` that ticks its cards puts the
  keyboard on that card, as one on a table's row does, with no ring until a
  key is pressed.
- In such a card, a field takes a space again and Space presses a button.
  Space ticked the card instead.
- Shift and a click on a button or a checkbox no longer selects the text
  before it. It did when the button was held for a tenth of a second.
- `SpellCheck.spellingsOf` gives the likely spellings of a word, for a text
  that is no `TextField` and opens a menu of its own, such as a rich text
  editor's. Its `SpellingMarks` already said which words to underline.
- A text whose first change comes in one go, set by the app or pasted, is
  checked again: a `SpellCheck` missed that change, and left it unchecked until
  the next one.
- A `SliverCollectionTable` no longer follows a record that moved away. Where
  the row at the top of the screen went to another place in a refresh, as in a
  list sorted by last activity when that record has news, the page scrolled
  after it, to the top of the list. The rows around it now stay where they
  are, and so they do when it left the list. Near the top of the page, rows a
  refresh adds above no longer push the others down by a few pixels.
- A `CollectionTable`'s focused cell goes to the last row when fewer are left
  than it was down, as after a search. It was past the end: no row showed the
  ring, and Enter still opened one.
- The keyboard on a row's open detail stays on it as rows come and go above,
  and goes back to its row as the detail closes. It stayed at the same height
  in the table, on another record's row.
- A `SplitView` divider dragged past a pane's smallest size waits there until
  the pointer is back on it. It left at once, and stayed off the pointer by as
  much until the release.
- Two quick presses of an arrow key on a `SplitView` divider beside a pane with
  a size of its own, or of Alt and an arrow on a table's header, count as two.
  Where the screen was slow to redraw, only one did.
- The crop of an `ImageCropper` no longer falls behind the mouse in a quick
  drag, nor stays off it after one past the image's edge. Nor does the image
  under a fixed frame.
- A corner of an `ImageCropper` that keeps its ratio follows the mouse up and
  down too: only sideways counted. Past the opposite corner the crop stays at
  its smallest; it grew again.
- An `ImageCropper` that your app makes read-only while its crop is dragged, as
  during a save, leaves the crop as it is, and brings it back under the mouse
  once it can change again. Each move of the mouse threw an error. One that
  your app turns or flips during a drag goes on from the new crop.
- A finger takes the corner of an `ImageCropper` it lands on, in a page or a
  dialog that scrolls. The corner had to be under it 36 pixels later, so
  dragging one inward moved the whole crop.
- A table's column dragged wider and back in one quick movement ends where the
  mouse left it. It could keep the wider width, and report it.
- Back from the detail of a `ListDetail`, the focus is on the row it was
  opened from. Where the detail covers the list, it was in the search box if
  that had been used before the row.
- In a table with `shrinkWrap` that is given less height than its rows need, an
  open detail keeps its height as it scrolls out of sight. The rows under it
  jumped up by as much.
- A `CollectionToolbar` goes back to one line when a filter set from
  `FilterBar.more` is cleared with its own menu open. It kept the lines the
  filter had needed until another menu opened and closed.
- On a `KanbanBoard`, Alt and an arrow pressed again moves the same card on.
  The keyboard fell on another card after the first press, and the second one
  moved that card. It now stays on the card, with its ring, and the board
  scrolls to where the card lands: in a long column, once the page has saved
  the move, in another column than the one asked for, or back where it was
  when the save fails. If the page then sorts the card within its column, it
  may go out of sight, and the keys still move it. If another window is in
  front as the page makes the move, the keyboard is still lost.
- A move picked from a card's ⋯ menu leaves the keyboard on that card too.
  From a menu opened with the mouse or a finger, it scrolls nothing, as a drop
  does not.
- A card of a `KanbanBoard` keeps the keyboard and its open menu as other
  cards come and go above it, or a column is added before its own, which
  keeps its scroll. The menu closed, and the keyboard went to another card.
- The keyboard stays on a `KanbanBoard` when the card it is on goes from it.
  Alt and an arrow then move nothing, where they moved another card, which
  the keyboard had fallen on. Tab or an arrow goes to the card now in its
  place, Shift+Tab or the up arrow to the one before. From a column left
  empty they go to the first card of the next column that has one, or of the
  one before.
- A card held near a side of a `KanbanBoard`, or anywhere past it at the
  board's height, over a panel beside the board too, scrolls the board. Near
  the top or the bottom of a column's cards, or over the column's header, it
  scrolls that column. Both start slowly. A column out of sight could be
  reached only with the wheel. A card picked up beside an edge scrolls nothing
  until it has come 8 px nearer to that edge.
- A card drops on the column that is under the pointer when it is let go. After
  the wheel scrolled the board under a still pointer, it dropped on the column
  that was there before.
- Escape puts back a dragged card of a `KanbanBoard`, or a dragged row of a
  `Tree`, with nothing moved. In a dialog, it closed the dialog instead and
  left the card in the air.
- "Drop here" goes from the empty columns of a `KanbanBoard` whenever a drag
  ends. It stayed when a refresh or a scroll had taken the dragged card out of
  its column. A card dragged as its board goes from the page goes with it; it
  hung over the next page until the button was let go.
- One card is dragged at a time on a `KanbanBoard`. A second finger picked up
  a second card.
- Every column of a `KanbanBoard` needs an `id` of its own: two with the same
  one now throw in a debug build, on a board that only shows its cards too.
  They were drawn, and a card moved to either was reported with the same `to`.
- A `Tree`'s rows start to scroll slowly when a dragged row is held at an edge,
  where they went at full speed at once, and a row picked up beside an edge
  scrolls nothing until it has come 8 px nearer to that edge.
- A `Tree` lets a dragged row go when a refresh takes it out of `roots`, or
  when a folder closes over it. The tree failed to draw.
- A long pop-up stays on the screen and scrolls in it. A field's history, from
  about 15 versions, ran past the bottom of the window, its oldest ones out of
  reach; a help text, a thread's quote over its messages and a `LanguagePill`
  with more languages than the window holds did the same. The heading of the
  history stays over its versions, and the reply field under the comments.
- A `MultiSelectBody` whose chosen values fill the screen still opens its
  list. It had no height at all, or a line of one: there was no room above
  the field nor under it. It now takes room for a search box and three rows,
  over part of the field. So do the kit's other menus, for three rows, where a
  tall trigger or a short window leaves them less on either side. For a
  popover of your own, `PopoverMenuSurface.leastHeight` is the height
  `fitAvailableHeight` never goes under.
- Page Up and Page Down scroll the open popover when it has more to show,
  whether the keyboard is in it or on its button. They scrolled the page,
  which closed the popover: what did not fit could not be read without a
  mouse.
- `TextDiff` and `InlineDiff.words` compare long texts. 20,000 characters froze
  the page for over half a second, and 60,000 ran out of memory; they now
  take a few hundredths of a second, a third of one when the two texts have
  little in common. What they find in texts of up to about 500 words is
  unchanged. A `TextDiff` compares its texts once, not each time it is built.
- The items of a collapsed `Sidebar` stay where they are as the rail opens
  under the pointer. A `NavSection`'s label is taller than the rule that
  stands for it in the rail, so each one moved the items under it 17px down:
  from the second section on, a click on the icon the pointer rested on
  opened the item above it.
- A `CollectionToolbar`'s search box is named by its `searchHint` alone. A
  screen reader read every text of the page as its name, its title and the
  pager's count included, on a page with no semantics node of its own around
  the toolbar. `searchKey`, new, is the box's key, to find it by in a test.
- With a field in error, the tooltip of a disabled Save says so in a form
  with no change yet, "1 field needs attention", where `FormActions` and
  `FormSaveBar` said "No changes": a new record whose Save had been pressed
  empty, under `requireChanges: false`, could not be saved for want of a
  name, not of changes.
- `OptionalDateField` takes `clearable`, as the `DateBody` in it does: false
  leaves the × out, for a date that may start unset and then only changes.
- ↑ and ↓ move the caret in a text field, and select with Shift, in an app
  that does not run in a browser. Under an `AdminScope`, or in any
  `TextSelectionArea`, the caret stayed where it was and each press logged an
  error: in a note of several lines it could not go from one line to the next.
  Nor did it with Ctrl+P and Ctrl+N on macOS. In a browser the caret did move;
  the error that Shift with either arrow logged there, and each arrow alone in
  a `MentionField`, is gone.
- The text of a `LogView`, of a `JsonView` and of recovery codes can be
  selected with the mouse on a page under an `AdminScope`, as in any
  `TextSelectionArea` inside another: a drag selected nothing there, so there
  was nothing to copy. A press there is the inner area's alone, and the menu
  of a right-click opens as it is pressed, as elsewhere on the page. It lets go
  of what was selected on the page around it, so the text that looks selected
  is the one that is copied.
- Ctrl+A or ⌘A in a `LogView`, or Select all in its menu, takes the whole log.
  It took only the lines near the view, so a copy held a few dozen lines of a
  log of thousands, with nothing to say so; after a click in a log and a scroll
  it also logged an error. The lines the reader scrolls to show as selected,
  and lines that arrive later join in. Shift with a click or an arrow then
  leaves a long log selected as a whole.
- Ctrl+A or ⌘A in a `JsonView`, or Select all in its menu, takes the whole
  document, and copies it as indented JSON. It took the lines near the view
  alone, and of those only the ones a click does not fold, so what was copied
  was not JSON; with the keyboard on a line, it was that line's value. What is
  folded or cut short is copied in full. While a search hides some of the lines,
  it takes the others. Tab to a line lets go of the selection.
- A quick mouse click on a line of a `JsonView` that folds or wraps brings the
  keyboard to the view, as a slower one does, and any click on another line, so
  Ctrl+A after it is not the page's. With text selected on the page around the
  view, a quick click on a line that folds or wraps leaves the keyboard, and that
  text, as they are.
- Page Down, and the other keys that scroll, move the lines of a `JsonView`
  after a click in it. They moved the page. Where every line is in sight they
  still do.
- A `LogView` dragged to another place in a `Repeater`, or in another list that
  is put in order by dragging, can be clicked and selected as before. Each click
  in it logged an error from then on, as did select-all, and a right-click
  opened no menu.
- After a click in a `LogView` or a `JsonView` and a scroll past the line
  clicked, Shift with an arrow no longer logs an error.
- In a browser, a drag that starts beside a text, or between two, selects in
  every `TextSelectionArea`, as in a desktop app. In a dialog, in a side sheet
  and between two recovery codes it selected nothing.
- A drag across the lines of a `JsonView` keeps each line it has passed. Most
  drags copied only the last one. A line that a click folds, opens or wraps is
  still left out, as every tap target is.
- Text copied from a page under an `AdminScope`, or from any
  `TextSelectionArea`, keeps the lines and the columns it has on the screen.
  An address came out as `Ada Lovelace12 High StreetLondon`, and the rows of a
  table as one word. There is now a line break between two lines, a tab
  between two columns and a space between two texts side by side; what
  `onSelectionChanged` is given has them too. A row of a `CollectionTable` is
  one line whatever its cells hold, with a tab for each column, so it pastes
  into a spreadsheet as a row. A right-to-left page's lines are copied from
  the right. Text that is not drawn, such as that of a tab kept behind the one
  shown, is left out, and so are an `Avatar`'s initials.
- A drag in one cell of a table selects that cell alone. A little below its
  line, or on the second of two lines, it took the rest of the row too.
- A right-click, a double-click or a triple-click where there is no text
  selects nothing. It selected the word nearest to it, however far: a click on
  a blank part of the page, or on a button that is off, highlighted a word
  elsewhere, and in a browser a right-click beside three selected lines left
  only one word of them to copy.
- A drag across a form no longer selects, and copies, the hint of each of its
  fields. A filled field kept its hint in the copy, though no longer shown:
  `Customer name` beside the customer's name. A masked field's template and a
  code editor's line numbers are left out too.
- A field's own button held a tenth of a second, such as the eye of a password
  field, leaves the field its cursor.
- Text in a pop-up that looks selectable is. A `HoverCard`'s, and that of a
  field's help, history, comments and "Edited" popover, showed the text cursor
  and could not be selected: a drag now selects it, and a hover card stays
  open while some of its text is. The text of any other `Popover`, and of a
  sidebar opened from its rail, shows the ordinary cursor. In a `Popover` of
  your own, put a `TextSelectionArea` around text worth copying.
- A copy of the page leaves out what is open over it: a popover, a sidebar
  opened from its rail, the card that says why a table's cell refused a draft.
- On the web, the page opened by a click on a table's row offers Copy again on
  a right-click, and so does a dialog opened from a text field with a menu of
  its own. With a `rowMenu`, or in a `ContextMenuRegion`, the browser's own menu
  was turned off for the whole page while the pointer was over the rows, and a
  page built meanwhile gave it no word to copy, however long after. The
  browser's menu now stays closed only where the kit opens one: it opens on a
  table's header and on a row with no menu, where nothing did, or only
  "Select all".
- On the web with Flutter 3.47, a page built again while the pointer is over a
  row with a menu, or a text field with a menu of its own, keeps its content and
  its selection. It turned red in debug, and in release its text could no longer
  be copied, or the whole page went grey.
- Assistive technology finds the rows and cells of a `CollectionTable` where
  they are drawn after the table has come to lie deeper in the widget tree, as
  when, on the web, a page opened by a click on a row with a menu is built
  again. They were all placed at the table's corner, and a debug build logged
  errors.
- On the web, a right-click on text with a selection area of its own (a
  `SelectionArea`, a `TextSelectionArea`, a `LogView`, a `JsonView`) in a
  `ContextMenuRegion`, or in a row with a menu, opens the browser's own menu,
  as it does elsewhere on a page. Flutter's Copy and "Select all" opened there.
- On the web, a right-click on a tab with a `menu` opens that menu alone. The
  browser's own opened on top of it.
- A tab whose `menu` is an empty list is a tab with none: it has no caret, and
  a right-click is left to its text and to the browser. An empty box opened.
- On the web, a menu opened with the context-menu key is no longer covered by
  the browser's own, on a table's row, a tab or a `ContextMenuRegion`.
- On the web, a right-click on an entry of an open menu no longer opens the
  browser's own on top of it, but for an entry that is a link (`MenuItem.uri`).
- On a Mac, Control and a click opens the menu that a right-click does, on a
  table's row, a tab or a `ContextMenuRegion`, and nothing else. It opened the
  row, switched to the tab or pressed the button instead. A row with no menu
  keeps the click, and so do a text field and text with a selection area of its
  own in a row or a region: there a browser opens its own menu, where none
  opened.
- On the web, a right-click in a text field that is being typed in opens the
  browser's own menu in a table with a `rowMenu` and in a `ContextMenuRegion`
  too, as it does in any other field: with Paste over the line of text, and the
  page's menu in the room around it. Flutter's Cut, Copy and Paste opened over
  the whole field, and still do in one that does not have the keyboard.
- On the web, a right-click on an `HtmlElementView` in a `ContextMenuRegion`,
  or in a row with a menu, opens the browser's own menu. Nothing opened.
- A `ContextMenuRegion` whose `entries` gives none opens no menu, and leaves a
  right-click to its child and to the browser. An empty box opened. To know, it
  now calls `entries` at the right-click and at the menu key as well, outside
  any build: a lookup that only a build may make no longer belongs there.
- In a desktop app, a right-click on a row for which `rowMenu` gives no entry
  opens the menu of its text, as in a table with no `rowMenu`. Nothing opened.
- A right-click that opens a row's menu closes the one that a text had left
  open. Both stayed on the screen.
- A click on a `ContextMenuRegion` reaches the widget that holds it, such as a
  row with an `onTap`. It went to what was behind that row.
- An app that turns the browser's menu off itself, with `BrowserContextMenu`,
  keeps it off. The pointer leaving a table with a `rowMenu`, a
  `ContextMenuRegion` or a field with a menu of its own turned it back on.
- With two Flutter apps on one web page, a file dropped on one no longer goes
  to a `FileDropRegion` that the other has at the same place, and the other no
  longer refuses it.
- Ticking a row no longer moves the list where a `CollectionHeader`'s toolbar
  is on two lines or more, as filters are in a narrow window. The bar that
  takes the toolbar's place was one line, so the rows jumped up under the
  pointer, and a second click on the same spot ticked another row in place of
  unticking the first. The header now keeps the toolbar's height, and the
  bar fills it. A list that swaps a `CollectionToolbar` for a
  `BulkActionBar` by hand still jumps: use a `CollectionHeader`.
- In a browser, Tab no longer stops where there is nothing to see. The first
  Tab of a page under an `AdminScope`, or of any `TextSelectionArea`, went to
  a hidden element that Flutter lays under selectable text for the browser's
  own menu; a dialog, a side sheet, a modal on its anchor, a popover, the
  asset picker and a sidebar's flyout each had one or two more, among their
  controls. Tab, Shift+Tab and a screen reader now go from control to
  control. The browser's menu, its Copy and an HTML element of the app's own
  are as before.
- A click from a text field onto a `ZoomView` leaves the keyboard on the view,
  so its keys zoom and pan, where they did nothing. In a browser with
  accessibility on (`SemanticsBinding.instance.ensureSemantics()`, or a
  screen reader), the same click onto a table's cell does too: the hidden
  element above took the keyboard from the table.
- A dialog that an item of a `Menu` opens has the keyboard: Escape closes it,
  and Tab stays in it. The keyboard went back to the page as the menu left,
  after the dialog had taken it, so Escape did nothing to the dialog and could
  act on the page behind it. So it was from a submenu, a `ContextMenuRegion`
  and a row's menu, for a page an item opens, and for a button of your own in a
  `Popover` that closes it and opens a dialog: `PopoverController.close` now
  gives the keyboard back at once.
- A field picked in the command palette keeps the keyboard. It had it as the
  palette started to close, then lost it to whatever had it before the palette
  opened. So it was for a control given focus on closing any pop-up of a
  `ModalAnchor`: `ModalAnchorController.close` now gives the keyboard back at
  once, before the pop-up has left.
- A pop-up of a `ModalAnchor` shown as another of the same kind closes starts
  anew. A command palette opened in place of another kept its sources and what
  was typed in it.
- Tab goes through a `Popover`'s content without leaving it halfway. With
  controls of the page beside the popover, it went from one to the other,
  row by row.
- Enter on a button in a `CollectionTable`'s cell never presses another
  record's. Once "Approve" had made its row leave, or a row had come in
  above, the keyboard was on the button of whichever record took that place,
  and the next Enter approved it; the last row's button went on answering
  after its row had gone. The keyboard now stays with its record, by
  `rowKey`, as rows come, go and move, and goes back to the table once the
  record or the column has left: there Enter goes to that row's button, and
  a second Enter presses it. A `SliverCollectionTable` pressed the right
  one, but left the keyboard nowhere once the row had gone. A menu open in a
  `CollectionTable`'s cell closes, and a click that has yet to end is
  dropped, when another record takes the cell's place, where they went on to
  act on that record. Without a `rowKey`, a refetch of new objects takes the
  keyboard from a cell's button back to the cell: give the table one.
- A click from a text field onto a cell of a `CollectionTable` or a
  `SliverCollectionTable` leaves the keyboard on the table, as any other
  click there: F2 or Enter edits the cell and the arrows move from it, where
  they did nothing. The field, one on the page or another cell's open editor,
  gave the keyboard up after the table had asked for it.
- A click on a cell of a `CollectionTable` or a `SliverCollectionTable`
  under an `AdminScope` leaves the keyboard on the table: F2 or Enter edits
  the cell and the arrows move from it, where they did nothing until the
  table was entered with Tab. With `onRowTap` a quick click did leave it
  there, and one held a tenth of a second did not. The page's text selection
  took the keyboard on every press; a `TextSelectionArea` now leaves it to
  the widget the press lands on, when that widget has it or takes it, so a
  `ZoomView` pressed as long keeps its keys too. Text is selected by a drag
  and copied as before, in a table too, and Shift with an arrow still grows
  what is selected there.
- A button that starts loading keeps the keyboard. It went back to the control
  used just before, so a second Enter, or one held down, pressed that instead:
  on a page with Refund beside Send, pressing Enter twice on Send pressed
  Refund, and from a form's save bar the keyboard went back into the last field
  with its text selected. A loading button is a Tab stop, one first built
  loading too, and Enter, Space and a click do nothing on it. A key held past
  the end of the load does not press it again. In a row or a card that opens on
  a click, a click on it no longer opens that.
- A button that goes as its press opens a dialog, such as a Send that becomes
  "Sent", leaves the keyboard to the dialog. The control used before the button
  had it, under the dialog: Enter pressed that, and Escape did not close the
  dialog.
- A button that is turned off while it has the keyboard keeps it until it moves
  on, under a dialog and while another window has the keyboard too: Save once
  all is saved, the caret of a split button, the pager's arrow on the last
  page. So do a `Toggle`, a `Check`, a `Segmented` and your own `Tappable`,
  which is then read as a disabled button. The next Enter pressed something
  else on the page.
- Enter in a one-line field leaves the cursor in it, on a desktop and in a
  desktop browser, as a browser's own fields do. The keyboard was let go of:
  what was typed next went nowhere, and Tab started again from the top of the
  page. A field you save as it is left, such as an inline rename, has to be
  saved in `onSubmitted` too: Enter no longer leaves it. On a phone or a tablet
  the key still closes the on-screen keyboard, and `TextInputAction.next` still
  goes to the next field.
- So `onSubmitted` is called again by a second Enter, even while what the first
  one asked for still runs; a key held down calls it once. The first Enter used
  to end the typing, and a second did nothing. Where `onSubmitted` creates
  something, disable the field until it is done, or ignore the calls that come
  meanwhile.
- A field that its Enter disables or takes away leaves the keyboard on the page,
  as before, or on the control you give it to: the code field after the email's,
  or the button of an inline rename. So does a one-line `MentionField`, which
  gave it to the control used before. If you close it as it is sent, ask for the
  button that showed it, or close its popover with `Popover.dismiss(context)`.
- The keyboard works when the window comes back after the control that had it
  was disabled, or taken from the page, while another window was in front.
  Neither Tab nor the app's shortcuts did anything until a click. `AdminScope`
  gives it to the control used before that one, as Flutter does with the window
  in front, or to the page after an Enter.
- Enter on a colour typed in the picker of a `ColorField` leaves the keyboard on
  the field as the picker closes, unless `onChanged` gives it to something else.
  It was on nothing.
- Tags can be typed one after the other: Enter in a `TagsField` adds the tag
  and leaves the cursor for the next one. On a phone the on-screen keyboard
  stays up too, until Enter is pressed with nothing typed.
- A tag typed and not entered is added when the field is left, with Tab or a
  click elsewhere on the page, on Save too. It stayed in the box, and the form
  was saved without it. Under a dialog or a menu, or while another window has
  the keyboard, it waits as it was typed. Saving with Ctrl+S or ⌘S, or with a
  tap on Save in a phone or tablet app, does not leave the field: the form is
  still saved without that word, which stays in the box.
- A list pasted in a `TagsField` becomes a tag for each of its lines, and for
  each part between commas or tabs. It was one tag, its lines run together. A
  comma that is typed is still part of the tag.
- Removing a tag with the mouse leaves the cursor, and what was being typed, in
  the box.
- In the picker that links a record, up and down move a highlight through the
  results from the search box, and Enter picks the highlighted one. No key did:
  a result could only be reached with Tab. "Load more" and the row that creates
  a record are reached the same way. Up, down and Enter do nothing until the
  results of what was typed are in. A click on a row leaves the keyboard in the
  box, where it was lost, and the box has it as the mouse opens the picker,
  whatever had it before.
- A pick that closes that picker leaves the keyboard on the field, unless
  `onChanged` gives it to something else: on Replace for a single reference,
  also when the app shows the pick only once it is saved; on the button that
  adds another for a list; or on the last row when the list is full, where Enter
  does nothing and Tab goes to the row's Remove. It went to the control used
  before the field, which the next Enter pressed. If you disable the field while
  the pick is saved and the picker was opened with the mouse, the keyboard is on
  the page.
- Up, down and Enter are left to an input method while it composes a word, in
  Japanese, Chinese or Korean, in the search box of a `Select`, a
  `MultiSelectBody`, a filter or a `Menu`, in the `InsertPicker` and the
  `CommandPalette`, and in a `MentionField` that lists names. The Enter that
  takes the word picked the highlighted row.
- On the web and the desktop, a one-line field gets the keyboard back from
  what opened over it with the cursor and the selection it had: from a
  dialog, a sheet, a `ModalAnchor` pop-up, a popover, a menu or a page. All
  of its text came back selected, so whoever pressed Escape in a form,
  answered Cancel to "Discard changes?" and typed on lost what they had
  written. A field reached with Tab still selects all, as a browser's does.
  Every text field of the kit does this, a table's cell editor and the
  search boxes included; a `TextField` of the app's own does as Flutter has
  it.
- A letter typed on a closed `Select` with a search box stays in the box, and
  the next ones follow it. In a browser and on a desktop the second letter
  replaced the first: typing "ch" searched for "h". The search box of a menu
  did the same with a letter typed on one of its rows, and so did a `Select` or
  a `MultiSelectBody` reopened on the name of an option it could not create.
- A letter pressed by mistake over a selected number changes nothing. It
  emptied the field, and an optional number was saved as none; a word pasted
  there, or a space in a language that writes "1 234", did the same. Within a
  number, a letter no longer moves the cursor to the end. A masked text, a date
  and a one-time code keep what is selected in them the same way.
- A number field takes the digits, the separators and the minus that an input
  method types in full width, and Arabic digits and separators, whatever the
  app's language: １２．５０ is 12.50, －５ is -5, and ٣٫٥ is 3.5 in English. It
  dropped them.
- Two numbers pasted in a number field are no longer joined into a third:
  "12 of 15" became 1215, "12:30" 1230, "1e5" 15, and two cells of a
  spreadsheet, 3 and 12.50, became 312.50. No number is reported for such a
  text now, but two numbers on two lines are still joined. A space, an
  apostrophe or a comma is read within a number only where it groups
  thousands.
- The dot of "Rs. 500", "Fr. 50" or "S/.500", pasted in a number field, is no
  decimal point: all were read as 0.5.
- A number pasted with a dash for its minus, "–12.50", is negative; the field
  dropped the dash. A dash or a hyphen within a word is no minus: "T-shirt 25"
  became -25. A number in parentheses, "(1,234.50)", one after a word and a
  dash, "Total – 5", and one with a fraction, "1½", are refused: the field read
  1234.50, 5 and 1.
- A color pasted in the hex box of a `ColorField` replaces what the box holds,
  wherever the cursor is: `#5B5BD6`, `#5B5`, `rgb(91, 91, 214)` or
  `rgba(91, 91, 214, 0.5)`, alone or in a line of CSS, without its
  transparency. `rgb(91, 91, 214)` became a red, and a color pasted after a
  click in the box was dropped without a word. A code without its `#` still
  goes in where it is pasted when its digits fit in the box, and replaces a
  full one. Text that says no color, or several, leaves the box as it was, and
  a message says what it takes; the box kept the letters from A to F of any
  word.
- A letter that is no hex digit, pressed over the selected digits of that box,
  changes nothing. It emptied the box.
- Undo in a masked field gives back the selection with the text, and the
  separator an `eager` mask shows. It left the cursor at the end, and a debug
  build reported a failed assertion.
- In a `MaskedDateField`, undo brings back what Backspace took, however much
  that was. Past a separator it could do nothing, or give another time: 04:35
  for 14:35. Taking back a pasted date still does nothing when only part of
  another was there before, or reads a year of two digits as a whole one.
- Part of a date pasted over the same part in a `MaskedDateField`, 07/04 over
  the 06/18 of 06/18/2026, goes in its place. It was refused.
- In an `eager` `MaskedBody` driven by `value`, kept as formatted or as bare
  digits, Backspace or undo to the end of a group no longer selects the whole
  text, which the next digit replaced. Backspace leaves the separator already
  there: "12:3" becomes "12:", not "12".
- In a `MaskedBody` driven by `value`, typing goes on after the text when a key
  changes the `mask`, as in a tax number of 11 or 14 digits, or when the app
  keeps the text another way, such as in upper case. All of it was selected on
  the web and the desktop, and the next key replaced it.
- A date pasted into a date field is the date it says, or is refused. The
  field kept the digits alone and guessed: over 9 March 2026, in the
  default editor, `6/18/2026` and `Jun 18, 2026` became 9 June, `2026-6-8`
  became 9 August and `2026-06-18T14:30:00Z` 14 December 3000. `DateBody`,
  in each of its three editors, and `MaskedDateField` now read a paste
  whole: in the locale's order with or without leading zeros, in ISO's, or
  with the month spelled out in the locale's language or English, a time
  and its zone included. Text that says no date for certain changes
  nothing, and the field says "Enter a date like 06/18/2026":
  `FieldsMessages.dateLike` and `timeLike`, new in every language.
- A date typed straight through a `DateBody`'s cells lands in them: a full
  cell hands the keyboard to the next, as a separator does, where every
  digit went into the first. `31/07/2026` typed over a day in June is
  31 July and no longer the 30th, and a year typed as `26` is 2026, where it
  was the year 26. A click in a cell selects its digits, and going through
  the cells without typing reports nothing.
- A `MaskedDateField`, and a `DateBody` with `editor: DateEditorStyle.masked`
  or `inline`, no longer turns 02/30/2026 into 28 February, or drops a date
  left unfinished: the text stays, the field turns red and the value is kept.
  `onInvalid`, new on both, hands the app the message to show under an
  inline field. A click in the field no longer reports its value again.
- A `MaskedBody` whose `mask` or `formatter` changes formats with the new
  one. An inline date field kept the old order of day and month after the
  app's language changed.
- A pop-up from `ModalAnchorController.show` or `showSheet` asks before it
  drops unsaved edits: with a form in it under an `UnsavedChangesGuard`,
  Escape, a click outside and back ask "Discard changes?", as they do in
  `showModal` and `showSideSheet`. They closed it at once before, and the
  text was gone. `ModalAnchorController.maybeClose` asks as Escape does, for
  a close or Cancel button; `close` still closes at once, for a save that is
  done.
- `showAssetDetail`'s sheet asks before it closes on alt text typed and not
  saved, and so does the page `AssetDetailView` stands in. After an
  `onSaveAlt` that throws, its Save button works again.
- A page under an `UnsavedChangesGuard` whose `ModalAnchor` goes while its
  modal is open no longer fails an assertion in debug builds.
- The command palette has the keyboard as it opens: typing searches and the
  arrows move, where nothing answered until its field was clicked. So does
  a field with `autofocus` in a pop-up from `showSideSheet`,
  `ModalAnchorController.show` or `showSheet`, as one in `showModal` did: as
  the pop-up opens, or when the field comes in once something has loaded.
  With no field that asks, Escape still closes it at once and Tab goes to
  its first control.
- A `Sidebar` beside a page leaves the scroll keys to the page on iOS,
  Android and their browsers. Its list shared the page's
  `PrimaryScrollController` there, so Page Down threw and moved nothing, as
  did Space and the arrow keys in a browser, and a tap on the iOS status bar
  scrolled the sidebar too. On every platform, a drag no longer moves a
  sidebar whose entries all fit.
- The README's Forms section, `ValidationSummary` and `ValidationMode` say
  when a summary shows: it lists what a refused submit found, a new
  record's blank fields or a server's messages. Under
  `ValidationMode.onEdit` a field edited into a mistake shows its message
  and holds Save back, so no submit is refused: the save bar's "2 fields
  need attention" says it, and a summary on the page stays hidden. A form
  whose summary should list every mistake validates `onSubmit`. They
  presented the summary as part of every form, and an edit form's never
  showed for a mistake of the edit.
- A list whose refetch fails once a row has been clicked shows its error,
  with its Retry, and its rows again when they load: a `CollectionTable`, a
  `SliverCollectionTable` and a `Collection` threw a `RangeError` there, and
  drew neither. So did a table given an `openRow` while its error showed,
  and one whose refetch failed while a cell was edited. A `CollectionTable`
  keeps what is being typed in the cell, and the row opened behind an error
  has the keyboard once the rows are back.
- `AdminTheme.withFontFallback(['Noto Naskh Arabic'])` is the theme, under
  its name, with text that also falls back to those families, in its light
  and dark sets, for a script its font does not cover: a device finds a
  font of its own for one, a different one on each platform, and the app's
  bundled face draws it the same everywhere. An app that offers the kit's
  themes had to rebuild each token set's typography from its spec, and keep
  the rebuilt set beside the one `AdminAppearance.tokens` holds; it maps
  its list of themes once, and `AdminAppearance` draws with them.
  `AdminTokens.withFontFallback`, `AdminTypography.withFontFallback` and
  `AdminTypeSpec.withFontFallback` do the same to one token set, one
  typography (built by hand included, with no font resolved again) and one
  spec. A copy of a theme from `AdminTheme.from` builds its tokens when
  they are first read, as that theme does.
- A theme from `AdminTheme.from` whose type spec names a font fallback
  builds its token sets for the platform they are read on, and so does a
  copy made with `withFontFallback`: the platform's UI font goes before the
  fallback in each style. It built them once, so under a test that set
  `debugDefaultTargetPlatformOverride` after the theme was first read, its
  text listed the first platform's font. `AdminAppearance.tokens` gives
  that platform's set, under the accent too. A theme with no fallback still
  has one light set and one dark.
- A test finds by key the controls the kit builds for each value of a set
  of its own, which took none: it found them by a word in the app's
  language, a glyph, or a place in a row. The kit keys each by its value,
  and a static says the key, the same in every instance and in a dialog the
  kit opens:
  - `LaneStack.laneKey('fr')` is around a language's lane, in a translated
    `Field` and in every field built on a `LaneStack`: a test types French
    in the `EditableText` under it.
  - `AssetLibrary.viewKey(AssetView.list)` is a view's segment, and
    `AssetLibrary.typeKey(AssetType.video)` a type's row in the open type
    filter, `typeKey(null)` the row of all types. The filter's button takes
    `AssetLibrary(typeFilterKey:)`, as any one control does.
  - `AppearancePicker.themeKey(theme)`, `modeKey(ThemeMode.dark)`,
    `accentKey(color)`, with `null` for the theme's own, and
    `densityKey(TableDensity.compact)` are its options: a mode's or a
    density's is its segment, or its radio where the segments do not fit.
- `FilterMenuOption(key:)` keys the option's row in the open menu, as
  `MenuItem(key:)` does.
- Breaking: a record's history is three views, where it was
  `VersionTimeline` and `DiffView`, both removed:
  - `VersionList` lists the versions newest first, under the `group`
    heading each carries, each with its time, its author and `scope`, its
    `summary`, and a Live tag on the current one. It marks one version,
    `selectedId`, where the timeline marked two ends: write
    `VersionList(versions:, selectedId:, onTap:)` for
    `VersionTimeline(versions:, baseId:, compareId:, onTap:)`. `header`
    goes above the versions, scrolling with them.
  - `VersionChanges` draws what a version changed, a `VersionDiff` from
    the version before it: by language, then the fields the version
    changed in it, each a card with its before over its after. A field
    with no language follows under All languages. `languageName` names a
    language heading, its code in capitals without one, and
    `headingAction` puts a link on each heading, such as the whole
    version in that language.
  - `VersionSnapshot` draws a version whole, in one `language`, beside the
    draft: its diff runs from the draft to the version. `changedHere`
    marks the fields the version changed itself; `fieldAction`,
    `blockAction` and `bodyMenu` put an action, such as Restore or Put
    back, where the draft differs, and hand back the `FieldDiff` and the
    `BlockChange` they are on. A body's block the draft no longer has says
    where it goes back.

  Write `VersionChanges(diff:)` for `DiffView(diff:)`, and a
  `VersionSnapshot` for a version shown against the draft; a `Segmented`
  of the host's switches between the two. `onRestore` and `restoreLabel`
  have no counterpart: a whole version is restored from the host's own
  button, in a view's `header`. `onRestorePart` is `fieldAction` or
  `blockAction`, and `RestoreTarget` is removed with it. The unified and
  split toggles, the language filter, the Unchanged switch, the count
  chips and `showFieldKeys` are gone: a view shows changed fields by
  language, or the whole version in one, and heads a field with its label
  alone. Also removed, as only `DiffView` used them:
  `LocaleDiff.blockCounts`, `DiffOpStyle.symbol`, `AdminIcons.diffUnified`
  and `AdminIcons.diffSplit`, and `DisplayMessages.addedCount`,
  `removedCount`, `changedCount`, `movedCount`, `authorAndTime`,
  `unified`, `split`, `noFieldChanges`, `restoreThisVersion`,
  `restoreThisField`, `restoreThisItem`, `versionCurrent`,
  `versionPublished`, `versionRestored`, `versionArchived` and
  `versionNumber`, in every language. `DisplayMessages` adds
  `versionLive`, `allLanguages`, `blocksUnchanged`,
  `changedInThisVersion`, `notInYourDraft`, `goesBackAfter`,
  `goesBackAtTop`, `whatChanged` and `wholeVersion`, which an app that
  implements it supplies.
- `DiffLayout.stacked` lays a `TextDiff` out as its before over its after,
  each a row led by its name and announced by it, as `VersionChanges`
  draws a field; a `BlockDiff` keeps one column, as unified. A `switch`
  over `DiffLayout` takes the new case.
- `VersionRef` takes `group`, `scope` and `summary`, which `VersionList`
  shows: the heading it is filed under, what it covers ("Dutch"), and
  what it changed ("Title, Body").
- `FieldBinding.labelFor` words a cell's value as its field shows it: a
  `SelectField`, an `EnumSelectField` or a `MultiSelectField` gives a value
  its option's label, so a `FieldBinder` can write it elsewhere, as in a
  list of what changed. A host's own field gives one through
  `bind(labelFor:)`.
- `InlineDiff.words` reads the punctuation that ends a word as its own:
  adding to a list, "Red, Blue" to "Red, Blue, Green", shows ", Green" as
  added, where it struck out "Blue" and added "Blue, Green".
- `MenuItem(swatch:)` draws a colour where the item's icon goes, for a menu
  that picks one, such as a highlight or a label's colour: a small filled
  square, outlined so that a near-white fill shows on a light menu and a
  near-black one on a dark menu. Its label lines up with those of the items
  that have an icon or nothing, and a `checked` item keeps its check at its
  end. An item took an `IconData` alone, so such a menu had the colours'
  names and not the colours.
- Breaking: `PopoverController.openAt(rect)` opens a popover, or a `Menu`,
  around a rect in global coordinates instead of around its anchor, with
  the same placement: below the rect, flipped above it where there is no
  room, kept inside the window. For what no widget stands for, such as a
  text caret or a selection: a text editor opens its block menu there from
  a shortcut, its `Menu`'s builder returning an empty box. A later `open()`
  opens it at the anchor again. A class that implements `PopoverController`,
  such as a test's stand-in, implements `openAt` too.
- Text fields check the spelling of the language lane they are in. A
  `SpellingScope(spelling:)` above the app gives each language's `Spelling`;
  without one nothing changes. `Field`, `TextCellBody`, `TextBody`,
  `InputField` and the built-in lanes of `TranslatableField` underline a
  misspelt word and offer its likely spellings on a right-click, above Cut,
  Copy and Paste. `spellCheck: false` leaves a field out, such as a slug. A
  controller of an app's own shows marks once it mixes in `SpellingMarks`,
  and `SpellCheck` goes around a `TextField` of its own.
  `LaneLanguage.maybeOf` is the language of the content a context is in.
  `TranslatableField.onChanged` is called when a lane's text changes, and no
  longer when only its selection does.
- A right-click held on a text field, or on anything else with a menu of its
  own, under a `TextSelectionArea` (an `AdminScope`'s page) no longer reaches
  the area too, which selected the text nearest to it and could close the
  menu. Over plain text the area's menu opens at once, as before.
- A press on an `InputField` is a press on what is around it too: a
  `TapRegion` or a `Listener` around one took it for a press outside.
- A theme sets the space around a page and in its cards and tabs, so an
  app can follow a design system or a prototype more closely. Every
  default is the kit's own value, and nothing moves without a theme that
  sets one.
  - `AdminTokens.page`, an `AdminPageStyle` read through
    `context.pageStyle` and given to `AdminTheme.from` as `page`: the
    `gutter` (24) and `compactGutter` (16) a page's header, tabs and body
    share with the top bar's end and the save bar, `paddingTop` above the
    header (16), `headerGap` under it (16), `tabsGap` under a
    `PageScaffold`'s tabs (16), `paddingBottom` under its body (24), and
    `maxWidth`, the widest a page runs, its gutters included, centred
    (none). `PageHeader.gutterOf` reads it.
  - `AdminTokens.card`, an `AdminCardStyle` read through
    `context.cardStyle` and given to `AdminTheme.from` as `card`: the
    `padding` of a `StatCard` and a `ChartCard` (16).
  - `AdminTabsStyle.paddingX`, how far a tab's label sits in from its
    edges at every size (null: 8 at the small size, 12 at the others), and
    `gap`, between two tabs (0). With no padding and a gap, as Ant's line
    tabs have, the first label sits on the strip's start. A tab's focus
    ring then goes round the tab and past it, and a scrolling strip leaves
    it room at either end.
- `Menu(search: MenuSearch())` heads a menu with a search box, as a block
  editor's menu has, which takes focus as the menu opens. Empty, the menu
  is its entries, submenus and all: ↓ and ↑ move from the box into them,
  and a letter typed on an item, at any level, goes to the box, where a
  menu without one jumps to the item it starts. With text, the menu is the
  items of every level that match it, best first, each a submenu's under
  that submenu's label ("Heading 2" over "Turn into"); focus stays in the
  box, ↑ and ↓ move the highlight, Enter chooses, and "Nothing matches"
  when nothing does. The menu keeps the width it opened with. A
  `MenuItem`, a `MenuCheckboxItem` and a `MenuSubmenu` take `keywords`,
  other words a search finds them by: "h2" for Heading 2, "convert" for
  what Turn into holds. In the catalog, "Menu search".
- `ListDetail` keeps a list in view beside the record opened from it, for
  records of a few fields edited one after the other. The list narrows to
  `listWidth` and is told so (`beside`), to draw itself down to what names
  a row; the detail takes the rest, and where the two do not fit, under
  `minDetailWidth`, it covers the list. The list is one widget throughout,
  so its scroll, its search and its focus stay as the detail comes and
  goes.
- `Collection(openRow:)`, also on `CollectionTable` and
  `SliverCollectionTable`, fills the row whose record is open beside the
  list, by its `rowKey`, and says it is selected. The focused cell goes to
  the row that opens, however it was opened, and once it closes
  `ringOnReturn` says whether that cell is ringed.
- A table's focused cell stays on its row and in its column as rows and
  columns come and go around it, where it stayed at its place in the grid.
- `FilterBar(more:)` keeps the yes/no filters an app needs now and then
  behind one "More" button: a panel with a row for each, answered Any, Yes
  or No in place, with its `BoolFilterField.description` under its label.
  One that is set shows its pill beside the button, so nothing narrows the
  list unseen. `CollectionMessages` adds `more`, `moreFilters` and
  `either`, which an app that implements it supplies.
- A `CollectionToolbar` keeps everything where it is while a `FilterBar`
  menu in it is open. Ticking an option made the pill wider, the search box
  gave up width or the filters dropped to the next line, and the menu moved
  from under the pointer. What is new wraps in the filters' own room until
  the menu closes.
- `FilterBar(leading:)` puts an app's own controls ahead of the filters, in
  the same wrap: write it for a `Wrap` around the control and the bar, which
  moves the bar whole when it no longer fits.
- `MenuItem(iconWidget:)` shows an icon that is not an `IconData`, such as
  an SVG glyph, in the icon's place: drawn in the row's `IconTheme`, so a
  glyph that reads its colour there follows the highlight as an icon does,
  as `InsertPickerEntry.iconWidget` does in the picker.
- `clipboard.dart` is new: `writeClipboard` copies text and HTML together,
  and `readClipboard` answers what the clipboard holds, as a
  `ClipboardContent`. In a macOS app it is the system's pasteboard, through
  AppKit called from Dart as `files.dart` calls it: the HTML reaches the
  apps that paste it, and what they copy comes back with its HTML and its
  files, those copied in Finder or an image as a PNG. Elsewhere it is
  Flutter's clipboard, text alone. An app that copied through Flutter's
  `Clipboard` kept text alone everywhere.
- Breaking: a `StatCard`'s `breakdown` is a list of `StatGroup`s, each a
  list of `StatCount`s and an optional `tag`: write
  `breakdown: [StatGroup([…])]` where you wrote `breakdown: [[…]]`. A
  group's `Tag` names what its lines count, such as the priority of the
  alerts they split. It stands at the group's end, beside its lines and
  centred on them while they keep their one-line width beside it, and
  under them otherwise; assistive technology reads it before the counts.
  A card had no way to label a group but colour.
- `AdminScope` makes the text of its page selectable, in a
  `TextSelectionArea`, and the text of each modal opened from below it, in
  one of its own: on its anchor, or through `showModal`,
  `showConfirmDialog` and `showSideSheet`. A drag over text selects it, and
  a click that slides a little on a control is still a click. An app that
  wrapped its pages in a `SelectionArea` or a `TextSelectionArea` drops it.
  An app that selected nothing before selects now: `selectableText: false`
  keeps it that way, and `SelectionContainer.disabled` takes one part of a
  page out. A test that reads a text's `RenderParagraph`, or its semantics,
  through `find.text` meets the text cursor's `MouseRegion` above it now:
  look for the `RichText` below.
- `SwatchRow` is a radio group, as `Choice` and `Segmented` are: one Tab
  stop, on the picked swatch, and the arrow keys, Home and End move to
  another and pick it. Each swatch is announced as a radio, in a group
  that `SwatchRow(semanticLabel:)` names. Each swatch was a Tab stop of
  its own and a button that said whether it was selected, in no group, so
  the swatches of an `AppearancePicker` were five Tab presses between its
  mode and its density. They are one stop now, in a group the row's label
  names. A test that tabbed to a swatch presses an arrow key.
- Breaking: an `AsyncFieldValidator` is handed the kit's strings after its
  value, as a `FieldValidator` is: write `(email, l10n) async => …` where
  you wrote `(email) async => …`, or `(email, _)` for a check that words
  nothing. A slow check had no way to know the form's language, and an app
  that worded its answer kept the page's strings in reach some other way.
- `AdminMessages.locale` is the strings' `localeName` as a `Locale`
  ('pt_BR' is Portuguese, of Brazil), on the kit's strings and on an app's
  class that extends it. It is what a validator looks the app's own
  strings up by: `ShopMessages.lookup(l10n.locale)`. A validator was handed
  the kit's strings and nothing that named their language but a `String`.
  The README's "An app's own strings" has a rule worded this way.
- A form whose language changes runs again a slow check whose message it
  shows, or that is in flight, at once and with no debounce: the field is
  pending until the answer comes in the new language. The message stayed
  in the language it was answered in until the field was edited.
- `AdminFormats.ago(then, now:)` writes how long ago something was, short
  enough for a list's column: minutes under an hour ('5 min'), hours under
  a day ('3 h'), days under a week ('2 d'), and the date from then on
  ('Mar 4, 2026'). It counts from `now`, the clock's when left out. The
  kit wrote no time gone by, and an app worded its own in each of its
  languages. The units are the kit's, in every language ('2 j' in French):
  `AdminLocalizations.ago(count, amount, unit)` is new, and a subclass for
  a language of the app's own adds it. The README's localisation section
  has "How long ago".
- In a `SliverCollectionTable`, a cursor moved onto a row never built, as
  Ctrl+End moves it to the last row, brings that row to the edge of the
  screen it comes in by. The rows laid out there for the first time moved
  the page by what they measured, which could leave the row whole but short
  of that edge, depending on how far the page builds past the screen: with
  Flutter 3.52's default, 0.8 of a screen, Ctrl+End could stop with the last
  row 13 pixels above the bottom and what follows the table in sight.
- `TextSelectionArea` makes text selectable as a `SelectionArea` does,
  and leaves a click on a control under it a click. Under a
  `SelectionArea`, a mouse press that moved two pixels started a
  selection and took the press from the button, checkbox or row it began
  on, so a click whose pointer slid a little on the way was lost. Under a
  `TextSelectionArea` a click keeps the 18 pixels a tap may travel
  anywhere else, and a drag over text, or from a control onto text,
  selects what it did. Tab goes past it to the first control, where a
  `SelectionArea` is a stop of its own, and a finger's near miss under a
  `TouchTargetAdjustment` still presses its control. A selection whose
  text has all gone, as when a page replaces the one it was made on, goes
  with it, where a `SelectionArea` shows it on the text that comes in its
  place. It takes a `SelectionArea`'s arguments, for text outside an
  `AdminScope`. `JsonView`, `LogView`, `MentionText` and
  `RecoveryCodesView` use it.
- What follows a panel closed or a file dropped in a macOS app runs at
  once. `pickFiles`, `pickFolder` and `saveFile` answered, and `saveFile`
  wrote its file, only with the next event the app got, such as the pointer
  moving: a panel answered from the keyboard left the app as it was, and the
  file unwritten. So did what an `onDrop` awaited before its first frame.
- A page can leave its name to its body. `PageScaffold` and `PageHeader`
  take a null `title`, still required so that leaving it out is said, and
  the header is then the breadcrumb and the actions alone, the body one
  gutter below them: for a record whose card is headed by its name. Such a
  body announces its own heading, with `Semantics(header: true)`.
- A `TopBar`'s title with no search beside it is cut a gap before the
  actions where room runs out, as it was before the search icon. On a phone
  it ran into the first of them.
- A `SliverCollectionTable` given back its `CollectionPosition` puts the
  page where it stood when it had not scrolled into the rows yet, as under a
  record's details on a laptop: the row opened is at the height it was, and
  with none opened the page is at its offset, the new `pageOffset`. The row
  came back as high as if the table's header had been at the top of the
  page, and a page with none opened went back to its top. In a sliver table
  `openedTop` is now measured from the top of the page, not from under the
  header.
- `InsertPicker` tells a host what was typed when it closes without a pick,
  and why, so a slash menu can leave "/quo" in its document on escape or
  take the "/" back on backspace:
  - `onDismissed(query, reason)` is called on escape and on backspace in
    an empty search, with what the search held and an
    `InsertPickerDismissReason` (`escape`, `backspace`). Where it is given,
    escape no longer calls `onDismiss`. Without it, backspace there does
    nothing, as before.
  - `onQueryChanged` follows the search as it is edited. A tap outside is
    the host's chrome's to handle, a dialog's barrier or a popover: it
    closes the picker on its own, and the last query is what was typed.
  - `initialQuery` opens the picker with text in its search, filtered, the
    caret after it: a host reopens it where the person left off.
- `DecimalField(currency:)`, `OptionalDecimalField(currency:)` and
  `NumberBody(currency:)` make a number field one of money. Given an ISO
  4217 code, the field draws the sign `AdminFormats.money` writes on the
  side of the number the app's locale has it, '€' ahead in English and
  after in French, and takes the currency's decimals. A field had a
  `prefix`, which leads in every language. The currency stands in for
  `prefix` and `unit`. `decimals` is nullable on the three: left out, it is
  the currency's, and what it was with no currency (two for the form's
  fields, none for the body); given beside a currency, it is the one shown.
  The README's "Numbers and money" has the field.
- A number field whose decimals change shows its number again with the new
  ones, unless it is being typed. It kept its text until the next edit.
- A number pasted into a number field keeps its decimal separator and its
  minus, and a field that takes neither refuses the paste. They were
  dropped with the stray characters: '12.50' pasted into a whole-number
  field read as 1250, and '-5' into a field with `min: 0` as 5. A pasted
  amount is taken without the space between it and its sign ('84,50 €'),
  which French kept, refusing the paste.
- `AdminFormats.money(amount, currency)` writes money in the app's locale:
  the pattern is the reader's ('€84.50' in English, '84,50 €' in French) and
  the decimals the currency's, an ISO 4217 code ('¥1,200'). `moneyMinor`
  takes an amount kept as a whole number of the currency's smallest unit,
  cents for euros, and divides by what that unit is. Both take a `symbol`
  where the short one is shared (`r'CA$'`), and `compact: true` for a
  chart's axis or a stat ('€1.25K'). The kit wrote numbers, percentages and
  byte sizes, and an app built its own `NumberFormat.currency` per locale
  for every price. The README's localisation section has "Numbers and
  money".
- The README's localisation section has "An app's own strings": a page's
  own words are a class of the app's with a member per string and a
  subclass per language, on `AdminMessages` for `plural` and `number`,
  behind a delegate listed after the kit's. The README covered the kit's
  strings alone, so an app had the kit's sources to copy from. It says
  what gen-l10n needs beside the kit: the generated class's own `delegate`,
  not its `localizationsDelegates`, which adds flutter_localizations'
  delegates for the SDK's Material and Cupertino and, with them, the date
  data of every locale. No code changes.
- `DocumentPresenceRoster(avatarSize:)` sizes its avatars. The roster drew
  them 26 across whatever it was given: the size was never handed to the
  `PresenceAvatars` it builds. A roster given no size is drawn as before.
  The README's Forms section has "Who else is here", on the channel, the
  scope and the roster, and `PresenceAvatars`' doc points to the roster for
  a pile that follows a channel: a page that built one from `presentPeers`
  and `onChange` was writing the roster again.
- The README's Forms section has "A setting that applies at once": a
  setting with no Save, such as a language that changes the page as it is
  picked, is a bare control (`Select`, or `BooleanBody` and the rest of
  `fields.dart`, each a `value` and an `onChanged`) in a `LabeledField`,
  with no cell and no form. The README sent a settings page to the presets,
  which bind a cell, so such a setting kept a `LocalScope` and two listeners
  to feed a `SelectField`. No code changes.
- A bottom `ToastScope` stack rises above the on-screen keyboard. It stayed
  behind it.
- Files are dropped, picked and saved in a macOS app, through AppKit
  called from Dart with `dart:ffi`: no plugin, and no native code of the
  kit's own. The kit now depends on `ffi`.
  - `FileDropRegion` takes files dragged over a macOS app's window, from
    Finder or any app that drags files, typed by their extension while
    they are dragged.
  - `pickFiles` opens the open panel as a sheet on the app's window;
    `accept` narrows it to the types it names.
  - `pickFolder({initialDirectory})` is new: the open panel for one
    folder, answering its path. A browser never tells a folder's path, so
    there it answers null. `debugPickFolderOverride` stands in for it in a
    test.
  - `saveFile` opens the save panel and writes the file where the person
    says.
  - `WebFile.path` is new: where a file dropped or picked in a desktop app
    is on disk; null in a browser.
  - A sandboxed app reads what is dropped or picked with the entitlement
    `com.apple.security.files.user-selected.read-only`, and needs
    `com.apple.security.files.user-selected.read-write` to save.
- Breaking: `webFilesSupported` is `filesSupported`, a getter, true in a
  browser and in a macOS app. Write `filesSupported` where it was; it is
  no longer a constant.
- `saveFile` in a browser keeps the file's link a minute after the click
  (it was a second), so Safari finishes a large download.
- Breaking: `Asset.usageCount` is an `int?`, null by default (was an
  `int`, 0 by default). Null: the host does not count uses. Code that
  compared it writes `usageCount ?? 0`.
- An `AssetLibrary` tile shows a counted asset's uses after its subtitle:
  "Unused", "1 use", "3 uses". A null count shows as before.
  `AssetsMessages.useCount(int count)` is new, in every language: a
  subclass for a language of the app's own adds it.
- `AssetDetailView` and `showAssetDetail` take `sections`: the app's own
  blocks in the sheet's body, after the details, the alt text and the URL.
- A file from the browser is hashed and uploaded by the browser itself, so
  a large one never passes through the app's memory.
  - `WebFile.sha256()` answers its SHA-256 digest, 32 bytes: in a browser
    through WebCrypto, over the file as the browser holds it; elsewhere,
    and on a page that is not a secure context, its bytes are read and
    hashed in Dart. The kit now depends on `crypto`.
  - `uploadFile(file, url, method:, headers:, onProgress:, cancelled:)`
    sends a file as the body of a request, a `PUT` by default, as to a
    presigned storage URL. In a browser it goes through `XMLHttpRequest`,
    which sends the dropped or picked file itself: `onProgress` follows the
    bytes as they leave, then the whole once the server has answered. Off
    the web, dart:io writes it in chunks. It answers a
    `FileUploadResponse` (`statusCode`, `headers`, `body`, and `ok` for a
    2xx) whatever the status; a `cancelled` future that completes first
    cuts the request and throws `FileUploadCancelled`, and a network
    failure throws `FileUploadException`. `debugUploadFileOverride` stands
    in for the network in a test.
- Breaking: an asset control hands its source the file, unread.
  - `AssetSource.upload` takes a `WebFile` where it took bytes and a file
    name: `upload(WebFile file, {required String mime, onProgress,
    cancelled})`. A source writes `file.name` where it wrote `filename`,
    and sends the file with `uploadFile`, reporting `sent / total` as
    `onProgress`, or reads it with `file.readAsBytes()` where it needs the
    bytes.
  - `DroppedAsset` holds the `file` (a `WebFile`) and its `size` in place of
    its `bytes`: write `dropped.file.readAsBytes()` where you read
    `dropped.bytes`, and `dropped.size` for its length.
  - A dropped or browsed file is no longer read before the source is
    called: its size is checked against the control's limit from the
    browser's own count.
- A `CollectionTable` that builds all its rows (`shrinkWrap`, which
  `rowsFitContent` and `rowDetail` need) refreshes and goes in a time that
  grows with its cells, where it grew with their square. Each cell listened
  to the table's hover, menu and focus state among thousands of listeners,
  and every cell that went searched them all, so a refresh that moved the
  rows past their group rows, or a page that closed, stalled for a moment.
  Now a cell watches its own row and its own cell, and a move of the
  pointer, the menu or the focus reaches only the cells it changes. Nothing
  changes on screen. To time it: `example/benchmark/table_fit_benchmark.dart`.
- `SliverCollectionTable` is a `CollectionTable` that is a sliver of the
  page's `CustomScrollView`: it builds and lays out only the rows near the
  screen, however long the table, and its header sticks to the top while its
  rows pass under it. Write it among the page's slivers where a long table
  in a page that scrolls was a `CollectionTable(shrinkWrap: true)`, which
  builds, lays out and paints every cell before the page shows:

  ```dart
  CustomScrollView(
    slivers: [
      SliverToBoxAdapter(child: summary),
      SliverCollectionTable<Order>(
        rows: orders,
        columns: columns,
        rowKey: (o) => o.id,
        rowsFitContent: true,
      ),
      SliverToBoxAdapter(child: notes),
    ],
  )
  ```

  It takes `CollectionTable`'s parameters but `shrinkWrap`.
  - With `rowsFitContent`, a row is as tall as its content, measured as it
    comes into view. The rows not seen yet are estimated from those that
    were, so a jump anywhere lays out one screen of rows, and the page's
    scrollbar moves the rows at the pointer's pace while the estimate
    settles. Without it, every row is the standard height and the extent is
    exact.
  - The rows in sight stay where they are, by `rowKey`, whatever came,
    went, grew or shrank above them, through a refresh, a slow one's veil
    or content that loads; at the table's top, a new row pushes the others
    down.
  - `initialPosition` and `onLeave` count how far the page has scrolled
    into the rows, under the header: the opened row comes back exactly, an
    offset where the heights then known put it. `scrollToTopOn` scrolls a
    page that has gone past the table's top back to it.
  - The keyboard grid, editing, selection, groups, row details, hover, the
    row menu (a right click, a long press, Shift+F10), columns that scroll
    sideways under the pinned ones with their edge shadows, right to left,
    and the loading, empty and error states behave as in `CollectionTable`.
    The keyboard brings its row in from wherever the page stands, the
    table above the screen, below it or scrolled past; an edit in place
    stays open while the page scrolls it away; and assistive technology
    scrolls the columns sideways and brings back a cell scrolled away.
    A cursor moved onto a row never built scrolls the page to it and shows
    it whole.
  - It needs a vertical page that grows downwards.

  Nothing is replaced: `shrinkWrap` stays for a short table in a box
  layout, a card in a `Column`, and the filling `CollectionTable` for a
  table that fills its box.
- `SliverPanel` is a `Panel` around a sliver, for a `SliverCollectionTable`
  framed as a table in a `Panel` is: the same fill, border and corners,
  drawn around the whole extent the sliver takes in the page and clipping
  it to them. Scrolled into, the edge and corners it scrolled past leave
  with it, and what the sliver keeps in sight, such as the table's header,
  stays between its sides. It takes a `color` and a `radius`, as a `Panel`
  does, and no strips.
- `PageScaffold.slivers` is a page whose body is slivers, where a
  `SliverCollectionTable` can go: they scroll in the gutter where a `body`
  would, under the same header and tabs, narrowed and centered by
  `maxWidth`, and the shell's footer ends them. `PageScaffold.body` is
  null on such a page.

  ```dart
  PageScaffold.slivers(
    title: 'Orders',
    slivers: [
      SliverToBoxAdapter(child: summary),
      SliverPanel(
        sliver: SliverCollectionTable<Order>(
          rows: orders,
          columns: columns,
          rowKey: (o) => o.id,
          rowsFitContent: true,
        ),
      ),
    ],
  )
  ```
- An `Accordion` lets through a key it has no use for: Arrow Up/Down,
  Home and End on a lone section, Home on the first header and End on the
  last reach what is around it, where they scroll a page, instead of
  moving focus to the header that has it.
- An `Accordion` can be the disclosure over a table or a list: a chevron
  before each title, a count after it, and a body that reaches the panel's
  edges. An accordion that sets none of these looks and behaves as before.
  - `chevronPlacement: ButtonIconPlacement.leading` sets each header's
    chevron at its start, before the icon and the title, pointing along the
    reading direction (to the right, or to the left right to left), and
    turns it down while its section is open. The default,
    `ButtonIconPlacement.end`, keeps it at the header's end, turning a half
    turn.
  - An `AccordionSection`'s `detail` is a short text right after its title,
    on its line, such as a count "(3)": in the title's size, muted, at the
    regular weight and with tabular figures. Where the title wraps, it
    follows the title's last word. The header is read as the title, then
    the detail. `subtitle` still goes under the title.
  - An `AccordionSection`'s `padding` replaces the padding around its body,
    and the body then takes the section's width less it, as a `Panel`'s
    child does: `EdgeInsets.zero` lets a table or a list draw its rows to
    the panel's edges. Null keeps the accordion's padding, with the body
    at its own width at the start.
- A theme says how a notification inbox's rows look:
  `AdminTokens.notifications`, an `AdminNotificationStyle` read through
  `context.notificationStyle` and given to `AdminTheme.from` as
  `notifications`, and as `darkNotifications` for a dark set that differs
  (left out, the dark set takes the light one's time placement, and no
  fill). It applies to a
  `NotificationInbox` and to a `NotificationCenter`'s dropdown.
  - `unreadFill` fills an unread row in a colour of the theme's own, where
    it was `primaryFaint` in every theme, which some palettes make a grey
    wash. A translucent one is laid over the surface. On it the title, the
    body and the time are shaded until they hold 4.5:1 and the unread dot
    3:1, as they do on the primary's tint, and the inline action is drawn
    in a palette held to the fill; under the pointer the row takes the list
    highlight, as before, and its ink is held there.
  - `timestampPlacement: NotificationTimestampPlacement.end` puts each
    row's time at its end, on the title's first line and baseline, before
    the unread dot and the row's menu, in muted caption text with tabular
    figures: on the right in a left-to-right inbox, on the left in a
    right-to-left one. The title and body wrap beside it, every row keeps
    the dot's slot so the times of a list line up, and the menu still takes
    the dot's place under the pointer. A time that would take more than a
    third of the row, a long one or text scaled up, goes under the title
    and body instead, so the title keeps the row's width. The loading rows
    draw their time's bar where the rows' times end. `NotificationTimestampPlacement.below`, the default,
    keeps the time on a micro line under the text.
  The defaults are today's, in every shipped theme: no row moves.
- A `CollectionTable` can make each row as tall as its content, and head
  its rows with group rows, so an app need not draw a table by hand for
  either.
  - `rowsFitContent: true` makes each row as tall as its tallest cell, with
    the new `cellPaddingY` of `AdminTableMetrics` above and below (8; 12 in
    the Ant theme, its middle cell's block padding), and never shorter than
    the standard row. Every row sets its cells as their column's `align`
    says, between those paddings: centred, as before, or at the top for a
    column aligned there, as a time beside a note of several lines, the
    same distance under the rule whether the row grew or not. The header
    keeps its labels on its middle, whatever the cells' vertical
    alignment. Text wraps instead of
    ellipsizing, and the header keeps its height. Only a `shrinkWrap` table
    takes it, since it builds every row, the columns scrolled out of sight
    included; one with a height of its own asserts.
  - `groupOf` names each row's group, and a group row heads each run of
    rows of one group. `groupStyle` draws it: `TableGroupStyle.band`, the
    label in small semibold text on a muted band (a day over its entries),
    or `TableGroupStyle.rule`, the label in small muted text and a rule to
    the end of the row (a separator). A group row spans the table and is no
    data row: selection, `onRowTap`, `rowMenu` and hover pass it by, the
    keyboard steps over it, and assistive technology hears its label as a
    heading. Its label lines up with the first column after the
    checkboxes. It works with or without `shrinkWrap` and `rowsFitContent`.
- A `CollectionTable` row can carry its own state: an accent edge, a
  background, and a detail opened under it.
  - `rowAccent` gives a row a 3px strip of colour down its leading edge,
    on the right in a right-to-left table. It is drawn over the first
    cell's padding rather than given room, so the columns stay where they
    are, under their header, whichever rows have one.
  - `rowFill` gives a row a background in place of the surface or the
    stripe. A selected row still shows as selected, and hover still washes
    over it.
  - `rowDetail` returns a `TableRowDetail` for a row whose detail the app
    has open, toggled by a control in the row, or null. The detail lies
    under the row, across the columns, as tall as its content, with no
    rule between it and its row; it takes the row's background and edge,
    or a `fill` of its own and `accent: false`. Its `builder` gets a
    `TableColumnGeometry`: each column's start and width by key, from the
    detail's leading edge, after fixed widths, flex and minimums, and
    `span(first, last:, child:)` to set a widget under a run of columns.
    Its content takes its own taps, it follows its record by `rowKey`,
    which a table with details needs, and the keyboard stops on it: Enter
    or F2 moves focus to its first control, Tab and Shift+Tab through its
    controls and out of the table past the last or the first, Escape back.
    Only a `shrinkWrap` table opens details, and none of its columns may
    be pinned, since a cell cannot span pinned and scrolling columns; the
    selection column keeps a cell of its own beside the detail.
- `SidebarActions` pins actions at the foot of a `Sidebar`, as its `footer`,
  under a rule: collapsing the sidebar into its rail, signing out. Each
  `SidebarAction` is a row drawn as a `NavItem`'s, never selected, and in
  the collapsed rail its icon alone, named by its tooltip. An app wrote its
  own rows to match the items above them, and the rail with them.
- A `NotificationInbox` can be a notifications page's body, under the
  page's title and beside its actions. `showHeader: false` leaves out its
  title, "Mark all read" and close button; the unread filter still shows
  with `showUnreadFilter`, at its top. `shrinkWrap: true` makes it as tall
  as its rows, up to the height it is given, as a collection's
  `shrinkWrap` does: in a page that scrolls, which gives it no height, it
  scrolls with the page, where it needed a bounded height of its own. Its
  rows, sections, row menus, empty, loading and error states and "Load
  more" are as before. `markAllReadLabel`, on a `NotificationInbox` and a
  `NotificationCenter`, gives "Mark all read" the app's own words.
- `CountBadge` keeps to its digits in a slot taller or wider than it, such
  as a `NavItem`'s `trailing`, which allows the row's height: it filled the
  slot's height, a capsule as tall as the row.
- `Tag` takes a `value`, drawn after its label in the same pill, colour and
  style, for a reading: `Tag('Open tickets', value: '12')` looks as
  `Tag('Open tickets 12')` does where it fits. Where it does not, the label
  ends in an ellipsis and the value stays whole, where the joined text lost
  the number first. The two are read as one, "Open tickets 12", and a
  removable tag's × as "Remove Open tickets 12".
- A `StatCard` can say what its figure is made of: `breakdown` takes
  groups of `StatCount` lines under the caption, each a marker (a dot, a
  ring or an icon) in its colour, the count in bold and what it counts, and
  a rule between two groups, as "7 open alerts" over "2 urgent, 0 in
  progress" and "5 within 24h". A line can be written in its colour too
  (`tinted`), shaded to read on the card. Assistive technology reads each
  line after the caption, and a loading card draws the breakdown as a block
  of its size. `iconColor` colours the card's icon.
- A popover closed by a click outside gives the focus back to its trigger,
  as Escape does. It fell back on whatever held the focus before the popover
  opened: a select picked from, then another opened beside it and closed by a
  click elsewhere, took the focus back to the first. A control the click
  lands on still takes the focus.
- `Panel` draws a header strip and a footer strip, the card an app drew
  by hand around one: `Panel(title: 'Notes', actions: [tag, button],
  footer: row, child: body)`. Each strip is a band in `surfaceMuted`,
  split from the body by a rule in the border's colour, 16 in from the
  sides, and as tall as a small control with 8 above and below it, so a
  header holding a title alone and one holding a small button are the same
  height. The title is in the body's strong type and announced as a
  heading; `actions` follow it at the strip's end. What a strip holds is
  drawn in the palette of what stands on its fill, so a link, a button,
  a tag or muted text there reads on it. A `padding` pads the body alone,
  from the rules; a panel stretched taller than its content keeps its
  footer on its bottom edge; and the strips round their outer corners
  with the panel's, under its border, with `clip` off too. A panel with
  neither strip is drawn and laid out as before.
- `Select<T>` is the kit's one control for picking one value, and
  `Combobox`, `ComboboxOption` and `SelectBody` are gone: two controls did
  one job, with two triggers, and an app picking a short list met a text
  field where it expected a dropdown. A `Select` is a button that opens a
  list, or the `segmented` and `radio` appearances `SelectBody` had, and
  takes everything either did. Its list shows a filter box past 12 options
  (`searchable`), searches with `onSearch` (a spinner in the box, a failed
  search's error and Retry, Enter during a search picking its first
  result, the picked label kept, `labelFor`), lists options under their
  `group`'s heading, and makes a value of typed text with `onCreate`. It
  takes `clearable`, `width`, `size`, `enabled`, `readOnly`, `focusNode`,
  `autofocus`, `semanticLabel`, `emptyText`, `errorText` and `searchHint`.
  A letter typed on the focused button opens the list into its filter box,
  or onto the option it starts, so Tab, a few letters and Enter still
  pick, and the button shows the hand, as every control does. What
  changes for an app:
  - `Combobox<T>(…)` is `Select<T>(…)`, and `ComboboxOption(value, 'Label',
    …)` is `SelectOption(value: value, label: 'Label', …)`. What is typed
    goes into the list's filter box, not into the button: a list of 12
    options or fewer shows the box only with `searchable: true`.
  - A combobox cleared by default; a `Select` clears with `clearable:
    true`, on a nullable type, `Select<T?>`, whose `onChanged` hears null.
    `onChanged` is a `ValueChanged<T>`.
  - `SelectBody(…)` is `Select<String>(…)`.
  - `SelectOption` is generic, with a `group`: a list declared
    `List<SelectOption>` for a string-coded field (`SelectField`,
    `MultiSelectBody`, `MultiSelectField`) is `List<SelectOption<String>>`.
  - `SelectField<T>` binds a cell of any type, and `EnumSelectField<E>`
    builds a `Select<E>` of its values. Existing calls read as before.
  - A filtered list ranks its matches, best first, by fuzzy match on the
    label and then by the description, where `SelectBody` kept the
    options' order and matched only whole substrings.
  - `Glyph` and `SelectAppearance` are exported from `widgets.dart`, with
    `Select`, rather than `fields.dart`; `ui.dart` and `admin_ui.dart`
    still export both.
- A segmented `MultiSelectBody` announces each pill as checked or not, as
  its checklist rows do: it marked a picked pill selected, which the web
  reads as "current" and leaves an unpicked one with no state at all.
- `ListboxMenu` takes `groupOf`, for headings, `filterSuffix`, shown at
  the end of the filter box, `message`, shown in place of an empty list,
  and `onKeyEvent`, which sees the keys before its listbox does.
  `FieldTrigger` takes a `focusNode` and `autofocus`.
- A `Sidebar` rail opened over the page becomes the whole sidebar in its
  place when the app stops asking for the rail under it, as the window
  widens past the app's breakpoint or a control in the rail expands it.
  It hid its overlay during the build, which asserted in debug and drew
  the app's error screen instead of the page.
- Files dropped on an asset control (`AssetDropTarget`, and every field,
  picker and editor built on it), and files browsed for in
  `showAssetPicker`, now come through `files.dart`, the kit's own library
  that reads the browser's own drag events and a file input, and whose
  `FileDropRegion`, `pickFiles` and `saveFile` serve an app's own drop
  zones, picks and downloads. The kit no
  longer depends on `desktop_drop` or `file_picker`, and on platforms other
  than the web nothing is dropped and Browse offers no files. A drag that
  is not files, such as text or a link from another page, no longer throws.
  A dropped folder is still refused by name, and a file's size is known
  before it is read.
- `CroppedImage` draws an image through a `CropValue` as the cropper shows
  it, turns, flips and straightening included: covering its box with the
  focal point kept in frame, as CSS `object-position` places it, or whole
  at its own shape (`CroppedImage.aspectOf`). An app shows a chosen crop
  with it wherever the image appears. `croppedImageRect` is its placement.
- `showCropDialog(allowStraighten:)`, and `CropDialogScope` over an app,
  leave the straighten slider out of the crop dialog, the asset editor's
  included. An app whose image pipeline draws no straightening offers only
  what its pages show.
- A `Popover` stays open through the scroll its anchor makes revealing
  itself, as a text field does when it takes focus at the edge of a scroll
  view, and follows its anchor there. A click on a `Combobox` sitting at
  that edge opened its list and closed it again, so it took a second
  click; a list opened from the keyboard just after tabbing into one closed
  as the page stopped moving, taking the typed text with it. Any other
  scroll of the page, a wheel or the page animating, still closes it, and
  Escape or a tap outside closes it while the reveal still moves.
- `ChangeScope(mark: ChangeMark.bar)` (and `ChangeScopeHost`) marks a field
  that differs from its baseline with a thin bar beside it, as a block
  editor marks a changed block, instead of "Edited" after its label. A click
  on the bar opens the same quick diff, with Restore; hovering it says
  Changed. Every field under such a scope keeps the bar's room on its start
  side, so none moves as it changes. The default, `ChangeMark.word`, is as
  before.
- `ChangeScope(language:)` counts a change in that language, or in what
  every language shares, and its quick diffs show those lanes alone: an
  editor of one language no longer marks a field another language changed.
  `FieldChangeSummary.only` and `FieldDiff.only` narrow a summary and a
  diff the same way. Such a quick diff names no language, and
  `FieldQuickDiff(laneLabel:)` answering an empty label shows none.
- `Shell(footer:)` ends every page with small print, such as what the app
  is not for: a `PageScaffold` puts it across the page under a rule, at the
  end of a scrollable body, at the foot of the window when the body is
  shorter, and under a body that scrolls itself, above its `bottomBar`. Its
  text is a muted caption unless it sets its own. `Shell.footerOf` reads it,
  and `PageFooter` draws it, for a screen outside the shell, such as
  signing in, to end with the same words.
- `TopBar(titleStyle:)` styles the bar's title over the theme's heading: a
  bar whose title names where the person works, the page heading itself,
  can take a smaller and quieter one.
- `InlineDiff.words` folds a short stretch both texts share between two
  changes into them: a space, or a word no longer than the changes on
  either side. A sentence rewritten read word by word, a struck word, an
  added word, in turn; it now reads as what went, then what came. A longer
  stretch stays shared, so a small edit reads as before. `TextDiff` and the
  history's diffs draw from it.
- `CommentsScope(addOnHover: true)` shows a field's comment button only
  while the pointer is on the field or focus is in it, when the field has
  no open threads; a field with threads always shows their count.
  `CommentFieldButton(addOnHover:)` is the same for a button placed by
  hand, and outside a field it always shows. The button keeps its place and
  its Tab stop while hidden. An editor whose every field carried the quiet
  button read as a column of icons; with it, a count stands out where
  someone wrote. The default, false, shows the button on every field as
  before.
- A translated field showing one language has one comment button, the
  field's, which counts that language's threads too. It had a second one
  beside its input, for the language, which said the same and took the
  input's width.
- `NavItem(trailing:)` ends a sidebar item with any widget in its badge's
  place, such as counts in the app's own colours side by side, and
  `trailingLabel` says what it shows, read after the item's label. Text in
  it that sets no colour takes the row's. The collapsed rail hides it, as
  it hides a badge.
- `HoverCard(interactive: false)` is a card the pointer passes through: it
  lets the pointer reach what lies under it, and closes as soon as the
  pointer leaves its trigger. A card held itself open while the pointer was
  on it, so where each row of a list has one, a card that shows a picture
  covered the next rows' triggers, and a pointer moving down them kept the
  first card up. A card with something to click keeps the default, `true`,
  and opens and closes as it did.
- The README's "A theme of your own" gives its sample a `chart` series on
  both palettes, and says why: `copyWith` with a new primary and `branded`
  keep the series of the palette they start from, so the sample as it was
  drew every chart in Iris's indigo under a blue theme. The paragraph says
  what a series is held to: eight colours or more, neighbours apart in hue,
  each at 3:1 on the palette's `surface` and `background`. No code changes.
- A picker makes a value of typed text that names no option: a record
  added by its name, a person invited by an email address. `Combobox`,
  `SelectField`, `MultiSelectField`, `ReferenceField` and
  `SingleReferenceField` (and their bodies) take `onCreate`, `canCreate`
  and `createLabel`. A picker could only pick among its options, so an app
  that creates from what is typed built a picker of its own.
  - While such text is typed into the field, the filter box or the search,
    and `canCreate` accepts it, the list ends in "Create “text”"
    (`createLabel`), after the matches, or alone and highlighted, so Enter
    creates it. A select's or a multi-select's filter box shows for it.
  - Picking it calls `onCreate` with the text, trimmed. The row turns to a
    spinner and no row takes a pick until the value comes; then it is
    picked as a click would pick it, and the list closes (a multi-select's
    stays open, its filter cleared). A dialog `onCreate` opens takes the
    focus and closes the list; its answer still lands.
  - Null adds nothing. A throw turns the row into "Couldn’t create “text”"
    and Retry, highlighted, reopening the list on the text if it closed.
  - A combobox and a select offer it when no option is labelled the text,
    letter case aside. A reference picker, whose records are drawn by
    `tile`, offers it once its search has answered the text; with no
    record found, Enter in the search box creates it.
  - "Couldn’t create" is new in every language; "Create “text”" is the
    multi-select's free-form row's, which now shares its row with the
    others and does not move. `MultiSelectBody(canCreate:)` applies to
    `creatable` too.
  Every picker with no `onCreate` is as before.
- `AdminTagStyle`, the theme's `AdminTokens.tag` and `AdminTheme.from(tag:)`,
  set a `Tag`'s label: `labelSize` (null is the caption's) and
  `labelWeight`. A tag's text was the caption at semibold in every theme,
  where a theme already sets its fields', buttons' and tabs' anatomy, so a
  design whose status pills are smaller and bolder could not have them.
  The defaults are today's, in every shipped theme: no tag moves.
  `context.tagStyle` reads it.
- `NavItem(leading:)` leads a sidebar item with a widget in its icon's
  place: a record's `Avatar`, its initials, an app's own drawing. An item
  took only an `IconData`, so a sidebar could not show a workspace's avatar
  or an icon that is no font glyph. The widget keeps its own width, at
  least the icon's, so a small one lines its label up with the icons', and
  is no taller than the row. An `Icon` or text in it with no colour of its
  own takes the row's, current, hovered or inert, and the row is named by
  its label alone. `NavItem.icon` is now nullable: an item takes an icon or
  a leading widget, one of the two.
- `CollectionTable(shrinkWrap:)`, `CollectionCards(shrinkWrap:)` and
  `Collection(shrinkWrap:)` size the list to its rows, up to the height it
  is given, for a page that scrolls. Each scrolled itself and filled its
  height, so in a page that scrolls, which gives none, an app wrapped it in
  a `SizedBox` of a height it computed from the rows. Shrink-wrapped, the
  table keeps its header over its rows, an empty or failed one is its header
  over that body, and a first load shows three skeleton rows; given less
  room than its rows, it scrolls them under the header. The arrow keys and
  Page Up and Page Down scroll the page to the focused row, a page's screen
  at a time. A `Collection`'s pager follows the last row. False, the
  default, fills the height as before.
- A `DateFormat` an app made before its `AdminLanguages` loaded still
  formats once they have. Until any date data is loaded, intl writes its
  default locale, en_US, from data built into it, and loading the kit's
  languages replaced that data with theirs alone: such a format, an app's
  top-level one for instance, then threw a null check. The kit registers
  intl's built-in en_US as it loads its first, and writes no date
  differently: intl's en and en_US data differ in their name alone.
- `ProviderButton.google` signs in with Google, for
  `SignInForm(providerButtons:)`: Google's four-colour "G" before "Continue
  with Google". An app could only hand the form a `Button`, whose glyph is
  an icon of one colour, so it showed a stand-in where Google's branding
  asks for its own mark. The kit draws the mark from the paths of Google's
  button assets, with no image to ship or fetch, in Google's colours in
  every theme, at half the control height, and before the label even where
  a theme sets glyphs at the end. The button is the theme's secondary one,
  so the mark sits on the surface, light or dark, as on Google's light and
  dark buttons. Disabled, the mark fades rather than turning grey, and
  `loading` puts the spinner in its place while the provider's page opens.
  The label is `ShellMessages.continueWith`, new in every language, unless
  `label` gives another of Google's wordings ("Sign in with Google").
- `HoverCard.defaultOpenDelay` and `HoverCard.defaultCloseDelay` name the
  700 ms and 300 ms a card waits when it is given none, which were
  literals in its constructor. A test that rests a mouse on a trigger
  pumps the first before it looks for the card, where it had to copy the
  number. A card opens and closes when it did.
- `SavedViewsBar(labelOf:)` names a view as the bar shows it. A view's
  name is stored text, so the views an app ships read in one language on
  every page, and an app had to hand the bar renamed copies of them. The
  bar shows and says the label wherever it names the view: its tab, the
  menu of every view, its options' label and the name Duplicate proposes
  for the copy. Rename opens on it, and reports a name only when it
  differs from it. Every callback is handed the view as it is in `views`,
  under its stored name. Null, the default, a view is shown under its
  stored name, as before.
- A `Button` is a semantics node of its own, its tooltip in it. Its role
  and its tap merged into the nearest node above it, which then read as one
  button holding every text around it: a page header with a button in it
  read as a single button the size of the page. `Button` takes `expanded`,
  for a button that opens a menu, a popover or a picker, in place of a
  `Semantics(expanded: …)` around it, which now describes the node above.
  The control of a `LabeledField` or a `FieldShell` is a node of its own
  too, named by its label: it had one only beside a button.
- `SavedViewsBar(canEdit:)` says which views are the person's to change.
  The bar's actions reached every view alike: a null `onDelete` hid Delete
  on all of them, so an app whose staff may delete the views they saved
  and not the shop's shared ones could offer it on both or on neither. A
  view `canEdit` answers false for offers no Rename and no Delete in its
  menu, and no Save while it is the active one and has changes; Reset and
  the "+" stay, and Duplicate, set as default and the moves are offered on
  every view. Null, the default, every view is, as before.
- `Shell.closeDrawer(context)` closes the compact shell's navigation
  drawer, from a widget inside it or from anywhere below the shell, and
  does nothing while none is open. A button or a menu of the app's own in
  the sidebar's `header` or `footer` that opens a page calls it, as a
  `NavItem` closes the drawer before its `onTap`: until now such a page
  opened under a drawer that stayed open.
- `OneTimeCodeForm` takes a code of letters and digits, such as the
  pairing code another device shows: `alphabet` names the characters a
  code is made of (`'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'` leaves out the
  look-alikes 0, O, 1 and I), and null keeps digits. A letter typed in lower
  case is taken in upper case and anything else outside the alphabet is
  dropped. The field offers a keyboard of letters and digits that suggests
  no words, without one-time code autofill, and a short code is told it has
  so many characters (`ShellMessages.codeIncompleteCharacters`, in every
  language) rather than digits. `groupSize` shows the code in groups with a
  dash between them as it is typed (4: `K7MX-3PQR`), for a code of either
  kind. A dash or a space typed or pasted is dropped, deleting a dash
  deletes the character beside it, the caret stays by its character, and
  `onSubmit` hears the code without dashes. A whole code takes no more
  characters, as before. Nothing changes for a form that names neither.
- `CollectionController` takes `autoLoad`. With false it reads nothing as
  it is made and shows as `loading`, so a `Collection` draws its rows as on
  their way: a list with saved views waits for them and is read once on
  open, where the controller asked for its rows as it was made and again
  for the default view's. Its `SavedViewsController` reads it: the default
  view does when one is applied, and otherwise the rows are read as the
  views' load ends, whether no view is the default, the load was told to
  apply none, or the views could not be read. A listener that selects a
  view as the views land makes that the first read. Any `load`, `refresh`
  or change of the query ends the wait too, and `awaitingFirstLoad` says
  whether it is still on. A `CollectionRealtime` told the transport is up
  while the views are on their way adds no read of its own.
- `CollectionRealtime.bind` takes `savedViews`, the collection's
  `SavedViewsController`. Views that could not be read while the transport
  was down are read again on the reconnect, before the rows: reading them
  applies the default view, which reads the rows itself, and the binding
  refetches the rows only when that did not, so they are read once either
  way. Before, the rows came back under a `SavedViewsBar` still saying its
  views could not load, until its retry was pressed. A change signal still
  reads the rows alone, and one that comes while the views are on their
  way is answered once they are.
- `SavedViewsController.retryLoad()` reads the views again when the last
  `load` failed, applying what that load would have, and waits for a load
  already running rather than starting another. It does nothing when the
  views are read. Unlike `retry()`, which re-runs whichever call failed
  last, it never repeats a save, a rename or a delete: it is for the
  moment a store can be reached again.
- `CollectionCards.checkRoomOf(context)` tells a card's content the corner
  its selection check takes: 40px each way under the stock themes, from
  the card's top-start corner, the space to keep after the check
  included. The check stands over that corner, which suits a cover image
  and covered the first word of a card that starts with text, so an app
  indented that line by a number it guessed. It is zero on a card that
  cannot be selected and outside a card, and follows the theme's check
  size. Nothing is drawn differently.
- British English: `adminEnGb`, beside `adminEn` in `l10n.dart`. It has
  English's strings, with Material's, Cupertino's and the widgets' for the
  United Kingdom and intl's en_GB date data, so dates read day first
  (05/01/2026) on a 24-hour clock. An app that listed `adminEn` for an
  en_GB locale wrote American dates, as only the language's data was
  loaded. `AdminLanguages.resolve` takes a listed language of the locale's
  country before the first of its language, so en_GB finds `adminEnGb`
  when an app lists it beside `adminEn`. `tool/gen_date_data.dart` writes a
  regional variant's data into `date_data_<language>_<country>.dart`.
- `AuthScaffold(framed: false)` sets the header and the form on the page's
  background rather than in a card, with no fill, border, shadow or inner
  padding, and titles it with the page's title
  (`AdminTypography.pageTitle`) rather than a card's heading: for a design
  whose sign-in has no card.
- `DebouncedSource` asks a palette's source once the typing pauses. A
  `CommandPaletteController` asks every source on every keystroke and
  drops the answers a later query replaced, so a source that costs a
  request sent one for "f", "fe", "fer" and "fern", and an app waited out
  the pause itself. `DebouncedSource(source)` hands a query over 200ms
  after it came (`debounce`), and not at all if another came in that
  time; the palette shows its progress line meanwhile. An empty query is
  handed over as it comes, so emptying the box clears at once.
- A `CommandPaletteController` disposed while a source is still to answer
  drops the answer: a `DebouncedSource` waiting out its pause is not
  asked, and a request already out no longer notifies a disposed
  controller, which asserted in debug.
- A `Sidebar` rail opened over the page stays open while the app is
  inactive. A window losing focus parks focus outside the column, which
  the rail took for focus leaving it: with the pointer on a menu opened
  from it, such as `SidebarAccount`'s, it folded and took the menu away.
  Some browsers and embedding views lose focus for a moment on a press,
  so the press on the menu's item did nothing.
- Signing in in two steps, with an authenticator app, takes three views
  of `auth.dart`. Each sizes itself to its content, so it sits in an
  `AuthScaffold`'s card or in a `Modal`'s body; mirrors right to left,
  where the codes still read left to right; takes a key for every
  control it builds; and reads the kit's own words for each label left
  null. `OneTimeCodeForm` asks for the code after the password, or for
  one sent by email: one field of `length` digits (6), digits only, in
  the theme's monospace font, with the platform's one-time code autofill.
  Enter submits, as the button does, and with `autoSubmit` the last digit
  does too. A submit with the field empty marks it required, and one
  short of `length` says how many digits a code has. A `rememberLabel`
  adds a checkbox ("Remember this browser for 30 days"), off unless
  `initialRemember`; `allowRecoveryCode` adds a link that swaps the field
  for a recovery code of any length, and back; an `onBack` adds "Back to
  sign in". `onSubmit`, a `OneTimeCodeCallback`, hears the trimmed code,
  the checkbox and which field it came from. `errorText` shows under the
  field, about the code as it stood when it came, and the submit that
  ends with it takes focus back to the field with the code selected, for
  the next one to replace it.
- `AuthenticatorSetupView` links an authenticator app: a QR code of the
  `otpauth://` `uri`, a "Can't scan the code?" link under it that shows
  the `secret` in groups of four, selectable, with a button that copies
  it (`initiallyShowsSecret` shows it from the start), and
  `OneTimeCodeForm`'s code field, whose code goes to `onSubmit`. An
  `onCancel` adds a cancel button.
- `RecoveryCodesView` shows the `codes` once, two to a line where they
  fit, with "Copy all", one per line, and a checkbox that the codes are
  saved, without which the button that calls `onDone` stays disabled.
  `ShellMessages` has the three views' words new: `verificationCode`,
  `verify`, `codeIncomplete`, `recoveryCode`, `useRecoveryCode`,
  `useAuthenticatorApp`, `backToSignIn`, `authenticatorQrCode`,
  `cantScanQrCode`, `enterSetupKey`, `copySetupKey`, `copyAllCodes` and
  `savedRecoveryCodes`.
- `QrCodeView` draws a QR code of its `data`, `size` on a side (176 by
  default), quiet zone included. It is black on white in every theme and
  mode, since a scanner reads dark on light: in a dark theme it is a
  white tile. Each module is a whole number of device pixels, so the
  code stays sharp. A screen reader hears an image named by
  `semanticLabel`, or "QR code" (`DisplayMessages.qrCode`, new). The kit
  depends on `qr`, pure Dart, for the encoding, held at 3.x: 4.0 changed
  its whole API, and an app that also encodes on 3.x still resolves.
- `InputField` takes `inputFormatters`, as a `TextField` does, and
  `monospace`, which sets the value and the hint in the theme's
  monospace font with tabular figures, on the field's own line so the
  field keeps its height: for a code, a key or an identifier.
- The kit speaks ten more languages: Spanish, German, Italian, Brazilian
  Portuguese, Dutch, Polish, Japanese, Simplified Chinese, Korean and
  Turkish, machine-translated from the English. Each language is an
  `AdminLanguage`: `adminEn` in `l10n.dart`, each other one in a
  library of its own, `adminEs` in `package:admin_ui/l10n/es.dart`. A language brings the kit's strings,
  Material's, Cupertino's and the widgets' (the reading direction among
  them), intl's date data and CLDR's names of languages. An app lists the
  languages it ships in `AdminLanguages` and registers its `delegates`
  and `locales`. On the web, a language it does not list is not in its
  build: `reference_admin`, in English, French and Arabic, is 741 KB
  smaller raw and 156 KB smaller gzipped than on Material's 82 languages,
  and each language adds about 30 KB raw and 11 KB gzipped.
  `tool/check_tree_shaking.dart` builds an app that lists English alone,
  and CI fails when another language is in it.
- An override of the kit's strings is a subclass of a language's class,
  given to that language: `adminEs.copyWith(strings: const MyStringsEs())`.
  `AdminLanguage.of(context)` is the language loaded for a context.
- `AdminLocalizations.localizationsDelegates`, `delegate`,
  `supportedLocales` and `lookup` are removed: an app lists its languages
  in `AdminLanguages` and registers its `delegates` and `locales`, and
  reads a language's strings from it (`adminFr.strings`). French and
  Arabic are no longer in `l10n.dart` or `admin_ui.dart`: `adminFr`,
  `AdminLocalizationsFr` and their sections come from
  `package:admin_ui/l10n/fr.dart`, Arabic's from `l10n/ar.dart`.
- The kit words the buttons and labels it took from Material itself, as
  Material's translations word them: `AdminLocalizations` has `cancel`,
  `save`, `delete`, `copy`, `close`, `clear`, `search`, `more`,
  `selectAll`, `dismiss`, `rowsPerPage`, `pageRowsInfo`, `previousPage`,
  `nextPage`, `previousMonth`, `nextMonth`, `today`, `rangeStartDate`,
  `rangeEndDate`, `selectDate`, `selectDateRange`, `navigationMenu`,
  `expand`, `collapse`, `proceed` and the `keyboardKey*` names
  `shortcutLabel` writes. An override reaches them, where it could not
  reach Material's.
  A class implementing `AdminLocalizations` itself, rather than extending
  a language's, implements them too.
- The kit no longer throws without Material's delegates. A `Calendar`, a
  date filter, a chart's time axis or a heat grid in a locale whose date
  data intl has not loaded writes intl's current locale's dates, as their
  docs said. They threw a `LocaleDataException`, in English too.
- `languageName` names a language with the names the app's languages
  brought, `languageNameOf` with those of the language loaded for its
  context. With no language loaded a code reads upper-cased, where
  English, French and Arabic names were built in.
- The kit needs common_locale_data 3.0.0, whose lookups
  (`cld.languages['es']`) are extension operators. A web build no longer
  carries its locale canonicalization rules, which the kit never reads:
  any untyped `[]` in an app, intl's dates or decoded JSON, kept them,
  about 300 KB raw and 67 KB gzipped. `tool/check_tree_shaking.dart`
  fails when they are back.
- A label the kit writes in capitals keeps the dot on a Turkish or
  Azerbaijani i: "DEĞİŞTİRİLDİ", not "DEĞIŞTIRILDI".
- A table cell's editor can refuse a draft, and says why.
  `TableTextEditor.number` takes `integer`, `min`, `max` and `validate`,
  and `TableTextEditor` takes `validate`. A number editor refused only
  text that was no number: a fraction typed into a count, or a count
  below zero, closed the editor and was the app's to undo. Now a draft
  that has a fraction where `integer` is set, that is outside `min` to
  `max`, or that `validate` gives a message for, is not saved: the editor
  stays open, marked invalid, with the message on a card under the cell,
  or over it where it does not fit below. The card follows the cell as
  the table scrolls, takes no pointer and no focus, and goes once the
  draft is edited; a screen reader hears it, and reads it as the editor's
  hint. With `integer`, `onCommit` receives an `int`, and the keyboard has
  no decimal key; with a `min` of zero or more it has no minus. An editor
  given none of them saves what it saved.
- `AdminIcons` holds the glyphs the kit draws on its own, beside
  `AdminStroke` and `AdminIconSizes`: one slot per role, named for what
  the glyph says (`close`, `check`, `dropdown`, `expand`,
  `chevronForward`, `sortAscending`, `error`, `fileVideo` and 118 more),
  read through `context.icons`. `AdminTokens`, `AdminTokens.from` and
  `AdminTheme.from` take it as `icons`. Each slot defaults to the Material
  Icons glyph the kit draws there, so a theme that names none draws what
  it drew but for the glyphs under Looks. An app drawn in another icon
  set gives the kit its glyphs, and the kit's chrome follows, where it
  stayed in Material's beside the app's. `AdminIcons.all` requires every
  slot, for an app drawn wholly in its own set: a slot it leaves out, or
  one the kit adds later, is a compile error rather than a Material glyph.
  It copies and compares by value; a glyph does not interpolate, so a lerp
  takes the nearer set. `looks.txt` lists every slot of every theme.
- A constructor that defaulted to a glyph of the kit's takes a nullable
  `icon` and draws the theme's slot when it is null: `ErrorState`
  (`error`), `ForbiddenState` (`lock`), `AddRowButton` (`add`),
  `MediaThumb` (`image`) and `FilterMenuButton` (`filter`).
  `IconAction.icon` is null for an `IconAction.close`, which draws
  `close`, as its `label` is null for the localized "Close". A
  `PasswordField` with no `icon` draws the theme's `lock`, and
  `icon: null` still drops it. Code that reads one of these `icon`
  fields reads an `IconData?`.
- `assetGlyph` takes the `icons` to draw from, the kit's when left out,
  and `DiffOpStyle.resolve` takes them after `strings`; `DiffOpStyle.of`
  passes the theme's.
- `KanbanBoard` takes `padding`, `columnSpacing` and `fitColumns`. Its
  padding, 16px on every side, and the 12px between its columns were
  fixed: a board in a page that has its own gutter started 16px inside
  the page's line, and an app that shared the width out among the columns
  repeated both numbers to do it. With `fitColumns` the board does the
  sharing, each column `columnWidth` wide or wider: all of them where
  they fit, filling the board, and where they do not, as many whole ones
  as do, so that the board's edge falls after a column rather than
  through its cards. Each defaults to what the board did, so nothing
  moves.
- `ComboboxOption` takes a `group`: the heading it is listed under, for a
  long list of options of a few kinds. Options sharing a group are listed
  together under one heading, after the options with no group, the groups
  in the order they first appear. Typed into, a group keeps its heading
  while it has a match, and the groups follow their best match, as cmdk
  orders them. A heading is not an option: the arrow keys pass over it, a
  click on it picks nothing, and screen readers hear it as a heading. It
  is drawn as a `MenuHeader` is. Options with no group list as before.
- `Listbox` takes `groupOf`, which draws those headings over any list of
  options: one above each option whose group is not the one before it's.
  The `ListboxController` counts and moves through the options alone, so
  "n of m" and the keys are the options', as they were.
- A `LocalCollectionSource` field may read several values, as an
  `Iterable`: the teams a member belongs to, the tags on a ticket. A
  filter keeps a row when one of its values matches, `options` offers
  each value once, the search looks in all of them, and the row sorts by
  the first of them in the field's order, a row with none last. A list
  read before was one value, its `toString`, so no option matched it.
- `ThumbnailImage` takes an `alignment`, as `Image` does: where the image
  sits in its box, and so the part a cropping `fit` keeps. A portrait
  cropped to a square lost as much at its top as at its bottom, whatever
  it showed. It is still centred by default.
- `CommandSource` takes `listOnEmptyQuery`: on an empty query it lists
  every item, under its group and in the order given, where it lists
  none. A palette over one opened on "Type to search" with every page and
  command registered, and an app that wanted them listed gave each group
  a `RecentsSource` of its own. Off by default, and a typed query matches
  as it does without.
- `EmptyState` takes a `tone`: a `Severity` that draws its icon in the
  tone's text-safe colour, where the icon was always the muted grey of an
  empty list, so the last step of a setup read as "nothing here". With no
  `icon` given the tone picks its own glyph too, so the colour is not
  alone in saying it. `icon` is nullable for this, and is the inbox still
  when neither is given. The title and the message keep their colours,
  and a state with no tone draws what it drew.
- A `Collection` back from a row's page stands where it stood: the row
  that was opened is where it was on screen, and holds the focus, ringed
  to say where the user came from until the focus moves on. With
  `ringOnReturn: false` the ring shows only when the keyboard opened the
  row, as a browser shows focus. The list kept its page, sort and
  search across the visit, but its view was built again at the top, a
  row in the lower half of a page out of sight. The view says where it
  stands as it leaves (`onLeave`), its `CollectionController` keeps that
  as `position`, and the next view starts from it (`initialPosition`).
  A table puts the opened row back at its height, so rows a refresh or a
  realtime update put above it do not move it; a card view is scrolled
  as it was. A row scrolled out of sight before the list left takes no
  focus, the focus another control holds stays there — not that of a
  `SelectionArea` around the list, which a click anywhere under it
  takes — and a query changed meanwhile starts the list at the top.
  `CollectionTable` and `CollectionCards` take the two on their own, for
  a list that is not a `Collection`, and `CollectionTable` takes
  `ringOnReturn` too.
- A `Collection` given a new page, page size, sort, search, filters or
  saved view starts its rows at the top. It stayed where it was
  scrolled, so the next page opened at its bottom; a refresh or a
  realtime update still keeps the place. `CollectionTable` and
  `CollectionCards` take `scrollToTopOn`: what names the rows asked
  for, whose change scrolls them back to the top.
- A table cell a click focused stays without a ring when the window or
  the page loses focus and gets it back. Flutter takes the focus away
  then and gives it back, and the table took its return for the
  keyboard's, so the ring showed on a cell nobody had moved to.
- `SignInForm` takes `emailErrorText` and `passwordErrorText`, as
  `ChangePasswordForm` takes its two: a server's refusal of one field,
  under that field, where the one `errorText` put a wrong password in an
  alert above the email. A field's message is about what the field held
  when it came, the form's own "is required" shows in its place, and the
  submit that brings one takes focus to its field. `errorText` is
  unchanged, for what is no field's.
- A `Choice` lays its cards side by side. `style: ChoiceStyle.card` with
  `direction: Axis.horizontal` threw in any parent, a form field's or a
  modal's included: the row gave each card an unbounded width, which a
  card's text cannot fill, and Flutter reported "RenderFlex children have
  non-zero flex but incoming width constraints are unbounded". The cards
  now share the width they are given evenly and stand as tall as the
  tallest, so their edges line up. With no width to share, in a horizontal
  scroll view, each is as wide as the widest card's content on one line.
  Plain options side by side, and cards in a column, are unchanged.
- `Collection` takes the sizing of its card grid: `minTileWidth`,
  `tileHeight`, `tileSpacing` and `gridPadding`, handed to its
  `CollectionCards` as `minTileWidth`, `tileHeight`, `spacing` and
  `padding`. Its cards could not be made wider than the grid's 240px
  minimum allowed, nor given one height, so an app that wanted either
  built a `CollectionCards` itself and wired the controller's loading,
  error, empty result and pager to it by hand. Each defaults to what
  `CollectionCards` takes, so nothing moves.
- `ChangePasswordFormState.reset()` empties a `ChangePasswordForm`: its
  three fields, and what a submit showed under them. The form kept both
  passwords in its fields after the host changed the password, and the
  only way to empty it was to give it a new key. Its state is public for
  this, as `NewPasswordFieldsState` is, which gains the same `reset()`.
- `ChangePasswordForm` takes `currentErrorText` and `newErrorText`: a
  server's refusal of one password, under that password's field, where
  its one `errorText` drew every refusal as an alert above the form and
  marked no field. A field's message is about what the field held when it
  came: it shows while that is unchanged, and the form's own "is
  required" or length rule shows in its place. The submit that brings one
  takes focus to its field. `NewPasswordFields` takes the same as
  `errorText`. `errorText` on the form is unchanged, for what is no
  field's.
- `Asset.copyWith`: an asset with the fields given changed and every other
  carried over, where changing its alt text or its usage count meant
  naming all eleven fields, and a field added later was dropped by a copy
  written before it. A field that can be null (`thumbnail`, `url`,
  `swatch`, `width`, `height`) takes a function, so that it can be made
  null: `copyWith(thumbnail: () => null)`.
- `NumberField`, `OptionalNumberField`, `DecimalField` and
  `OptionalDecimalField` take a `unit`, as their `NumberBody` does: what
  the number counts, drawn after it in the field and read with it (`%`,
  `kg`, `px`). They took a `prefix` only, so a percentage with its sign
  meant binding a `NumberBody` by hand.
- What a server says of a record list, an edit in one of its rows
  answers. A message under the list (`zones`: "Two zones overlap") stayed
  until a row was added, removed or moved, so one that editing a row
  answers kept the form from being saved again. An edit of any field in
  the list's rows now takes it, a row of a row's own list included. And a
  path into a list that leads to no field names the list, where it named
  nothing: a row or a field the form has not (`zones[7].name`,
  `zones[0].vat`), or the row itself (`zones[1]`).
- A server names the field it refuses by where it is in the value. A key
  of `FormSubmitException.fieldErrors`, and of
  `ValueFormController.setErrors`, is a field's id, as before, or its path
  in the form's value: `name`, `billing.city` under a `sub('billing')`,
  and for a row of a record list `zones[1].name` or `zones.1.name`. A
  row's cell id is the form's own and changes every run, so a server
  could not name a row's field, and an app mapped each path to its cell
  by hand. `title/fr` names its translated field, and `zones` the list.
- A refused save's message that names no field of the form no longer
  keeps the form from being saved again. It showed in `errors` under its
  key, as it still does, and no edit was its own, so `canSubmit` stayed
  false until a reset. The next edit of any field now takes it. A message
  an app sets itself with `setErrors` stays until the app clears it.
- `DiffView` takes `showFieldKeys`: whether each card names its field's
  key after its label. False by default, where the view always did: the
  key is the app's name for the field, in no reader's language, and a
  translated page read "السعر  price". A restore names the field by its
  key either way. `FieldDiff.label` and `FieldDiff.fieldKey` say which is
  which.
- `Field`, `OptionalField`, `TextBody` and `TextCellBody` take a
  `textDirection`, as `InputField` does: the direction the value is typed
  and shown in when it is not the page's. Left null, an email or URL
  `keyboardType` reads left to right, since an address reads so in every
  language, and anything else follows the page. The hint and the fixed
  `prefix` and `suffix` read with the value, a prefix standing before it in
  its own direction; the label, the message and the counter stay on the
  page's side.
- Two docs say what they carry. `savedLabel` on `SaveBar`, `SaveCluster`,
  `FormSaveBar` and `FormActions`, which had none on the last two, is a
  detail after the status's own word: `'2m ago'` reads "Saved · 2m ago", and
  `'Saved'` reads "Saved · Saved". `AssetDetailView.onSaveAlt` and
  `AssetSource.updateAlt` are handed the whole alt text, with a language
  the person cleared left out: store it in place of the old map, since
  merged into it a cleared language comes back. Nothing behaves
  differently.
- A `Listbox` asked how wide it would like to be says that it cannot, and
  what to pass. It builds its rows as they scroll into view, so a
  `PopoverMenuSurface` with no width, which sizes itself to its content,
  cannot hold one: that threw Flutter's "RenderShrinkWrappingViewport does
  not support returning intrinsic dimensions", which names neither widget,
  and then a null check from the list's own scroll into view. The error
  now names the `Listbox` and the surface and says to give the surface a
  width, its trigger's or the widest row's from `ListboxOption.widthOf`, as
  `ListboxMenu` does, and nothing follows it from the list. The docs of
  `PopoverMenuSurface` and `Listbox` say the same. A list that had a width
  is unchanged.
- A `Toggle` or a `Check` with no label keeps its own size in a box that
  stretches it, where it filled the box: under a `LabeledField` a switch
  drew its track the field's width, 425px in one form, and a checkbox its
  box. It stands at the start, centred in the height, as one with a label
  does, and only the control takes the tap, where the whole row did. With
  room of its own, and with a label, nothing moves.
- A `DonutChart` with no room for its legend beside the ring puts it under
  the ring, where its row overflowed: in a card 270px wide, a 148px ring
  left the legend 6px less than its longest label needs. Labels alone, as
  with `showFigures: false`, stand beside the ring while every one fits
  there whole, and otherwise under it, centred and wrapping. Under the ring
  a label longer than the chart is cut with an ellipsis, and in a height
  the chart is given the legend takes what it needs and the ring draws in
  the rest. The legend of a `LineChart` or a `BarChart` cuts a series name
  longer than the chart the same way, where it overflowed too.
- A finger's near miss presses the small control it was meant for.
  `TouchTargetAdjustment` gives each control under it a touch area of at
  least 48px, centred on the control, with nothing laid out larger: a
  finger that comes down on no control, inside that area of one, presses
  it. An `AdminScope` holds one around its page
  (`AdminScope(adjustTouchTargets: false)` turns it off), and the kit's
  popovers, modals and side sheets hold one around their content and
  follow the page that opened them. Every enabled `Tappable` is a target;
  `TouchTarget` marks a tap target of the app's own.
  What is under the finger keeps its claim: a finger on a control presses
  that one, a row that opens or a text field takes its own tap, a finger
  that moves still scrolls or drags, and of two controls the one whose
  edge is nearer is pressed. A mouse presses what it points at. So the
  size is not guaranteed: in a tight row each control grows by half the
  gap to its neighbour, and a small button inside a row that opens gains
  nothing.
- The catalog is held to the kit's public widgets:
  `example/test/catalog_coverage_test.dart` fails when a public widget is
  built by no page of the catalog, and so is pumped by no sweep. 64 of the
  245 are in that case today, the form-bound fields among them
  (`DateField`, `ReferenceField`, `TagsField`), whose bodies the catalog
  shows. They are listed in the test, and the list only shrinks. The
  README said the catalog showed every widget.
- A `TopBar` that runs out of room gives its `leading` the width that is
  left, where the bar's own row overflowed: on a 360px phone at twice the
  text size, a logo with its name and one action left the search icon
  6px. The actions and the menu button keep their size, the search icon
  keeps its place, the title ellipsizes, and then `leading` is laid out
  in what remains, so a logo whose name is in a `Flexible` and ellipsized
  folds toward its mark. With room to spare `leading` is as wide as it
  asks to be, as before, and nothing moves.
- `ForbiddenState` is the placeholder of a page or a panel the signed-in
  user may not open: a muted lock, "You don't have access to this" over
  "Ask an administrator if you need it.", and a Go back button where
  `onBack` is given (`backKey` finds it in a test). The words are the
  kit's, in English, French and Arabic (`AdminLocalizations.notAllowed`,
  `notAllowedAskAdministrator`, `goBack`), until the app passes its own
  `title`, `message` or `backLabel`. Beside `EmptyState` and `ErrorState`,
  which it is drawn as.
- A table row has a context menu: `CollectionTable(rowMenu:)`, and
  `Collection(rowMenu:)` for its table view, builds a row's entries. A
  right-click anywhere on the row, its padding included, or a finger's
  long press opens the menu at the pointer; Shift+F10 or the context-menu
  key opens it under the focused cell, on its first item. The row is drawn
  as a selected one while its menu is open, and Escape or a choice hands
  focus back to the table. A row that gives no entry opens none, and
  neither does a row dimmed under a reload. A menu follows its record
  through a sort and closes when the record leaves the page. Wrapping
  every cell in a `ContextMenuRegion` did none of the last four.
- `Collection` takes `compactViewMode`, the layout that takes `viewMode`'s
  place while the window is compact (`AdminBreakpoint.of`: narrower than
  the theme's `breakpoints.medium`, a phone). With
  `compactViewMode: CollectionViewMode.cards` a table becomes cards on a
  phone, which each screen had to decide for itself. The page, the query
  and the selection are the controller's and carry across. Null, the
  default, keeps `viewMode` at every width.
- `Tabs` takes `activation`. `TabsActivation.manual` has the arrow keys,
  Home and End move focus along the strip and select nothing, and Enter or
  Space select the focused tab; focus that leaves the strip comes back to
  the selected tab. For tabs whose content takes time to show, such as a
  tab that loads from a server or is a route of its own. The default,
  `automatic`, selects as focus moves, as before. A pointer selects either
  way.
- A `Tabs` strip no longer throws as focus leaves it from a tab that is
  not the selected one. That happened where the host refused a selection
  made with the arrow keys, an unsaved form that would not be left for
  one, and Tab was then pressed: the strip moved its Tab stop while the
  focus manager was telling its nodes.
- `SingleReferenceField` edits one related record: a `Cell<K?>` holding
  its id, or null for none. With none it shows the link button; with one,
  that record's row alone, so nothing adds a second. The row carries a
  Replace button, which opens the picker with the record marked, and
  another pick takes its place; Escape, or the pick, hands focus back to
  the button. Remove sets the cell to null. A `ReferenceField` linked a
  list only, and one record was a list of one under a link button that
  would add a second.
- `ReferenceField` takes `maxItems`, the most records it links (its add
  button goes at that many, until a row is removed), and `seed`, the
  records the host already holds, which show at once and are not asked of
  `resolve`. `SingleReferenceField` takes a `seed` of one.
- `CircleButton` takes a `focusNode`, and `expanded` for one that opens a
  popover. `FieldsMessages.replaceReference` names the Replace button, in
  English, French and Arabic.
- A date field shows its time on its locale's own clock. `DateBody` with a
  time, and so `DateField` and `OptionalDateField`, wrote a 24-hour "14:30"
  in every locale; it now writes what the locale does, as a chart's time
  axis already did: "Jun 18, 2026 2:30 PM" in English, Arabic's own day
  period in Arabic. A locale that writes a 24-hour clock (en_GB, French,
  German) reads as before. This changes what an English app's field shows:
  one that wants "14:30" runs in, or passes the field as `locale`, a locale
  that writes it. The editor's hour cell stays 00 to 23 in every locale.
- `ChartCard` has an error state: `error` shows an `ErrorState` in the
  chart's place, the localized "Couldn't load" over the error in words
  (`ErrorTextScope.describe`), with a Retry button where `onRetry` is given
  (`retryKey` finds it in a test). `loading` comes first, so a retry in
  flight shows the skeleton, and an error shows over `isEmpty`. The header
  and its `trailing` control stay as they are. For a dashboard whose cards
  load apart.
- A palette gives an overlay a fill of its own:
  `AdminPalette.popoverSurface` (a popover's surface, the command palette, a
  toast in the surface colour), `modalSurface` (a modal's card, the asset
  picker) and `sheetSurface` (a side sheet). Each is `surface` unless
  authored, and a sheet follows the modal unless it has its own. The stock
  Material dialog and menus take them from `buildAppTheme`.
- What stands on an overlay is drawn in `AdminPalette.withSurface(fill)`,
  the palette with that fill as its `surface`: a `Popover`'s content, a
  `showModal` or `showSideSheet` builder and what each overlay surface holds
  read `context.colors.surface` as the overlay's colour. The roles left to
  derive from the surface follow the fill, an authored role that no longer
  reads on it is moved just far enough, and the three fills stay the
  page's. Where the fill is the surface, this is the palette itself.
- A theme says whether an overlay is ringed in a hairline as well as lifted
  on its shadow: `AdminOverlayStyle.modalOutline` and `popoverOutline`, both
  true by default, read through `modalEdge(palette)` and
  `popoverEdge(palette)`. A modal's card, the command palette, the asset
  picker and a side sheet's inner edge take the first. A popover's surface
  and its arrow take the second, and so every menu, select, picker and hover
  card. The stock Material dialog, popup menu, menu anchor and dropdown menu
  take them from `buildAppTheme`. A dark palette always rings both.
- A theme says how a popover arrives and leaves:
  `AdminOverlayStyle.popoverMotion`, an `AdminOverlayMotion`, null by
  default. A `Popover` plays it on its content, and so does every menu,
  select, combobox, picker and hover card: the content fades, grows from
  `scale` out of the point on its edge that faces its anchor, and slides
  `slide` away from the anchor into place. With none a popover is there,
  and gone, at once, as every popover was until now and as it still is
  under reduced motion.
- A popover asked to close is closed at once to its `PopoverController`,
  its trigger and `onOpenChanged`. Where the theme's motion plays an exit,
  its content stays on screen until that has played, taking no pointer and
  no focus and left out of semantics; opening it again in that time brings
  it back from where it had got to. Escape pressed on the trigger while it
  leaves is taken and does nothing.
- An open `Popover` keeps the side it opened on while only its content
  changes size, as a search list does while it loads, fills and filters,
  and so does every menu, select, combobox and picker. It chose its side
  again at each layout, from its content's size then, so a list opened
  below a trigger low in the window jumped above it and back as it grew
  and shrank. Content that grows past the room on its side is capped to it
  and scrolls; content that shrinks stays. The side is chosen again when
  the anchor or the window moves, and each time the popover opens.
  `Popover.availableSizeOf` is the room on that side once the popover has
  chosen it, the larger side's until then, and a widget that reads it is
  built again when it changes: read it in `build`, not `initState`.
- `AdminOverlayMotion` has three more members. `stretch` unfolds an overlay
  from a share of its height, its width kept. `duration` is a duration of
  its own where none of the theme's three is it, read through
  `durationIn(motion)`; reduced motion zeroes it with the rest. `leaves`,
  false, has a popover gone at once where the motion has an entrance and no
  exit. A modal takes the first two, and plays its arrival back whatever
  `leaves` says.
- An overlay that plays its arrival back as it leaves is on the theme's
  exit curve as time runs: a modal, a side sheet, a toast and a modal on a
  `ModalAnchor`. Each handed `motion.exit` to its animation as a
  `reverseCurve`, which Flutter evaluates at the animation's value as it
  runs from 1 to 0, so a curve that accelerates left fast and slowed to a
  stop. Each hands it over flipped now. `AdminOverlayMotion.reverseCurve`
  is read the same way, as the curve the overlay leaves on as time runs.
  An app that plays `context.motion.exit` back in an animation of its own
  passes `exit.flipped`.
- A theme says how a modal arrives and leaves:
  `AdminOverlayStyle.modalMotion`, an `AdminOverlayMotion`. A modal opened
  with `showModal` always fades, as before; `scale` grows its card from a
  smaller size and `slide` moves it down into place from above. `speed`, a
  `MotionSpeed`, names which of the theme's motion durations the move takes
  (`AdminMotion.durationOf`), and `curve` and `reverseCurve` replace the
  motion's `enter` and `exit`. The default is the fade over
  `motion.medium` that every theme had. Under reduced motion a modal is
  still there at once.
- A theme draws a toast in a palette of its own:
  `AdminFeedbackStyle.toastPalette`. The toast's fill and edge, its text,
  its status colours, its action and its close button are that palette's,
  and the page under it keeps its own. `AdminTheme.from` takes a
  `darkFeedback` for the dark set, the light `feedback` where none is
  given, and a brand reaches the toast's palette as it does the shell's
  (`AdminFeedbackStyle.branded`). A dark page rings a toast that the theme
  does not outline only where the toast's palette is dark too.
- A palette says what a tooltip and a stock snack bar are filled with:
  `AdminPalette.inverseSurface`, and `onInverseSurface` for what reads on
  it. Both are optional. A palette that gives neither has its `foreground`
  under its `surface`, as every tooltip was drawn until now; one that gives
  the surface alone has white or near-black on it. A `Tip`, the stock
  tooltip and snack bar themes, and the stock `ColorScheme`'s
  `inverseSurface`, `onInverseSurface` and `inversePrimary` take them, and
  a brand keeps them.
- A control's text follows its size. An `AdminTypeRamp` names
  `fieldTextLarge` and `buttonLarge`, the steps of the text inside a large
  control and of a large button's label, and a ramp that names neither sets
  them on `fieldText`'s and `button`'s. `AdminTypography.fieldTextOf(size)`
  and `buttonOf(size)` give the style for a `ControlSize`. A `Button`, an
  `InputField`, a `SearchField`, a `PasswordField`, a `Combobox`, a
  `MentionField` and a `DateRangePicker` take theirs from it.
  `fieldInputDecoration` sizes its hint and pads its text for the `size` it
  is given, and `fieldTextStyle` and `fieldPaddingY` take a `size` too: a
  body that draws a large field gives all three the same one.
- `AdminButtonStyle.smallLabelWeight` is the weight of a small button's
  label, `labelWeight` where none is given, and `labelWeightOf(size)` the
  weight at a size. A `labelWeight` in a `Button`'s own `style` is its
  weight at every size.
- A theme weighs its large titles and a field's error line apart from its
  headings, and says what a field's label is drawn in, in its
  `AdminTypeSpec`. `title` is the weight of a page's title and a dialog's,
  the `heading` weight where none is given; `message` the weight of
  `AdminTypography.fieldMessage`, which was 500 in every theme; and
  `labelInk` what `AdminTypography.fieldLabel` and a form field's resting
  label are drawn in: `LabelInk.secondary`, as before, or
  `LabelInk.foreground`.
- `AdminTypography.dialogTitle` is the title of a `Modal`, which was the
  `heading` on a line of one and a half times its size. It is at the
  `title` weight on the step an `AdminTypeRamp` names as `dialogTitle`, and
  on `heading`'s step where the ramp names none. A typography built by hand
  that gives none titles a dialog in its `heading`.
- A theme says how its alerts and toasts are drawn: `AdminTokens.feedback`,
  an `AdminFeedbackStyle` read through `context.feedbackStyle` and given to
  `AdminTheme.from` as `feedback`. `alertFill` and `toastFill` fill an
  `Alert` and a toast with the status washed into the surface, inside its
  border (`FeedbackFill.tint`), or with the surface colour inside the
  neutral border, the status left to the icon (`FeedbackFill.surface`).
  `alertBar` and `toastBar` are the width of a bar in the status colour on
  the leading edge, zero for none: a toast's was 4 in every theme, and an
  alert had none. `alertRadius` is an alert's corner, the theme's radius
  where none is given, and `toastOutline` whether a toast is ringed in a
  hairline, which it always was.
- A theme says how its tooltips are drawn, in its `AdminOverlayStyle`:
  `tooltipRadius` is the chip's corner, which was the theme's small radius
  and still is where none is given; `tooltipPaddingX` and `tooltipPaddingY`
  its padding, which was 8 by 4; `tooltipText` its text, the caption or,
  `TooltipText.body`, the body; and `tooltipDelay` how long the pointer
  rests on a target before the tooltip shows, which was 400ms. A `Tip` and
  a stock `Tooltip` both take them, and a `Tip` given a `waitDuration`
  keeps its own.
- A `Sidebar` folds several items under one row: `NavGroup`, a third
  `NavEntry`, takes a label, an icon and its `items`. Closed, its row
  shows the number of its items and a chevron; open, the items follow it,
  a step in. It opens as the current item becomes one of its items, and
  while it is closed over that item its row is drawn, and announced, as
  the current one. `initiallyExpanded` says how it starts,
  `onExpandedChanged` reports each click or key on its row, and `expanded`
  controls it, whatever the current item. In the rail it is its icon
  alone, and a click there opens the rail over the page with the group
  open; in the open rail and in the navigation drawer it is as in the
  whole sidebar. Its row is a Tab stop announced as expanded or collapsed,
  which Enter or Space toggles. ArrowUp, ArrowDown, Home and End step over
  the rows on the screen, so past a closed group's items, and focus on an
  item goes to its group's row as the group closes or the rail folds. A
  group asks no leave guard; its items ask as any item does.
- A press outside a `Sidebar`'s rail closes it while it is open over the
  page. Until now only the pointer leaving it, focus leaving it, Escape
  and an item did, so a rail a key had opened stayed open under a click on
  the page.
- A theme says what a table's chrome is drawn with, in its
  `AdminTableMetrics`: `headerFill` fills the header row with
  `surfaceMuted` (`TableHeaderFill.muted`), with the surface as the rows are
  (`surface`) or with the divider colour (`strong`); `headerInk` writes the
  column headers in the muted grey, a step stronger for the sorted column,
  or in the foreground (`TableHeaderInk`); `headerRule` and `rowRule` draw
  the rule under the header and under each row in `borderSubtle` or in
  `border` (`TableRule`). `TableHeaderText.body`, new, sets the headers at
  the body's own weight. `headerStyleOf`, `headerFillOf`, `headerInkOf`,
  `headerRuleOf` and `rowRuleOf` resolve them against a typography and a
  palette; a header's ink is held to 4.5:1 on its fill.
- A theme says how its tab strips are drawn: `AdminTokens.tabs`, an
  `AdminTabsStyle` read through `context.tabsStyle` and given to
  `AdminTheme.from` as `tabs`. `heightSmall`, `heightMedium` and
  `heightLarge` are a strip's height at each `Tabs.size`, which was 32, 40
  and 48 in every theme. `selectedInk` writes a line strip's selected label
  in the accent or the foreground (`TabsSelectedInk`), and `restInk` the
  others in `foregroundMuted`, `foregroundSecondary` or the foreground
  (`TabsRestInk`), each a step stronger under the pointer. `labelWeight`
  weighs every label, where each was the button's weight, and
  `selectedLabelWeight` the selected one where it is set heavier: a tab is
  then as wide as its label at the heavier weight, so selecting one never
  moves the rest. `indicatorWidth` makes the selected tab's indicator as wide
  as its tab or as its label (`TabsIndicatorWidth`), `indicatorShape` leaves
  its ends square, rounds its top or rounds both (`TabsIndicatorShape`), and
  `indicatorThickness` sets its thickness, `AdminStroke.indicator` where
  none is given. `rule` is what a line strip stands on: a hairline, a rule
  as thick as the indicator, or none (`TabsRule`); `Tabs.baseline: false`
  still draws none.
- More of the kit says what it is to assistive technology, each widget
  with the role Flutter has for it (`SemanticsRole`), asserted through the
  semantics tree. What a screen reader announces changes for these:
  - `Shell`: on the web, the page beside the navigation is the main
    landmark, named "Main content", which a screen reader jumps to past
    the sidebar and the top bar. The other platforms read no such role and
    get nothing: a named container there would be one more stop, the size
    of the page. A shell shown inside another's page is part of that page.
    A main landmark may hold no other and sit in no other, and the
    framework throws in a debug build where one does: an app that marks
    its own main landmark, inside the page or around the shell, or puts
    the shell inside a landmark of its own, passes `mainLandmark: false`,
    new. `ShellMessages` has `mainContent`, new: a subclass for a language
    of the app's own adds it.
  - `Alert`: a danger alert that is read out (`liveRegion`, on by default
    for danger) is an alert. On the web it is read at once, over what the
    screen reader was saying, with its action and its close button; its
    words are the live region the other platforms read. A warning still
    waits its turn.
  - `Toast`: a danger toast is an alert in the same way. The others are
    live regions, as before.
  - `ProgressBar`: a bar with a value is a progress bar named by its
    `label`, where the label was a text beside a bar with no name, or by
    the new `semanticLabel`, for a bar with no label. Its label and its
    percent are the bar's name and value, and are no longer read a second
    time as text. A bar with no value is named by `semanticLabel` in its
    label's place, read as text. The kit's own bars are named: an upload
    row's by its file, the upload summary's by the summary.
  - `TabPanel`, new: what the selected tab of a `Tabs` strip shows, as that
    tab's panel, named by the tab, on the web; nothing on the other
    platforms. `Tabs` draws no content, so the caller wraps what it shows;
    the asset picker's panes are panels.
  - `CommandPalette`: each result says where it stands, "2 of 5", as an
    option of a `Combobox` does, and the results no longer claim to be a
    list: a list's items are its direct children, and a scroll view's own
    nodes stand between.
  - `Tappable` has `semanticHint`, new, read after the name and the state.
- `ACCESSIBILITY.md` records what each component tells assistive
  technology and which tests hold it, the roles in use and the ones left
  out with the reason for each, that no manual screen-reader pass has been
  made, and that on the web Flutter's semantics are off until the user or
  the app turns them on. Its tables are generated by
  `tool/gen_accessibility.dart`, and a test fails when they are out of
  date.
- Every demo of the catalog is pumped with its semantics on and held to
  Flutter's guidelines for targets, a name and 24 by 24
  (`example/test/sweeps/a11y_guidelines_sweep_test.dart`). The targets it
  lets through are listed there, each with its reason.
- A theme says how its sliders are drawn: `AdminTokens.slider`, an
  `AdminSliderStyle` read through `context.sliderStyle` and given to
  `AdminTheme.from` as `slider`. `trackHeight` is the track's height and
  `rail` what the track past the thumb is drawn in: the border colour
  (`SliderRail.border`), `controlBorder` (`control`) or `softFill` (`soft`).
  `thumb` is a `SliderThumb.disc` in the ink; `ringed`, the surface colour
  inside a ring of the ink, on the theme's small shadow; `inset`, the ink
  inside a band of the surface colour, edged in a hairline; or `bar`, M3's
  4dp handle, which parts the track by 6dp on either side. `thumbSize` is
  the thumb's diameter, or a bar's height, and `thumbRing` the width of a
  ring or a band. `ink` draws the track up to the thumb, and the thumb, in
  the accent or in the foreground (`SelectionInk`).
- A theme says how its switches, checkboxes and radios are drawn, as it
  does its fields, buttons and segmented controls: `AdminTokens.selection`,
  an `AdminSelectionStyle` read through `context.selectionStyle` and given
  to `AdminTheme.from` as `selection`. `toggleWidth`, `toggleHeight` and
  `toggleKnob` size a `Toggle`'s track and knob, and `toggleKnobOn` a knob
  that grows as it turns on. `toggleOff` draws the off track filled
  (`ToggleOffStyle.filled`), as a clear track ringed in `controlBorder`
  around a knob in the same colour (`outlined`), or as that ring over a wash
  of the foreground (`tonal`); `toggleOn` fills the on track with the accent
  or, `ToggleOnColor.success`, with the success colour whatever the brand.
  `checkSize` is a `Check`'s box and `radioSize` a radio's; `radioMark`
  marks the selected radio with a disc around a `radioDot` dot in its
  on-colour (`RadioMark.disc`) or keeps its ring around a dot
  (`RadioMark.dot`). `ink` draws a checked box and a selected radio in the
  accent or in the foreground (`SelectionInk`), and `outline` rings the
  unchecked ones in `controlBorder`, `foregroundSecondary` or the foreground
  (`SelectionOutline`). `AdminRadii` takes a `radiusCheck`, a checkbox's
  corner; left out, it is `radiusSmall` capped at 4, as before. The stock
  Material `Checkbox`, `Radio` and `Switch` under `buildAppTheme` take the
  same ink, outline and on-colour.
- `Check.size` is deprecated: a box's size is the theme's,
  `context.selectionStyle.checkSize`.
- A drag is never the only way to resize a `SplitView`. Each divider is a
  Tab stop, announced as a slider whose value is the share its pane takes
  of the two panes it parts. ← and → move a divider between side-by-side
  panes the way the arrow points, in either reading direction, and ↑ and ↓
  one between stacked panes, 16 logical pixels a press. Home and End take
  its pane to its smallest and its largest, within `minSizes`, and Enter
  collapses the pane to its min size, then restores the size it had. A
  divider's pane is the one before it, or with `initialSizes` the sized
  pane where the other is the free one, so Enter on an inspector's divider
  collapses the inspector. A right-click on a divider, or a long press with
  a finger, opens a menu of the same moves, each beside its key, and a
  screen reader's increase and decrease step the pane too. Each such move
  fires `onWeightsChanged` or `onSizesChanged`, as the end of a drag does.
  A focused divider is lit and ringed inside the view. `DisplayMessages`
  has `resizePanes`, `moveLeft` and `moveRight`, new.
- A `Tree` is operated from the keyboard, and moves a row without a drag.
  It is one Tab stop, the row that held focus last: ↑ and ↓ move between
  the rows on screen, Home and End go to the first and the last, → opens a
  closed parent and then goes to its first child, ← closes an open parent
  and otherwise goes to the row's parent, and Enter or Space opens or
  closes a parent; right to left, → and ← trade places. Tab goes on to the
  controls inside the focused row, then out of the tree. With `onMove`,
  Alt+↑ and Alt+↓ move the focused row among its siblings, Alt+→ nests it
  under the sibling above and Alt+← takes it out beside its parent, as in
  a `TreeEditor`, and each row ends in a ⋯ menu of the same four moves;
  focus stays on the moved row and a screen reader hears where it went. A
  caret is a button named "Expand" or "Collapse" with its row's expanded
  state, in a `TreeEditor` too, where it was a Tab stop with no name.
  `TreeRowInfo.moves` hands a row its moves as a `TreeRowMoves`, new, and
  `rowControls: false` leaves the keys and the menu to rows that are
  controls of their own, which `TreeEditor` passes: its rows work as
  before. `DisplayMessages` has `rowMovedUp`, `rowMovedDown`, `rowIndented`
  and `rowOutdented`, new.
- A `KanbanBoard` moves a card without a drag by a pointer as well as by
  the keyboard. With `onMove`, every card is a Tab stop, whether or not
  `onCardTap` opens it, so Alt+← and Alt+→ reach a card `canOpen` leaves
  out, which no key reached before. A ⋯ in the card's top end corner opens
  a menu with a "Move to …" item per other column: it shows while the
  pointer is over the card or focus is on it, stays up where the pointer is
  a finger, and is the Tab stop after its card. The "Move to …" actions a
  screen reader is offered on the card are as before.
  `CollectionMessages` has `moveCard`, the menu's name, new.

- An app can show on which days someone used something, and how much:
  `CalendarHeatGrid` draws a square per day, a column per week and a row
  per day of the week, over the `weeks` up to today's (26 by default) or
  the weeks of a `CalendarHeatGrid.range`. A day's value in `values` takes
  one of `levels` fills by its share of `max`, from the lightest up to
  `color`, the theme's first chart colour by default; a day without one is
  a faint square that shows on a card and on the page in every theme and
  mode, and `levels: 1` draws days used or not. Days after today are blank.
  The months are named above the weeks, every second weekday at the side,
  and a legend runs from "Less" to "More" under the grid's end. The names,
  the dates and the week's first day follow the app's locale, or `locale`,
  as a `Calendar`'s do, and `firstDayOfWeek` overrides the week's start. A
  day's `Tip` gives its date and value (`formatValue`) on hover, on a long
  press and under keyboard focus: the grid is one Tab stop, the latest day,
  which the arrows move by day and by week, and Home and End to the week's
  ends. Narrower than its weeks, it scrolls sideways under a drag, opening
  on the latest week, with the weekday names kept at its side; right to
  left, it mirrors. `DisplayMessages` has `heatLess` and `heatMore`, new.
- A cohort retention grid, or any matrix read by intensity, is a
  `HeatTable`: a header row over a few leading `labels` columns
  (`HeatTableLabel`: "Week of", "People") and a value column for each of
  its `columns` ("+1", "+2", …). A `HeatTableRow` holds a text per leading
  column and a `HeatTableCell` per value column, whose `share`, 0 to 1,
  sets how strongly it is tinted, under its `text`, by default the share as
  a percentage. A null cell, such as a week not reached yet, is left blank,
  which a 0% is not: it keeps a faint wash. The columns are as wide as their
  text, the value columns sharing the width left over; narrower than that,
  the value columns scroll sideways, with a scroll bar shown, under the
  leading ones, which stay put behind a rule. It mirrors right to left.
- `AdminPalette.heatFill` is a heat map cell's fill at a share of the
  strongest: an accent, by default the first chart colour, at an opacity
  rising with the share from a faint wash to the strongest at which
  `foreground` text still reads at 4.5:1 over `surface` and `background`,
  so a cell's figure stays legible on every step in every theme and mode.

- A `ListboxMenu` takes `optionsWidth`, the width its widest option needs,
  which `ListboxOption.widthOf` measures, and grows past its trigger to
  hold it, up to `ListboxMenu.maxWidth` and the screen's width. `Check.size`
  is the side of a check box.
- A `FilterOption` takes a `description`: a muted line under its label in
  the filter's menu, for what tells apart options whose labels are alike.
  The pill's summary shows the label alone.
- An `InputField` takes a `contextMenuBuilder`: the menu a right-click or a
  long press opens in it, in place of the platform's, such as spellings for
  the word under the pointer above the usual Cut, Copy and Paste. On the web
  the browser's own menu is off while the pointer is over such a field, as
  over a `ContextMenuRegion`, and the field opens its own whether it took
  the focus from a click or from the keyboard.
- A `Shell` can go without a sidebar: a tool of one screen, or an app whose
  navigation sits in its top bar, a switch or a row of tabs. The page then
  takes the width at every size, and the top bar keeps its `leading`, in
  either span, starts its content at the page gutter, in line with the
  page, and has no menu button, unless the shell has a `drawer`, which a
  compact shell still opens from it.
- `ZoomController.show` zooms a `ZoomView` to a region of its content, in
  the content's pixels, such as one the app painted over the picture: as
  large as the view holds it and centred on it, no larger than `maxScale`
  and no smaller than fitted, stopping at the content's edge as a pan
  does, in the same step as the other controls.
- A `SplitView` can keep its side panes at a size of their own, as a
  desktop app keeps its sidebar and inspector: `initialSizes` gives each
  pane its width or height in logical pixels and one pane none, the free
  pane, which takes what the others leave and alone follows the view as it
  resizes. A divider resizes the sized pane beside it, and
  `onSizesChanged` reports the sizes after a drag. Short of room, the sized
  panes give way, down to their `minSizes`, before the free pane goes under
  its own, and take their sizes back as the view widens. `SplitView.two`
  takes `firstSize` or `secondSize` for the same.
- The master list of a master / detail layout has a row of its own:
  `ListRow`, a title with a muted subtitle under it, between a `leading`
  widget (an icon, an `Avatar`, a `StatusDot`) and a `trailing` one (a
  `StatusPill`, a `Tag`, a count, a timestamp). A column of them fills the
  first pane of a `SplitView`, whose next pane shows the detail of the
  `selected` row. The selected row takes a selected table row's fill and is
  announced as selected; hover and press lay the state layer over it, and
  the subtitle stays at 4.5:1 on every fill. The title and the subtitle
  take one line each and end in an ellipsis, so a long title never pushes
  the trailing widget out, and the row mirrors right to left. Without
  `onTap` a row does not open: no hand, no hover, no Tab stop and no
  button, and its text can be selected.
- An app can show a large picture, a photo, a scan or a plan, and let the
  reader look at it closely: `ZoomView` lays its `child` out at
  `contentSize`, the picture's own pixels, so what the app paints over the
  picture is in its coordinates, and opens it fitted, centred, with nothing
  painted in the bands beside it. The wheel zooms about the pointer, a
  trackpad pinches and pans, a drag pans under the open hand, a double click
  goes to actual pixels and back, and with focus `+`, `-`, `0` and `1` zoom,
  fit and show actual pixels, with or without ⌘ or Ctrl, and the arrow keys
  pan. It never shows the picture smaller than fitted or larger than
  `maxScale`, 800% by default, and stops panning at the picture's edges,
  centring it along an axis it does not fill. Fitted, it stays fitted as its
  pane resizes; zoomed in, it keeps the point at its middle. Zooming only
  transforms the child, which is never built again by it. A floating bar in
  the bottom end corner zooms out, shows the percentage, zooms in and fits
  (`showControls`), and a `ZoomController` drives it from the app's own
  controls. Steps take the theme's medium motion. `DisplayMessages` has
  `zoomArea`, `zoomAreaHint`, `zoomIn`, `zoomOut` and `zoomToFit`, new.
- An app can show a job's output, a deploy, an import, a build, as it runs
  or after: `LogView` draws its `LogLine`s, oldest first, in the theme's
  `monoSmall`. A line's `prefix`, a time or an elapsed "12.4 s", sits muted
  in a column as wide as the widest, right-aligned in tabular figures, and
  its `severity` tints it: success, warning and danger in their text-safe
  colours, info plain. It opens on the last line and keeps it in view as
  lines arrive, a burst of them in one frame too, while the reader is at the
  end; a reader who scrolls up stays on what they are reading until they
  scroll back down. With `follow: false` it opens on the first line and
  moves only when scrolled. It fills the height it is given, builds lines
  as they scroll into view, wraps long ones, mirrors right to left, and is
  a read-only place whose selection copies one line per line. With no lines
  it shows `emptyText`, or `DisplayMessages.logEmpty`, new: "No output
  yet".
- A dashboard can hold its layout while its figures load. `BarList`,
  `LineChart` (and `LineChart.time`) and `BarChart` take `loading`, as
  `StatCard` does: the list keeps its labels, its bars and values pulse,
  and a chart keeps its legend over a skeleton of its plot. Each is exactly
  as tall as it is loaded, so nothing below moves when the values land. A
  `BarList` row with an empty label stands for a row not known yet.
  `SkeletonText` is new: a skeleton exactly one line of a text style tall,
  for a page's own placeholder rows, and the one `StatCard` draws with.
- A click picks a `Combobox` option in an app wrapped in a `SelectionArea`.
  A press held past the tap timeout let the area take focus from the field,
  which closed the list before the release reached the option, so the
  value stayed as it was. Arrows and Enter already worked. A press in the
  list now keeps focus in the field, and a click elsewhere still closes it.
- On the web, a two-finger swipe no longer takes the browser back a page,
  which it often did while scrolling a wide table back to its start.
  Flutter lets the browser have a scroll that no scroll view under the
  pointer uses: one at a view's edge, over a header, or a little off a
  view's axis, and on a Mac the browser takes a sideways one as "back".
  Once one scroll anywhere on the page has reached Chrome, it goes back on
  later swipes even when the app keeps every event of them, so keeping only
  the scrolls over a wide view is not enough. `BrowserSwipeGuard`, which
  `AdminScope` now mounts, keeps every scroll in the app, wherever the
  pointer is. The browser's back button and Cmd+[ still go back.
- The top bar can run over the page alone, beside a sidebar as tall as the
  window, as Ant's side layout does: `AdminShellStyle.topBarSpan` is
  `TopBarSpan.window`, the default and the frame as before, or
  `TopBarSpan.page`. With `page`, the `TopBar`'s `leading` heads the
  sidebar, as tall as the bar and in the sidebar's palette. It heads the
  rail too, centred, where it reads `Sidebar.isCollapsed` to fit. When
  compact, it stays in the bar. The bar's content starts at the page
  gutter, and the sidebar keeps the top inset. The page keeps its state as
  a theme changes the span. The example's shell has two previews of it.
- A failure the app expects shows in its words, and only a bug is reported.
  Anything but a `FormSubmitException` that a `ValueFormController`'s
  `onSubmit` throws is kept as `submitFailure`, a new getter of
  `FormController`. `FormSaveBar` and `FormActions` word it through
  `ErrorTextScope` when the controller has no `submitError`, so an
  unreachable server says so beside Save without a conversion in each
  form. Before, any such failure read as "Couldn’t save" and was reported
  to `FlutterError.onError`, which fails a widget test. Now only an
  `Error` is reported. An async field check that throws still passes, and
  is reported only when it throws an `Error`. `showConfirmDialog`'s
  `errorText` defaults to `ErrorTextScope.describe`, which an app's scope
  words, rather than "Something went wrong. Try again.", and an `Error`
  out of `onConfirm` is now reported too.
- A refresh the user did not ask for can run in the background:
  `AsyncValueController.refresh(background: true)` and
  `CollectionController.refresh(background: true)`. Nothing on screen says it
  runs: `loading` keeps its value and no progress bar shows. The value or the
  rows change in place when the answer lands, and a failure still shows as the
  error. Use it after an edit, on a push or on a timer.
  `CollectionRealtime.bind(background: true)` refetches that way. A local
  change that settles while a background refresh runs is kept on the page it
  lands, as it is for any other load.
- Every control the kit builds can be found by a key the app gives it, so a
  test reaches it without its words, in any language. A data object that
  describes a control takes `key`, put on the control built for it, or on its
  row when a narrow layout folds it into a menu: `NavItem`, `MenuItem`,
  `MenuCheckboxItem`, `MenuSubmenu`, `TabItem`, `SegmentOption`,
  `ChoiceOption`, `SwatchOption`, `AccordionSection`, `StepItem`, `Crumb`,
  `BulkAction`, `SaveBarAction`, `ComboboxOption`, `SelectOption` and
  `FilterOption`. A widget or a function with a control of its own takes
  `<part>Key` for it: `showConfirmDialog(confirmKey:, cancelKey:)`,
  `ErrorState(retryKey:)`, `Modal(closeKey:)`, `SideSheet(closeKey:)`,
  `SaveCluster` and `SaveBar(saveKey:, commitKey:, discardKey:)`,
  `FormSaveBar` and `FormActions(commitKey:, discardKey:)`,
  `FormWizard(backKey:, nextKey:)`, `Pagination` and
  `Pager(previousKey:, nextKey:)`, `Collection(previousPageKey:,
  nextPageKey:)`, `Toast(actionKey:)`, `BulkActionBar(clearKey:)`,
  `SearchField(clearKey:)`, `SignInForm(emailKey:, passwordKey:, submitKey:,
  forgotKey:)`, `SetPasswordForm(newKey:, confirmKey:, submitKey:)`,
  `ChangePasswordForm(currentKey:, newKey:, confirmKey:, submitKey:)` and
  `NewPasswordFields(newKey:, confirmKey:)`. A folded `IconAction` keeps its
  key on its row in the save bar's menu. `FormWizard` keyed its footer by
  `ValueKey('back')` and `ValueKey('next')`, which an app's own `Key('next')`
  equals; it now keys them by a type of its own. The README's API conventions
  say the rule, and *Testing an app on the kit* shows it.
- A tap target leaves its text out of any `SelectionArea` above it: `Tappable`,
  `CursorRegion`, `Button`, a `CollectionTable` row that opens, a cell edited
  on a double tap and a column header (both under the arrow), a field's label
  (which focuses the field, under the arrow cursor a browser gives a label),
  a tags field's box, a collapsible field group's header, a reference field's
  result rows and load-more, and the image cropper's aspect chips. Before, a
  drag across their labels selected them and only the cursor changed, or the
  I-beam showed. `MentionText` under a tap target stays
  plain rather than opening a selection area of its own, which also put a
  second Tab stop inside the target. The example's selection sweep pumps every
  demo under a `SelectionArea` and fails on selectable text under a target.
- Every control shows the hand off the web too, so a development build on the
  desktop looks like the shipped web app. `Button`, the tree's caret, a
  collapsible field group's header, a reference field's rows and load-more and
  the image cropper's aspect chips took Material's platform-adaptive default,
  the arrow off the web, while `Tappable` showed the hand. A selected option,
  a selected swatch and the current page number show the hand like a selected
  tab (they showed the arrow), and a kanban card that opens shows the hand
  even when it can also be moved (it showed the open hand).
- A collapsed `Sidebar` rail opens over the page, expanded, so its labels
  are within reach: when the pointer rests on it for
  `Sidebar.railOpenDelay`, and when focus moves into or within it by a key.
  The page does not move. It closes as the pointer or focus leaves, on
  Escape, and as an item opens; a menu opened from it, such as a
  `SidebarAccount`'s, keeps it open. A click on the shut rail opens the item
  and keeps the rail shut until the pointer leaves. The column moves to the
  overlay while it is open, keeping its scroll, focus and keys, so a test
  finds one row per item, open or shut.
- `Shell.hasDrawer(context)` says whether the frame opens its navigation as
  a drawer from the top bar's menu button: compact, and now also between
  the breakpoints beside a collapsed rail. `Shell.openDrawer` opens it in
  both. A top bar of the app's own shows its menu button by it.
- A list can hold rows that open and rows that do not, such as an upload
  still on its way among the files that have arrived: `canOpen` on
  `CollectionTable`, `CollectionCards`, `KanbanBoard` and `Collection` says
  which rows `onRowTap` or `onCardTap` opens, and null opens them all. A row
  it leaves out is content, not a control: it shows no hand, is no Tab stop
  as a card, opens on no Enter and announces no open action. A table cell of
  such a row edits on a double tap, as in a table with no row tap. A card
  under a selection still selects on a tap, and a board's card still moves.
- A screen that owns its `CommandRegistry` can dispose it as it unmounts,
  while the widgets under it withdraw their commands. A command withdrawn
  during a frame notifies after it, and that notify reached the disposed
  registry, an assertion in debug, as did a command withdrawn from one
  already disposed. A disposed registry now notifies nobody.
- A theme says how its segmented controls are drawn, as it does its fields
  and buttons: `AdminTokens.segmented`, an `AdminSegmentedStyle` read
  through `context.segmentedStyle` and given to `AdminTheme.from` as
  `segmented`. Its `variant` is a `SegmentedVariant.track`, a recessed
  track whose selected segment is a raised knob that slides between them,
  or `SegmentedVariant.joined`, segments in one outline with the selected
  one filled. `inset` is the gap between a track and its knob,
  `trackOutline` and `knobOutline` ring them in a hairline, `indicator`
  adds an accent pill at the knob's foot, `checkmark` a check before the
  selected label, `inverse` fills a joined selection with the foreground
  inside a foreground outline, `radius` gives the control a corner of its
  own, and `labelWeight` weighs every label alike.
- A `BarListItem` takes a `detail`, a second figure after its value, muted,
  as the app formats it: a funnel step's share of the first ("84%") beside
  its count, or a second count ("4,120 times") beside the number of people.
  The details stand in a column of their own after the values, each at its
  end edge, so they read down the rows; baked into the label, a figure was
  the first thing a narrow card cut and lined up with nothing. While the
  list loads, a row given a detail shows a pulsing bar in its place.
- A `StatCard` takes a `trend`, a small chart of its figure's recent
  history such as a `Sparkline` or a `BarSparkline` of the last 30 days.
  It stands beside the figure, at the card's end and at its own width,
  while it is no taller than the figure's line and the figure keeps beside
  it its one-line width, and at least `StatCard.minValueWidth` (96): the
  card is then as tall as one without. Otherwise, on a narrow tile such as
  one of two across a phone, or with a figure too wide to share its line,
  it goes under the delta and the caption, across the card, along its
  bottom edge, so the label, figure and delta of the cards in a `StatGrid`
  row stay level, trend or not, and trends under their figures line up
  along the row's bottom. A trend that fills its width, such as
  `Sparkline(width: null)`, always goes under. The chart is left out of
  the card's sentence for assistive technology, where the delta already
  speaks the change. While loading, the card shows a pulsing block of the
  trend's size in its place, for a figure `minValueWidth` wide or as wide
  as its `value` when given one, so a loading card given the trend the
  loaded one will have, with any values, is as tall as it. It mirrors
  right to left.
- `shadcnDarkSidebarPalette` is the palette the shadcn theme's sidebar draws
  with in dark mode, as `antSiderPalette` is Ant's sider: the dark palette
  on the `--sidebar` rail.
- A field that links several records (`ReferenceField`) keeps its list open from
  the first pick. In an empty field the list closed after one record and the
  keyboard went back to the control before the field, so linking several meant
  opening the list again.
- A page that scrolls (`PageScaffold`) moves its body without drawing it again.
  Every card, chart and paragraph of the page was drawn again at each frame of a
  scroll, on the screen or not, which made a long dashboard stutter on a slow
  computer. Nothing is to be done. In a `PageScaffold.slivers`, a heavy box of
  your own between the slivers, such as a chart, can have the same with a
  `RepaintBoundary` around it; the rows of lists and tables already do.
- A click that closes a menu, a popover or a dialog no longer opens the tooltip
  of the button that gets the focus back. It opened with the pointer elsewhere,
  and stayed until the next click. A `Tip` still opens as a key, or your code
  after a key, moves the focus to its child. A child whose `Tip` gets a message,
  or loses it, keeps the focus, which it lost.
- When the text of a `DateRangePicker` does not fit its button, a tooltip shows
  it whole, under the mouse or when the keyboard focus is on the button. It was
  cut with no way to read the rest but to open the calendar.
- While the pointer or the keyboard is on a toast, none leaves by its time, and
  each goes on with what it had left once you are off them. A newer toast that
  finds the stack full then waits its turn, where it pushed the oldest out; with
  a free place it shows at once. A neighbour that timed out used to slide
  another toast under the pointer, and a click meant for Undo missed it or undid
  something else. A pointer that rests where a toast comes in, such as on the
  Save just clicked, holds nothing until it moves or clicks there.
- On macOS, Windows and Linux, the empty margin around the toasts and the gap
  between two of them no longer swallow clicks: they reach the page.
- ⌘S or Ctrl+S no longer saves a form that is covered or hidden: a page under
  the command palette, a sheet or the navigation drawer, a page in a nested
  navigator under a dialog, a page kept in an `IndexedStack` while another one
  shows, or a form on a tab that is kept while another tab shows a form of its
  own. A form inside the dialog or the sheet is saved as before. Under a dialog
  the key is still taken, where the browser could open its own "Save page".
- With several forms on a page, ⌘S or Ctrl+S saves the one being edited. Of two
  cards with their own `FormActions`, typing in the first saved the second. The
  key now goes by the `ValueForm`, the `FormErrorsScope`, the `Panel` or the
  pop-up the focus is in, and otherwise saves the last form with unsaved
  changes; `FormShortcuts` says how it chooses. Pressed again, or once the form
  was saved by its button, it saves no other one that already had changes then.
  A card that saves on its own needs a `ValueForm` or a `FormErrorsScope` of its
  own where it is no `Panel` or shares one with other fields. Without one, a
  card that is no `Panel`, inside the `ValueForm` or the `FormErrorsScope` of a
  page with its save on top, now has the key save the page.
- A `LineChart`, a `BarChart` and a `DonutChart` show their values. Pointing at
  one opens a card beside that place with its category or its date and the value
  of each series there, or the slice's value and its share, and marks the place
  on the chart. Only the axis told them before. A finger held on the chart shows
  them too, and no longer opens a `ContextMenuRegion` around it there.
- The card writes a value as the axis does where the chart has a `formatY`, and
  exactly without it. The new `formatValue` gives it a form of its own, such as
  '€1,234.50' beside a tick of '€1.2K', and `LineChart.time` takes a
  `formatTime` that names an instant, such as 'June 2026' for a month's total.
  A category whose label was left blank to thin the axis is read without a name:
  give it its name, as the axis leaves out those it has no room for.
- With the keyboard, those three charts are a Tab stop each, on their latest
  point: the left and right arrows, Home and End read the others, and Escape puts
  the card away. A screen reader is told the points and the slices with their
  values, where it was told the names on the axes and in the donut's legend; of
  more than 300 points, evenly spread ones.
- The legend of a `DonutChart` writes each slice's value and its share after its
  label, in two columns, where it had the labels alone: they read on a phone and
  on paper too, where nothing points at a slice. `formatValue` writes them as it
  does on the card, and they are copied as the rows of a table. A chart too
  narrow for them, or given a height where its ring would be smaller for them,
  lists the labels as before. `showFigures: false` does so everywhere, for
  labels that hold a figure already.
- A box as wide as its text, such as the values of a `BarList` or a column of a
  `HeatTable`, holds it where the reader has set a letter or word spacing of their
  own, as some browser extensions do. It was measured without.
- `showReadout: false` leaves a chart without the card and the Tab stop, for one
  whose values stand beside it. A screen reader is told them all the same.
- A chart can have a missing value: give one that is not finite, such as
  `double.nan` or an average of nothing (`0 / 0`). The line of a `LineChart` and
  its fill break there, and a lone reading between two gaps is a dot. A bar or a
  slice of a `DonutChart` is left out, and a row of a `BarList` shows a dash and
  comes last. `Sparkline` and `BarSparkline` do the same, and a `BarSparkline`
  with `highlightLast` and no last value highlights no bar. A day of a
  `CalendarHeatGrid` is then one without a value, and a `max` of NaN is as none.
  One such value used to empty a whole line chart, labels included, and a
  `BarChart`, a `BarList` or a `CalendarHeatGrid` failed to build. A line or bar
  chart with no value at all draws as an empty one.
- A `ProgressRing` given NaN, such as 0 used of 0, is empty, where it was full.
  Given infinity, such as 5 used of a quota of 0, it stays full.
- A `Sidebar` longer than the window shows the current page's item. After a
  reload or from a link, the list stood at its top and the item could be out of
  sight, in a group too. It now scrolls to the item as the sidebar first shows,
  in the navigation drawer as well, and as an item becomes the current one. An
  item already in sight does not move the list, one cut by its edge comes in
  whole and stays under the pointer, and a page listed twice needs only one of
  its items in sight. A list the user has scrolled stays there until another
  item becomes the current one. A collapsed rail shows the icon of the item, or
  of its group.
- End and Home reach the last and the first item of a long `Sidebar`. They
  failed with an error and left the keyboard where it was when that item was far
  out of sight (from about 29 items in a window 720 high), and scrolling the
  focused item away with the wheel lost the keyboard.
- In a long `Sidebar`, the item a key goes to comes into sight with its whole
  focus ring, and stays there as a group unfolds or the window gets lower, until
  the user scrolls or clicks, or another item becomes the current one. An arrow
  key moves the list only when it has to, and Tab goes through the header, every
  item, then the footer. Once the list was scrolled, Tab could go to an item out
  of sight, or to the items before the header, and each arrow key put the item
  at the bottom of the list.
- A `Sidebar` builds every one of its items, in sight or not, where it built
  those near the window. Up to a hundred or so it makes no difference; a list of
  many hundred records belongs in the page.
- `RecordListField` takes `reorderable: true`: with two rows or more, each has a
  handle, and dragging it moves the row with its values, messages and change
  marks. Saving keeps the new order and discarding brings the old one back. The
  rows of a record list could not be put in another order.
- `RecordListCell` has `idAt(index)`, what tells a record from the others
  wherever it is in the list, which a `RecordListField` with `reorderable` knows
  its rows by. A list of your own that extends `RecordListCell` needs no change;
  give the record's id there so that a row that moves keeps the keyboard and
  what its fields hold. A class that implements `RecordListCell` has to add it.
- Removing a row from the keyboard, in a `RecordListField` with `reorderable` or
  a `Repeater` with `onReorder`, goes on to the next row's remove button, then
  the last row's, then the add button. A row that goes while someone is typing
  in it leaves the keyboard in its place, where no key does anything and Tab
  goes on. In a list that does not reorder, removing the last row now goes on to
  the remove button of the row before; the rest is as it was.
- Holding Enter or Space on a remove button of a `RecordListField` or a
  `Repeater` removes one row. In a list whose rows have no keys, it removed one
  row after another.
- A `Repeater` with `onReorder` keeps what its rows' fields hold as it goes from
  one row to two or back, and as it is disabled or made read-only and back. It
  keeps the keyboard too, but for a list that is disabled, whose fields let go
  of it. Both were lost as its handles came and went. It also reports no
  duplicate key when rows are added or removed during a drag, nor any error when
  a row that holds linked records is dragged under an `AdminScope`, and Page
  Down from a row scrolls the page. Such a list, of one row or read-only too,
  can no longer be measured by an `IntrinsicHeight`; one of two rows never
  could.
- The handle of a `Repeater`'s row has a name for screen readers, "Move item 2",
  in each of the kit's languages (`FieldsMessages.moveItemAt`). It had none. A
  class of your own that extends `FieldsMessages` has to add it.
- A refused save brings the whole field into view, its message included, when
  the field is in a row of a list that reorders. The message could stay under
  the save bar.
- A date field takes no day outside its bounds, however it is entered.
  `DateBody` disabled the days outside `min` and `max` in its calendar, and took
  them when they were typed or pasted. Such a day now stays in the editor as
  typed, with a message such as "Enter a date from Jun 10, 2026 to Jun 20,
  2026", and the field keeps the date it had before, or stays empty. The message
  waits until nothing still to be typed can bring the date inside. With
  `editor: DateEditorStyle.inline` the field turns red and `onInvalid` gets the
  message, for the app to show. The day a field had as the keyboard came to it
  is always taken, so the time of an old record can be corrected. The cells of
  the popover still report a date as each part goes in: on the way to a day
  outside, `onChanged` can be told a day inside, and then the value there was
  before, null if the field was empty. An app that checks the date again as it
  saves can go on doing so.
- `DateField`, `OptionalDateField` and `MaskedDateField` take `min` and `max`,
  the first and the last day, both included, whatever their time of day. A
  form's date field had no way to give them.
- A date field keeps a date in UTC in UTC. With a value such as
  `DateTime.utc(2026, 6, 18, 14, 30)` it showed 14:30, and gave back a local
  14:30 once anything was changed: another moment, off by the user's offset.
  What `DateBody`, `MaskedDateField`, `DateField` and `OptionalDateField` report
  is now a `DateTime.utc` when their value is one, also after the field was
  emptied and filled again. A field with a local date, or that never had one,
  reports local dates as before. An app that turned the result back into UTC by
  its digits (`DateTime.utc(d.year, d.month, …)`) can drop that. One that starts
  from a UTC value and stores the local form of what it is told (`d.toLocal()`)
  has to convert the value it gives the field as well, since the field shows the
  hour of the value it is given. A test that expects a local date from a field
  in UTC has to expect a UTC one.
- `FieldsMessages` has `dateBetween`, `dateNotBefore` and `dateNotAfter`, in
  every language of the kit: what a date field says of a day outside its bounds.
  A class of your own that extends `FieldsMessages` has to add the three.
- A date typed in the popover of a date field keeps the time it had. Typed a
  part at a time, a date passes by others, and where one of them was a day whose
  clock skips that hour, the time moved for good: 03/12/2026 typed over January
  29, 2:30 AM went by March 29 and ended on 3:30 AM in Paris, and a date without
  a time could end on 1 AM where the clock changes at midnight, as in Santiago.
- In a `MaskedDateField`, and a `DateBody` whose `editor` is `inline` or
  `masked`, the month, the day or the year can be selected and typed over, and
  the rest of the date stays. 07 typed over the month of 06/15/2026 gave July
  13, 1026, with no message.
- `WidgetState.focused` is reported only while a focus ring would show, in the
  states a `Tappable.states` builds from and in the `statesController` of
  `Tappable`, `IconAction`, `Toggle`, `Check`, `ChoiceOption`, `SegmentOption`,
  `NavItem`, `NavGroup`, `FieldTrigger`, `MediaTile`, `MediaListTile` and
  `UploadZone`. It was reported where a mouse click brought the focus too; it
  now waits for the next key. To know where the focus is, whatever brought it
  there, listen to the `focusNode` of a control that takes one, or put a
  `Focus(canRequestFocus: false, onFocusChange: …)` around it. The controller of
  a `Button` reports the focus as before, and so does a focused state you pin on
  a control to show it in a catalog.
- A `FocusRing` around a control of your own sees to when it shows. Give its
  `focused` whether the control has the focus, from `onFocusChange`; one given
  `onShowFocusHighlight` still works.
- A mouse costs less under `TouchTargetAdjustment`, which is on by default: the
  control near a point is looked for once a finger comes down there. It was
  looked for each time a mouse moved or scrolled and after each frame, though
  only a finger is ever helped. Over a form of 176 fields that was a third of the
  work of moving the mouse and a tenth of scrolling. Touches press what they did.
- `FormFieldRegistry.entries` no longer fails while a field with the focus is
  scrolled out of a `ListView`: the field follows those on screen. The form's
  fields could not be listed in the command palette then, nor its first invalid
  one found.

### Looks

- The legend of a `DonutChart` has each slice's value and its share after its
  label. It is wider, so in a card with room for the labels alone beside the ring
  it goes under it, a slice to a row, and the card is taller. So is one whose
  legend was under the ring already, where labels shared a line.
  `showFigures: false` keeps the legend as it was.
- The lowest value on the axis of a `LineChart` or a `BarChart` without `labels`
  shows whole. Its lower half was cut at the chart's edge. So does the dot of a
  `LineChart`'s last point there, with `showDots`.
- A card picked up on a `KanbanBoard`, with the mouse or a finger, stays under
  the pointer where it was taken, tips around that point and is as wide as it
  was in its column. It jumped to hang from its top left corner, as wide as
  the column lets a card be.
- A field's comments popover is at most 360 tall, as other menus are, and the
  quote over the messages scrolls with them. The messages alone scrolled, in
  240, under a quote of any height.
- In a collapsed `Sidebar`, a `NavSection`'s rule takes the height of the
  section's label, 34px where it took 17px under the kit's own theme, so
  that the items keep their place as the rail opens.
- The bar a `CollectionHeader` shows while rows are selected is as tall as
  the toolbar it replaces, its controls on the middle line. Over a toolbar
  on several lines it was one line tall; over one line it is as before.
- An `AssetLibrary` with nothing to show says so in its title alone, as a
  collection does: "No assets yet", or "No matching assets" after a search
  or a filter. A sentence under it said what to do. `AssetsMessages` lose
  `noAssetsYetHint` and `noMatchingAssetsHint`.
- A `StatCount`'s `icon` is drawn at the theme's small icon size, 14px by
  default, beside its line as a status line's is. It was 8px, the dot's
  size, and a lock read as a speck. The lines of a breakdown holding an
  icon start their text after it, level with each other.
- An `Avatar` too small for its initials shrinks them to fit, where the
  circle clipped their edges: two wide letters at 10px are wider than a
  16px mark. Under 18px the initials start below 10px, at 56% of the mark.
- A modal opened from chrome drawn in a palette of its own, such as a dark
  sidebar's account menu, is drawn in the page's palette. `showModal`
  took on the chrome's theme, as a route takes on the themes around what
  opens it, so the modal came up dark; an app had to pass a context from
  outside the sidebar. `showSideSheet` took its scrim from the chrome the
  same way.
- An outlined `Tag` given a `color` or a `severity` is drawn in it: its
  border is the accent and its label and icon the accent shaded to read on
  the surface, on the surface's fill. It was neutral whatever it was given,
  so an outline could not carry a tone, as an item outlined once it is
  handled, in its priority's colour still, needs to. Without either it
  keeps the token border.
- A table's number editor holding text that is no number says so: "Enter
  a number like 1,234.5", on a card under the cell. It was marked invalid
  and said nothing.
- Where the kit drew one role in both a plain and a rounded Material
  glyph, it draws the rounded one, as it does everywhere else: the close
  of a bulk action bar's clear, a filter's remove and a media item's and
  a reference's cancel and remove; the check of a media tile's selection
  and of a comment's Resolve; the add of a saved view and of a media
  field; an asset preview's, an upload's and a code field's error and
  success glyphs; the insert picker's search; a media item's and a
  reference's retry; the lock of a column that cannot be hidden; a saved
  view's delete; a media list's cover star; and the caret of a filter
  and of the column chooser's trigger. A rounded glyph rounds its plain
  twin's ends and corners, about 1 to 5% of its ink. The ⋯ of a bulk
  action bar, a save bar and a pager, the drag grip of a column chooser,
  a media list and a reference list, and the caret of the saved views, a
  breadcrumb, a tab, a language pill, an inheritable lane and a media
  filter (`keyboard_arrow_down_rounded`, the caret of every field, where
  they drew `expand_more_rounded`) are the same shape in both and move no
  pixel. A test that finds one of these by its glyph finds the rounded
  one.
- A `DiffView` card is headed with its field's label alone, where the
  field's key followed it in small muted type: "Meta description", where
  it read "Meta description  metaDescription". A card is announced
  without the key too. `showFieldKeys: true` keeps what it drew.
- In a right-to-left page, a `Field` or an `OptionalField` with an email or
  URL `keyboardType` is typed left to right from the left edge, its hint
  there too, where both ran from the right with the caret at the left of
  what was typed. A fixed prefix such as `https://` stands at the left of
  the address, where it stood at the right of it. `keyboardType: null`, or
  `textDirection: TextDirection.rtl`, keeps what it drew. Left to right,
  nothing moves.
- A `TopBar` too narrow for its parts no longer paints its row past its
  end. Its `leading` is cut to the room there is, and one that cannot
  shrink (a row of fixed parts) overflows inside its own box, where the
  search icon or the last action had been pushed out.
- A `ReferenceBody` with `maxItems: 1` shows a Replace button on its chosen
  row, before the Remove one: a 22px disc with a swap glyph. Changing the
  record took removing it and linking again.
- A reference picker takes the room there is beside the row or the button
  that opened it, and scrolls its results there, as a menu, a select's list
  and a combobox do. It kept its 400px where it had less, and stood over
  the field that opened it.
- A stock Material widget that takes the scheme's secondary container (a
  `FilledButton.tonal`, a selected `FilterChip`, a `NavigationBar`'s
  indicator) takes the palette's `softFill` under `onSoft`, as the kit's own
  soft button does. It took `primarySubtle` under `primaryText`. Only
  Material authors a soft fill, so only Material changes: its stock tonal
  button is M3's `secondaryContainer` under `onSecondaryContainer`, #E8DEF8
  under #1D192B (was #EADDFF under #6750A4), and in dark mode its label is
  #E8DEF8 (was #D0BCFF) on the same #4A4458.
- An overlay is filled as its theme's reference system fills it, where that
  is not the card's colour; every overlay was the palette's `surface`. Iris,
  Fluent and Carbon, and the light palettes of shadcn and Ant, do not
  change: their overlays are the card's colour in the reference too.
  - Material: a menu, a select's list, a picker, a hover card and the
    command palette are `surfaceContainer`, #F3EDF7 (was #FEF8FF; the dark
    palette's is already its surface). A modal and the asset picker are
    `surfaceContainerHigh`, #ECE6F0 and #2B2930 in dark mode (was #FEF8FF
    and #211F26). A side sheet is `surfaceContainerLow`, #F7F2FA and
    #1D1B20.
  - Ant, dark mode: every overlay and a toast are `colorBgElevated`,
    #1F1F1F (was #141414). An input on one keeps `colorBgContainer`,
    #141414.
  - shadcn, dark mode: a modal, the asset picker and a side sheet are
    `--background`, #09090B (was #18181B).
  - On those fills, what is drawn on the surface is drawn on the fill: a
    field or an outlined button in a Material dialog takes the dialog's
    colour, and a menu row's highlight is laid over the menu's. A colour
    held to a contrast is held to it on the fill, so some move a shade
    there: Material's warning text is #876200 on a menu (#8A6500 on a
    card), Ant's dark control outline #696969 on a modal (#626262).
- An overlay stands on its shadow alone where the theme's reference system
  draws it so, in light mode; every overlay was ringed in a hairline of the
  palette's `border` in every theme. Iris and shadcn keep the hairline, and
  so does dark mode in every theme: a shadow does not read on a dark page.
  Nothing moves, since the hairline was painted over the surface.
  - Material, Ant and Fluent: a modal, the command palette, the asset
    picker, a side sheet's inner edge, and every menu, select, picker and
    hover card lose it. The stock Material dialog and menus do too.
  - Carbon: every menu, select, picker and hover card loses it. A modal
    keeps it: Carbon's modal container is bordered in `$border-subtle-01`.
- A popover arrives and leaves as each reference theme's does, in the
  three themes whose system moves it; it was there, and gone, at once in
  every theme. This is every menu, select, combobox, date picker, hover
  card and field popover. Iris, Material and Carbon keep that: Carbon shows
  its menus and list boxes with no transition, and Flutter's Material menu
  unfolds in a way this motion does not draw. At rest nothing moves.
  - shadcn: it fades in from 95%, sliding 8 from its anchor's side, over
    150ms on CSS `ease`, and plays that back as it leaves.
  - Ant: it fades in unfolding from 80% of its height, from the edge by its
    trigger, over 200ms on `motionEaseOutQuint`, and folds away on
    `motionEaseInQuint`.
  - Fluent: it fades in sliding 10 from its anchor's side, over 400ms on
    `curveDecelerateMid`, and is gone at once.
- shadcn's dialog eases in and out on CSS `ease`, tw-animate's default,
  where it took the theme's `enter` and `exit` curves.
- A modal, a side sheet, a toast and a modal on a `ModalAnchor` start to
  leave slowly and are fastest as they go, in every theme, as each theme's
  exit curve says; they left fast and slowed to a stop. How long they take
  is unchanged, and nothing moves at rest or on the way in.
- A modal opened with `showModal` arrives and leaves as each reference
  theme's dialog does, where every theme only faded it over its medium
  duration. Iris and Material keep that. At rest nothing moves.
  - shadcn: the card grows from 95% as it fades.
  - Ant: the card grows from 20%, on `motionEaseOutCirc`, and shrinks away
    on `motionEaseInOutCirc`.
  - Fluent: the card grows from 85% over 250ms (was 200), and leaves on
    `curveAccelerateMin`.
  - Carbon: the card slides down 24 into place over 240ms (was 150), on
    the expressive entrance and exit curves.
- A toast is drawn in the inverse scheme in Material and Carbon, where it
  was a card in the page's own colours. The other four themes keep that.
  - Material: an M3 snackbar. On the light page a `#322F35` card under
    `#F5EFF7` text, with the dark scheme's status colours and accent; on
    the dark page a `#E6E0E9` card under `#322F35` text, with the light
    scheme's. It has no outline and no status bar (was outlined, behind a
    4px bar).
  - Carbon: the high-contrast notification. On the Gray 10 page a
    `#393939` card under white text behind a 3px bar in the inverse
    support colour; on the Gray 100 page a `#F4F4F4` card under `#161616`
    text. It has no outline (was tinted with its status, inside its
    border). An `Alert` keeps the low-contrast, tinted form.
- A tooltip's chip, and a stock snack bar, follow each reference theme's
  inverse surface, where every theme filled them with its foreground under
  its card colour. Iris and shadcn keep that.
  - Material: `#322F35` under `#F5EFF7` (was `#1D1B20` under `#FEF8FF`);
    in dark mode the chip is unchanged and its text is `#322F35` (was
    `#211F26`).
  - Ant: `#262626` under white (was `#1F1F1F`); in dark mode a dark chip,
    `#424242` under white, where it was light, `#E0E0E0` under `#141414`.
    The dark sider's tooltips are `#262626` under white too, where they
    were white under the sider's navy.
  - Fluent: `#333333` under white (was `#242424`); in dark mode a dark
    chip, `#3D3D3D` under white, where it was white under `#292929`.
  - Carbon: `#393939` under white (was `#161616`); in dark mode the chip
    is unchanged and its text is `#161616` (was `#262626`).
- A large control's text, and a small button's weight, follow Ant and
  Fluent, where every theme set a large button and a large field in the
  text of the medium ones, and a button's label in one weight at every
  size. The other four themes keep that: their design systems do.
  - Ant: a large button's label and a large field's text are 16/24 (were
    14/22).
  - Fluent: a large button's label and a large field's text are 16/22
    (were 14/20); a small button's label is regular (was semibold).
  The kit draws small buttons of its own (a toast's action, the
  notification centre's "mark all read", a `CopyButton`), so in Fluent
  those are regular too.
- Titles, a field's label and its error follow each reference theme, where
  every theme set a page's title and a `Modal`'s in its heading weight, a
  field's error at weight 500 and a field's label in `foregroundSecondary`.
  Iris keeps those.
  - Material: a page's title is regular (was 500), as `headlineSmall` is; a
    `Modal`'s title is `headlineSmall` too, 24/32 regular (was 16/24 at
    500), so its header is 8 taller; a field's error is regular.
  - shadcn: a field's label is in the foreground (was `#27272A`, and
    `#E4E4E7` in dark); a field's error is regular; a `Modal`'s title is on
    its own 28px line (was 27), so its header is 1 taller.
  - Ant: a field's label is in the foreground (was `#595959`, and `#C2C2C2`
    in dark); a field's error is regular.
  - Fluent: a field's label is in the foreground (was `#424242`, and
    `#D6D6D6` in dark); a field's error is regular; a `Modal`'s title is
    `subtitle1`, 20/28 (was 16 on a 24px line), so its header is 4 taller.
  - Carbon: a page's title is regular (was 600), as `heading-04` is; a
    `Modal`'s title is `heading-03`, 20/28 regular (was 16 on a 24px line
    at 600), so its header is 4 taller; a field's error is regular.
  In shadcn, Ant and Fluent the label of a form's `Field` is in the
  foreground at rest too, where it was in `foregroundMuted` (`#71717A`,
  `#707070` and `#616161` on a light page). In Material and Carbon a
  `StatCard`'s value, which is in the page title's style, is regular with
  it.
- An `Alert` and a toast follow each reference theme, where every theme
  drew an alert tinted with its status at the theme's radius, and a toast
  as an outlined card in the surface colour behind a 4px status bar. Iris
  and Material keep those.
  - shadcn: an alert is a card in the surface colour inside the neutral
    border, its icon alone in the status colour, with a 10px corner (was
    8); a toast has no status bar.
  - Ant: an alert's corner is 8 (was 6); a toast has no status bar and, on
    a light page, no outline.
  - Fluent: a toast has no status bar and, on a light page, no outline.
  - Carbon: an alert carries a 3px bar in the status colour on its leading
    edge; a toast is tinted with its status (was the surface colour) behind
    a 3px bar (was 4).
  A toast keeps its outline in every theme's dark mode, where its shadow
  does not read.
- A tooltip follows each reference theme, where its corner was whatever
  the theme's small radius was for its menu items and small buttons (8, 6,
  4, 2 and 0 in the five reference themes) around 8 by 4 of padding and
  caption text. Iris keeps those.
  - Material: a 4dp corner (was 8).
  - shadcn: an 8px corner (was 6), 12 by 6 of padding, and no delay: a
    tooltip shows as the pointer arrives (was after 400ms).
  - Ant: a 6px corner (was 4), 8 by 6 of padding around text at the body's
    14/22 (was the caption's 12/20), so a one-line tooltip is 34 tall (was
    28).
  - Fluent: a 4px corner (was 2) and 12 by 6 of padding.
  - Carbon: a 2px corner (was square) and 16 of padding all round, around
    text at the body's 14/20 (was the caption's 12/16).
- The picker of a `ReferenceField` or a `SingleReferenceField` opens with a row
  highlighted, in the colour a row has under the pointer: the first result, or
  the one already linked. No row was until the pointer was on one. Its "Load
  more" has that colour too, under the pointer and from the keys; it had the
  page's background, hardly to be told from the picker's own.
- A button that is loading, or was just turned off, shows its focus ring while
  it has the keyboard.
- A `CollectionTable`'s header and rules follow each reference theme, where
  every theme drew a `surfaceMuted` header under muted labels, over a
  `border` rule, with `borderSubtle` between the rows. Iris and Material
  keep those.
  - shadcn: no fill behind the header, its labels in the foreground; the
    rule under every row is the `--border` grey (was the fainter muted
    grey).
  - Ant: header labels in the heading colour (were the muted grey); the
    rule under the header is the split grey the rows use (was the darker
    control border).
  - Fluent: no fill behind the header, its labels regular (were semibold)
    in the foreground; the rule under the header is the one under the rows.
  - Carbon: the header is `$layer-accent`, the grey of its rules (was the
    near-white muted surface), under labels in `$text-primary`; the rule
    under every row is `$border-subtle-01` (was a grey barely off the
    surface).
  A `HeatTable`'s header takes the header's weight and keeps its muted ink.
- Each reference theme draws a `Tabs` line strip as its design system does,
  where every theme drew a strip 32, 40 or 48 tall, its labels at the
  button weight in the muted grey, the selected one in the accent over a
  2px bar as wide as its tab, on a hairline. Iris keeps those. A strip's
  height moves whatever is laid out under it.
  - Material: 40, 48 or 56 tall (was 32, 40, 48); labels at w500 (were w600)
    in on-surface-variant; a 3dp indicator as wide as the label, rounded at
    the top.
  - shadcn: 32, 36 or 40 tall; labels at w500 (were w600), the selected one
    in the foreground (was the primary, the same near-black); no rule under
    the strip.
  - Ant: 38, 46 or 56 tall; labels at w400 (were w600) in the text colour
    (were the muted grey), which take the primary under the pointer; an ink
    bar as wide as the label.
  - Fluent: 32, 44 or 52 tall; labels at w400 in the second neutral, the
    selected one at w600 in the foreground (was the brand colour); a brand
    indicator as wide as the label, round at both ends; no rule under the
    strip.
  - Carbon: labels at w400 in `$text-secondary`, the selected one at w600 in
    `$text-primary` (was Blue 60); the strip stands on a 2px rule (was 1px),
    which the selected tab's indicator covers.
  An enclosed strip changes only in its height and its labels' weight.
- Each reference theme draws its slider as its design system does, where
  every theme drew a 4px track under an 18px disc in the accent. Iris keeps
  those.
  - Material: a 16dp track, the secondary container past the handle, parted
    by a 4×44dp bar with 6dp on either side, half as wide under a press,
    and ending in a stop dot. The slider's row is 44 tall there (was 40).
  - shadcn: a 6px track under a 16px white thumb in a 1px ring of the
    primary, on the small shadow.
  - Ant: a 14px white thumb in a 2px ring of the primary.
  - Fluent: a rail in the neutral accessible stroke (was the divider grey)
    under a 20px thumb, the brand colour inside a 4px white band edged in a
    hairline.
  - Carbon: a 2px track under a 14px thumb, both near-black on a light page
    and near-white on a dark one (were Blue 60).
- A `ValueSlider` whose thumb is taller than a medium control is as tall as
  its thumb.
- Each reference theme draws its switch, checkbox and radio at its design
  system's sizes and with its marks, where every theme drew a 36×20 switch,
  an 18px box and an 18px radio filled around a light dot. Iris keeps those.
  - Material: a 52×32 switch whose off track is outlined in `outline` over a
    wash, around a 16dp handle that grows to 24dp as it turns on; a
    checkbox with a 2dp corner (was 4) outlined in on-surface-variant (was
    `outline`); a 20dp radio button that keeps its 2dp ring around a 10dp
    dot when selected.
  - shadcn: a 32×18 switch around its 16px thumb, and a 16px checkbox and
    radio.
  - Ant: a 44×22 switch around an 18px handle, a 16px checkbox, and a 16px
    radio around a 6px dot (was 8).
  - Fluent: a 40×20 switch, off a clear track ringed in the neutral stroke
    around a 14px thumb of the same grey; a 16px checkbox; a 16px radio
    that keeps its ring around a 10px dot when selected.
  - Carbon: a 48×24 toggle around an 18px knob, `$support-success` green
    when on (was Blue 60); a 16px checkbox with a 2px corner (was square)
    and an 18px radio button, both in `$icon-primary`, near-black on a light
    page and near-white on a dark one (were Blue 60): the outline, the
    checked box's fill, and the selected radio's ring and 8px dot.
- In the shadcn, Ant and Carbon themes `AdminStroke.controlStrong` is 1 (was
  1.5), each system's own border width. Beside the outline of an unchecked
  box and radio, what else is drawn with it is as much thinner there: the
  edge of a selected choice card, of a selected option in a `SelectBody` and
  a `MultiSelectBody` drawn as pills or cards and of a selected import
  source, the ring of an outlined `StatusPill`, of the current `Steps`
  marker, of a field's help button and of a `MediaTile`'s check, and a
  `Tree`'s landing slot. A selected edge there is told from a resting one by
  its colour, no longer by its width as well.
- A `Check`'s glyph is never larger than its box less 2, so it keeps a pixel
  clear of the edge of a box smaller than the theme's small icon.
- A knob in an outlined `Toggle` track casts no shadow.
- A `Tree` with `onMove` ends each row in a ⋯ button, after the row's own
  content, which is narrower by its 28px and a 4px margin. A tree whose
  rows carry their own menu passes `rowControls: false` to go without it,
  as `TreeEditor` does. The Tab stop of a tree that keeps `rowControls` is
  a row, ringed inside its edge, where it was each caret.
- A `KanbanBoard` with `onMove` draws a ⋯ on a chip of its own over the top
  end corner of a card, 28px square and 6px in: under the pointer and on
  focus, and for good on a touch screen. A card keeps what must stay
  readable out of that corner.
- A loading `StatCard`'s delta bar is as wide as the chip of a short delta,
  "12%": the chip's padding, its arrow and its words, measured as the chip
  lays them out. It was three times as wide as it is tall, about 7 wider
  than that chip at the normal size, 21 in Ant. Only the chip's words grow
  with the text size, not its padding or its arrow, so at twice the size
  the bar stood up to 80% wider than the chip, and a loading card two
  across a phone (165.5 wide) overflowed in Ant. The bar is narrower at
  every size, and a loading card fits wherever the card it becomes does.
  The catalog's stat card page has a phone-width preview, its tiles two
  across.
- A `BarList`'s values stand in a column as wide as the widest, each at its
  end edge, and every row's bar runs along the same track. Each row's track
  ended where its own value began, so a row with a short value had a longer
  track, and its bar drew longer than its share beside a row with a long
  one. The bar of a row whose value is narrower than the widest is now
  shorter by the difference, and the figures are measured again when a
  font loads.
- A loading `StatCard` keeps room for the delta and the caption it is given,
  and for no other. It kept room for both whatever it was given, so a card
  that loads into one with a caption alone stood taller by the height of
  the delta's chip, and one with neither by a whole row, and the page moved
  up when the figures landed. Their words are not shown while it loads, so
  a page gives the loading card the delta and caption the loaded one will
  have, with any words. A loading card given neither is a row shorter than
  before.
- Stock Material widgets under `buildAppTheme` draw the accent the way the
  kit's own controls do, at its contrast target. The label of an
  `OutlinedButton` or an `ElevatedButton`, and a selected `ListTile`, take
  `primaryText`; a checked `Checkbox`, a selected `Radio`, a `Switch` that is
  on and a `TabBar`'s indicator take `controlAccent`, their check and thumb
  `onControlAccent`. They took `primary`, which a light brand accent leaves
  under 4.5:1 as text and under 3:1 as a control. Among the shipped themes,
  the labels move in Iris Dark, Ant, Fluent Dark and Carbon Dark, and the
  controls in Fluent Dark only. The catalog's Foundations / Stock Material
  page shows them under the theme's accent and under a light one.
- Between the breakpoints, beside a collapsed rail, the `TopBar` leads with
  its menu button, as it does when compact, and its `leading` moves after
  it. The rail opened over the page carries the theme's medium shadow on its
  edge. A section label is laid out at the sidebar's width and revealed as
  the sidebar widens, as an item's row is, rather than wrapped to the
  widening width. The catalog's shell demo folds to the rail between the
  breakpoints, and has a tablet-width preview.
- A `CollectionTable` flex column whose share of the width would fall under
  its `minWidth` keeps that minimum, and the other flex columns share what is
  left. It used to keep its minimum on top of their full shares, so a table
  whose columns fit scrolled sideways by the difference, with an edge shadow
  saying there was more. A table now scrolls only when its columns' minimum
  widths outgrow it, and the flex columns beside a held one are narrower by
  what it took.
- A `CollectionCards` card lifts under the pointer only when a tap on it
  does something: it opens, or it selects. A card with neither, in a grid
  with no `onCardTap` and no selection or left out by `canOpen`, keeps its
  resting border and no shadow. Every card used to lift.
- A `MaskedBody` with `ghostMask`, and so a `MaskedDateField` and the
  `inline` and `masked` editors of a `DateBody`, draws the field's outline
  alone. The decorator that lays the ghost over the field drew an outline of
  its own, which Material coloured for the state: the colour scheme's
  `outline` at rest and its `primary`, 2px wide, under focus, with a 4px
  corner inside the field's own.
- The menu of a `SelectBody`, a `MultiSelectBody` and a `FilterBar`'s
  choices grows to its longest option, from the trigger's width up to
  480px and the screen's width, so options that differ only near their end
  can be told apart. It stayed the trigger's width, at least 200px, and cut
  every option to one line. An option's label and description now take up
  to two lines before the ellipsis, in every listbox: one longer than the
  widest menu wraps, as does one in a combobox's or a mention's list, which
  keep their field's width.

- A `Segmented` is drawn as each theme's reference system draws one. It was
  an outlined strip in every theme, its dividers the field outline at full
  height and its selection the soft primary tint, which read as a row of
  cells rather than a choice. Iris, shadcn and Ant now draw a track, the
  hover wash over what lies beneath, with the selected segment a raised knob
  in the surface that slides to the next selection over the theme's medium
  duration, its label in the foreground and the others in the muted shade
  that holds 4.5:1 on the track: Iris rings its knob in a hairline 3 in,
  shadcn lifts it on its small shadow 3 in, as its tabs list does, and Ant 2
  in, as its `Segmented` does, with regular labels. Fluent rings the track
  too and sets a 16px accent pill on the knob's foot, its labels lifted half
  the pill's height, as its `Segmented` does. Material keeps the outlined
  segments, the selection now in `softFill`, M3's secondaryContainer, under
  `onSoft`, with a check before its label or in its icon's place, and room
  kept for the check either side of every other label so the segments never
  move. Carbon draws its high-contrast content switcher: a foreground
  outline, hairline dividers, and the selection filled in the foreground
  under the surface's colour, the dividers beside it swallowed, rounded 4
  where its buttons are square, with regular labels. On a track each
  segment's tap target runs the control's full height, its wash and the
  knob drawn the inset in from the edge; a dark track rings its knob, a step
  lighter than the surface, where a shadow does not read. Disabled, a knob
  rests flat. A `DiffView`'s locale and unchanged toggles are drawn as lone
  segments of the `Segmented` beside them, in each theme's look.
- A `ChartCard`'s `trailing` widget goes under the title, above the chart,
  when beside it the title would keep less than `ChartCard.minTitleWidth`,
  200, or its one-line width where that is less. A control as wide as a
  four-option `Segmented`, on a card in a column of two, left the title a
  sliver at the header's start: the title broke word by word and a one-line
  subtitle ran to five lines. Under the title it starts at the title's
  edge, and one wider than the card is laid out at the card's width, where
  a `Segmented` shortens its widest labels. With room it stays beside the
  title, now 12 from it where nothing kept them apart. It stays in the
  header while the card is `loading` or `isEmpty`, which replace the chart
  alone, so a control that picks what the chart shows can move off a
  selection that has no data. The catalog's Primitives / Chart card page
  shows the card in a column of two, at the page's width and at a phone's.

- The five themes drawn after a design system were checked against its
  published tokens on 18 November 2026, and their values moved where the two
  differed. Each theme's file now names the version it was checked against
  and the contrast rules of the kit that take it away from that system. A
  value the kit's contrast, hue or ordering rules refuse is the nearest one
  they accept, and the file says so beside it.
- Material sets its titles and labels at weight 500, Material 3's Medium:
  `heading` and `strong` were 600. That is the page title, a heading, a
  section label, a table's header, a tab, the selected sidebar item,
  `bodyStrong`, `micro`, `button`, and the title and label styles of the
  Material text theme. A filled button lightens under the pointer by its
  content's state layer, 8% and 10% pressed, as M3's does: `primaryHover`
  #735EAB and `primaryActive` #7662AD, the danger pair #B93730 and #BB3C35,
  and in dark mode a pressed #C1ACF1, 10% where it was 12%. It darkened to
  `primaryStrong`, #4F378B. The light surfaces are current roles: cards and
  inputs are `surface`, #FEF8FF, one step from M3's #FEF7FF so that a
  brand's selected table row keeps its hue (was #FFFBFE), and the wells and
  a table's header `surfaceContainerLow`, #F7F2FA (was #FEF7FF). A sidebar
  item under the pointer is on-surface at just under 6%, #E6E1EA: as far
  toward M3's 8% as leaves it no stronger than the selection (was 5%). A
  field's icons are 20 (were 16), the largest the kit's fields hold of M3's
  24, and the outline of an unchecked checkbox or radio is 2 wide (was
  1.5).
- shadcn draws Tailwind's `shadow-sm`, `shadow-md` and `shadow-lg` in light
  mode, under the selected segment, a menu or popover, and a dialog; it drew
  the kit's own softer shadows. Dark mode keeps the kit's dark set. Its
  corners follow `--radius` at 0.625rem: a card, `radiusLarge`, is 14 (was
  12), a dialog 10 (was 12), a small button 8 as the others are (was 6), the
  segmented track 10 around a knob of 7 (were 8 and 5), and a sidebar item 8
  (was 6). The sidebar is 256 wide over 32px items and folds to a 48px rail
  (were 240, 36 and 64). In dark mode it is `--sidebar`, #18181B, a step
  above the page, where it was the page's #09090B. A button pads 12, 16 and
  24 at its three sizes, and 10, 12 and 16 on the side of a leading icon
  (was 12, 14 and 16 either side). Dark `primary` is #E4E4E7 (was #FAFAFA)
  and dark `border` #2F2F32 (was #27272A).
- Ant's page is `colorBgLayout`, #F5F5F5, and its wells and table header
  #FAFAFA; the two were the other way round. On the darker page five of the
  light chart colours and `warningText`, now #A26100, deepen by a step or
  two to keep their 3:1 and 4.5:1. The rule under a row of tabs is
  `colorBorderSecondary`, #F0F0F0 and in dark mode #303030 (were #D9D9D9 and
  #424242). The dark selection tint, `primarySubtle`, is #15325B, the dark
  algorithm's `colorPrimaryBg` (was #112545). `elevation.sm`, under the
  selected segment, takes the alphas of Ant 6.4.4: 5%, 3% and 3% (were 3%,
  2% and 2%). The focus ring is 3 wide, 1 from the control (was 2 and 2). In
  the sider a group's title is white at 65%, #A6ADB4 (was 55%), and an
  item's icon 14 (was 16).
- Fluent takes Fluent 2's neutral greys where it had the warm ones of
  Fluent UI v8: the page #FAFAFA, the wells #F5F5F5, `border` #D1D1D1,
  `borderSubtle` #E0E0E0, `foregroundSubtle` #707070 and `foregroundFaint`
  #BDBDBD, and in dark mode `border` #666666 and `borderSubtle` #525252. An
  input, a secondary button and a divider are framed a step stronger for
  it. The icon in a button, a menu item or a tab, `iconSizes.md`, is 20
  (was 16), and a field's icon 20, 6 from its text (were 16 and 8). A tab's
  indicator and the segmented control's pill are 3 thick (were 2), the
  outline of an unchecked checkbox or radio 1 wide (was 1.5), and a card's
  corner, `radiusLarge`, 4 (was 8). A primary button hovers and presses to
  the brand ramp, #115EA3 and #0C3B5E. The warning is Fluent 2's orange
  where it was v8's yellow: #F7820C under `warningText` #AA5908 (were
  #FFB900 and #8A5300), each 8° of hue from Fluent's own #F7630C and
  #BC4B09, which stand too near the danger for a changed line to be told
  from a removed one. In dark mode `success` is #54B054, `warning` and
  `warningText` #FAB16B and `danger` #DC626D (were #6BB700, #FCE100, #D9B400
  and #F1707B).
- Carbon's field labels, section labels and sidebar items are
  `$text-secondary`, #525252 (was #393939), and its helper text, captions
  and placeholders `$text-helper`, #6F6F6F (was #525252). A field's text
  starts 16 from its edge (was 12). Dark `border` is #525252, the present
  `$border-subtle-01` (was #393939). The scrim behind a modal in light mode
  is `$overlay`, black at 60% (was 45%). A danger button hovers and presses
  to `$button-danger-hover` and `-active`, #B81921 and #750E13. A selected
  table row is `$layer-selected-01` with 5% of the primary in it, #D5D9E2
  and in dark mode #373B42; it was the primary at 10% in the surface. Code
  is set in IBM Plex Mono where the app bundles the family.
- A popover menu's rows keep clear of its rounded corners under a theme
  with a large menu radius: the gap from the surface's edge to a row's
  highlight is `radiusMenu` less `radiusSmall`, so the two corners are
  concentric, and never under 4. It was 4 whatever the radii, so a theme
  with a menu radius of 22 and rows rounded to 14 had its first and last
  rows, and a `Menu`'s `header`, crowd the corners. The rows of a `Menu`,
  a `Listbox` (and so a `Select`'s, a multi-select's, a filter's and a
  mention's list), a column chooser and a date range's presets take the
  gap, and what sits beside them grows with it: a `Menu`'s header, group
  labels, search box and "nothing matches" line, a listbox's footer, a
  column chooser's header and tools, a notification inbox's "View all".
  The text of a listbox's options stays level with its trigger's. A filter
  box, and a reference picker's search box, keep 6 from the edge, or the
  menu radius less the field's where that is more. Every shipped theme
  keeps 4.

  `PopoverMenuSurface.rowInset(context)` is that gap, for an app's own
  rows on the surface, and `PopoverMenuSurface.insetFor(context, radius)`
  the gap for a box of another corner. `Listbox(padding:)` is null by
  default, for `rowInset` on every side.
- The button of a `DateRangePicker` writes the year of a span that is not within
  the current one: "Jan 1, 2025 – Dec 31, 2025". It gave the month and day
  alone, so all of 2025, all of 2026 and the three years from 2024 read the
  same, "Jan 1 – Dec 31". A span within this year keeps the short form. "This
  year" is that of the picker's `today`, or the clock's: a test that looks for
  the short text should give a `today`. A span with its years needs a picker
  about 275px wide in English at the normal text size, 345px in Portuguese,
  where the short form needed about 190px, and up to 45px and 65px more in the
  other themes: in January, "Last month" and "Last 30 days" are such spans, so
  widen a narrower picker.
- With no `formatY`, the value axis of a `LineChart` or a `BarChart` never
  writes the same label twice. Over values that move little it did: 12K, 12.1K,
  12.1K, 12.2K, 12.2K for a count going from 12,010 to 12,180. It now adds as
  many digits as tell the ticks apart, 12K, 12.05K, 12.1K, 12.15K, 12.2K, in
  every language. An axis whose labels already differed keeps them. A `formatY`
  is used as given, so one that rounds, such as `AdminFormats.money(compact:
  true)`, can still repeat a label.
- A series of a `LineChart` with a single reading shows it as a dot, without
  `showDots`. The chart drew nothing for it, as if there were no data. A
  `Sparkline` of one value with `showDot: false` draws one too.
- A stack of toasts taller than the window shows no scrollbar. It still scrolls
  with the wheel over a toast.
- A dark brand colour is lifted in dark mode, by `branded(seed)` and by the
  `accent` of an `AdminAppearance`. It gets lighter, its hue kept, until a
  primary button stands off the page, the cards, the menus, the dialogs and the
  sheets by the contrast the theme's own primary has there, 2.5:1 at most. With
  `Color(0xFF111827)` a primary button in Iris dark was a white label on the
  page, its fill lost in it, and a selected table row all but merged with its
  card. The button is now a slate blue, `#435E99`, and the row a tint of it.
  Black and near-black colours become a grey, with a hint of their tint. Dark
  brands that are not near black move slightly: in Iris dark `#1D4ED8` becomes
  `#1E51E1`. The dark sidebar, top bar and toasts some themes draw on a light
  page follow the same rule. Nothing is to be done.
- A primary button in a dark brand no longer sinks into its card under the
  pointer in dark mode. Hovered, then pressed, it takes small steps lighter, or
  darker where its label would not read on the lighter ones. It went darker by
  larger steps: with `Color(0xFF14532D)` or `Color(0xFF00704A)` in Iris dark,
  the pressed button was as dark as the card it lay on. Where the button gets
  lighter, a checked checkbox, a picked day and the other controls filled with
  the accent take as small a step when hovered, lighter too where what is drawn
  on them still reads. After `branded(seed)`, a `copyWith(primary: …)` keeps the
  hovered and pressed fills of the seed: call `branded` again to change the
  colour.
- Dark palettes are as they were for translucent brands, brands that stand off
  the page at rest and pressed, and the `adminAccents`. Of these Violet alone
  moves, by a hair, in the dark toasts that light Material and light Carbon
  draw.
- A pale brand colour is made darker in light mode, by `branded(seed)` and by
  the `accent` of an `AdminAppearance`. With `Color(0xFFFEF9C3)`, a cream, or
  `Color(0xFFF5F5F5)`, a primary button was a label with next to no button
  around it, and the loading line over a table, a spinner or the edge of a
  selected option could hardly be seen. The brand now gets darker, its hue kept,
  until it looks as unlike the page, the cards, the menus, the dialogs and the
  sheets as a light grey does. In Iris light the cream becomes a light yellow,
  `#FDF175`, `Color(0xFFE0F2FE)` a light blue, `#9BD5FC`, and white a grey,
  `#C6C6C6`. What follows the brand moves with it: links, checked controls,
  selected rows and the selected item of the sidebar. The hue counts, so the
  light colours that are plain to see on all of these are kept, such as
  `Color(0xFFFFE600)` and `Color(0xFF00FFFF)`. So are translucent brands and the
  `adminAccents`. Brands that are light but not very pale move less, and most in
  Material, whose page and dialogs are tinted: `Color(0xFFC7D2FE)` becomes
  `#BDCAFE` in Iris light and `#ABBCFE` in Material light. The light toasts that
  dark Material and dark Carbon draw follow the same rule. Nothing is to be
  done.
- In light mode, a selected table row, card or list row, and the selected item
  of a sidebar that tints it with the brand, are lighter under a brand such as a
  yellow, a lime, a cyan or a bright green. They were made stronger until they
  had the contrast of a hovered row, which such a colour hardly gains on white,
  so a selected row came near the primary button, or was filled like it. They
  now stop at a clear tint. With `Color(0xFFFFE600)` in Iris light a selected
  row goes from `#FFEF5B` to `#FFF9BE`, and the sidebar's item from `#FFF062` to
  `#FFF8BC`. The rows of most other brands, of the `adminAccents` and of the
  themes themselves are as they were, and so is dark mode. Nothing is to be
  done.
- A mouse click lights no focus ring, as in a browser. One showed wherever a
  click brought the focus: on Cancel in a dialog that a click opened, on a
  button with `autofocus` in a `Modal` or a `SideSheet`, on the button of a menu
  closed by a click, and on a `ZoomView`, the divider of a `SplitView` or a crop
  under the mouse. The next key shows it there, a modifier key alone aside. A
  ring that a key lit stays while the focus does: after Tab to Delete and a
  click on Refresh, Enter still runs Delete, and Delete keeps its ring. A field
  that a click on Save or on an entry of a `ValidationSummary` leads to still
  shows its ring, and so does the row or the card the user comes back to, both
  until the focus moves on. A text field, a `Select` and a date field keep their
  focused edge after a click, and a finger still hides every ring until a key.
  An app that wants the ring after a click too, but on a table's cell, sets
  `FocusManager.instance.highlightStrategy` to
  `FocusHighlightStrategy.alwaysTraditional`.
- After a click on a cell of a `CollectionTable` or a `SliverCollectionTable`,
  the next key shows the ring of that cell, whatever the key does. Only a key
  the table uses did, such as an arrow.
- A row or a card whose tap opens no page, such as one that only marks it, has
  no ring after a click. It got one later, as a dialog that a click closed gave
  the focus back.
- An item of a collapsed `Sidebar` or of its `SidebarActions` shows its focus
  ring as the keyboard reaches it. The rail opens over the page then, and the
  item had no ring in it.

## 0.1.0

The first release. [README.md](README.md) describes the kit: the app frame,
collections and data tables, forms and field bodies, overlays, media and
asset pickers, comments and mentions, version history, charts and sign-in
screens, themed from one set of design tokens in six themes with a light and
a dark mode each. [`api.txt`](api.txt) lists its public surface and
[`looks.txt`](looks.txt) every theme's resolved tokens.
