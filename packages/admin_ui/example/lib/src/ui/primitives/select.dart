import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../preview_shell.dart';
import '../demo_kit.dart';

const _countries = [
  SelectOption(value: 'be', label: 'Belgium', description: 'Europe · EUR'),
  SelectOption(value: 'fr', label: 'France', description: 'Europe · EUR'),
  SelectOption(value: 'de', label: 'Germany', description: 'Europe · EUR'),
  SelectOption(value: 'jp', label: 'Japan', description: 'Asia · JPY'),
  SelectOption(
    value: 'us',
    label: 'United States',
    description: 'Americas · USD',
  ),
  SelectOption(value: 'br', label: 'Brazil', description: 'Americas · BRL'),
  SelectOption(value: 'za', label: 'South Africa', description: 'Africa · ZAR'),
  SelectOption(value: 'au', label: 'Australia', description: 'Oceania · AUD'),
];

/// Where a link leads, by kind: the option with no kind first, under no
/// heading.
const _destinations = [
  SelectOption(value: 'none', label: 'No link', icon: Icons.link_off_rounded),
  SelectOption(
    value: 'dashboard',
    label: 'Dashboard',
    icon: Icons.dashboard_outlined,
    group: 'Pages',
  ),
  SelectOption(
    value: 'orders',
    label: 'Orders',
    icon: Icons.receipt_long_outlined,
    group: 'Pages',
  ),
  SelectOption(
    value: 'customers',
    label: 'Customers',
    icon: Icons.people_outline_rounded,
    group: 'Pages',
  ),
  SelectOption(
    value: 'settings',
    label: 'Settings',
    icon: Icons.settings_outlined,
    group: 'Pages',
  ),
  SelectOption(
    value: 'invoice',
    label: 'An invoice',
    icon: Icons.description_outlined,
    group: 'Documents',
  ),
  SelectOption(
    value: 'price-list',
    label: 'A price list',
    icon: Icons.sell_outlined,
    group: 'Documents',
  ),
  SelectOption(
    value: 'web',
    label: 'A web page',
    description: 'Any https:// address',
    icon: Icons.public_rounded,
    group: 'Elsewhere',
  ),
  SelectOption(
    value: 'email',
    label: 'An email address',
    icon: Icons.alternate_email_rounded,
    group: 'Elsewhere',
  ),
];

String _countryName(String code) =>
    _countries.firstWhere((o) => o.value == code).label;

/// A server stand-in: matches after a short latency.
Future<List<SelectOption<String>>> _fetch(String query) async {
  await Future<void>.delayed(const Duration(milliseconds: 400));
  final q = query.toLowerCase();
  return _countries.where((o) => o.label.toLowerCase().contains(q)).toList();
}

class SelectSearchDemo extends StatelessWidget {
  @Preview(name: 'Select / filter and search', wrapper: adminUiPreview)
  const SelectSearchDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      maxWidth: 420,
      children: [
        const DemoSection('A filter box in the list'),
        LiveValue<String?>(
          initial: 'be',
          builder: (v, set) => Select<String>(
            value: v,
            onChanged: set,
            options: _countries,
            searchable: true,
            hint: 'Pick a country',
          ),
        ),
        const Gap(AdminSpacing.xl),

        const DemoSection('Clearable, with no value yet'),
        LiveValue<String?>(
          initial: null,
          builder: (v, set) => Select<String?>(
            value: v,
            onChanged: set,
            options: _countries,
            searchable: true,
            clearable: true,
            hint: 'Any country',
          ),
        ),
        const Gap(AdminSpacing.xl),

        const DemoSection('Searched on a server — labelFor names the value'),
        LiveValue<String?>(
          initial: 'jp',
          builder: (v, set) => Select<String>(
            value: v,
            onChanged: set,
            hint: 'Pick a country',
            onSearch: _fetch,
            labelFor: _countryName,
          ),
        ),
        const Gap(AdminSpacing.xl),

        const DemoSection('A search that fails once, then retries'),
        const _FlakySearch(),
        const Gap(AdminSpacing.xl),

        const DemoSection('Narrow and small · wide'),
        Row(
          children: [
            LiveValue<String?>(
              initial: 'fr',
              builder: (v, set) => Select<String>(
                value: v,
                onChanged: set,
                options: _countries,
                width: 150,
                size: ControlSize.small,
              ),
            ),
            const Gap(AdminSpacing.md),
            Expanded(
              child: LiveValue<String?>(
                initial: 'us',
                builder: (v, set) => Select<String>(
                  value: v,
                  onChanged: set,
                  options: _countries,
                ),
              ),
            ),
          ],
        ),
        const Gap(AdminSpacing.xl),

        const DemoSection('Read-only (no onChanged) · disabled'),
        const Select<String>(value: 'jp', options: _countries),
        const Gap(AdminSpacing.md),
        Select<String>(
          value: 'jp',
          onChanged: (_) {},
          options: _countries,
          enabled: false,
        ),
        const Gap(AdminSpacing.xl),

        const DemoSection('In a labelled field with an error'),
        LabeledField(
          label: 'Country',
          required: true,
          errorText: 'Pick the country the invoice is sent to.',
          child: LiveValue<String?>(
            initial: null,
            builder: (v, set) => Select<String>(
              value: v,
              onChanged: set,
              options: _countries,
              hint: 'Pick a country',
            ),
          ),
        ),
      ],
    );
  }
}

/// Fails its first search, so the error row and its retry show.
class const _FlakySearch() extends StatefulWidget {
  @override
  State<_FlakySearch> createState() => _FlakySearchState();
}

class _FlakySearchState extends State<_FlakySearch> {
  String? _value;
  var _calls = 0;

  Future<List<SelectOption<String>>> _search(String query) async {
    if (_calls++ == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      throw StateError('The country service did not answer.');
    }
    return _fetch(query);
  }

  @override
  Widget build(BuildContext context) {
    return Select<String>(
      value: _value,
      onChanged: (v) => setState(() => _value = v),
      hint: 'Search countries…',
      onSearch: _search,
      labelFor: _countryName,
    );
  }
}

/// The list open on a value: every option listed, the value highlighted and
/// checked, the list as wide as the button. Below it, a search's three
/// other answers: still running, nothing found, and failed.
class SelectSearchStatesDemo extends StatelessWidget {
  @Preview(name: 'Select / a search’s answers', wrapper: adminUiPreview)
  const SelectSearchStatesDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      maxWidth: 420,
      children: [
        const DemoSection('Opened with a value'),
        PinnedOpen(
          makeRoom: true,
          child: LiveValue<String?>(
            initial: 'jp',
            builder: (v, set) => Select<String>(
              value: v,
              onChanged: set,
              options: _countries,
              searchable: true,
            ),
          ),
        ),
        const Gap(AdminSpacing.xl),
        const DemoSection('A search still running'),
        _OpenSearch(search: (_) => Completer<_Results>().future),
        const Gap(AdminSpacing.xl),
        const DemoSection('A search that finds nothing'),
        _OpenSearch(search: (_) async => const []),
        const Gap(AdminSpacing.xl),
        const DemoSection('A search that fails — the error and a retry'),
        _OpenSearch(
          search: (_) async => throw StateError('No answer from the server.'),
        ),
      ],
    );
  }
}

typedef _Results = List<SelectOption<String>>;

/// A searched select pinned open on [search]'s answer to the empty query,
/// with room below for the list.
class const _OpenSearch({
  required final Future<_Results> Function(String query) search,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return PinnedOpen(
      makeRoom: true,
      child: Select<String>(
        onChanged: (_) {},
        hint: 'Search countries…',
        onSearch: search,
        labelFor: _countryName,
      ),
    );
  }
}

/// Options listed under group headings, two lists pinned open side by side:
/// from the top with no value, and centred on a value in the last group.
class SelectGroupedDemo extends StatelessWidget {
  @Preview(name: 'Select / grouped', wrapper: adminUiPreview)
  const SelectGroupedDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return const DemoPage(
      maxWidth: 680,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _Grouped(title: 'Under group headings', initial: null),
            ),
            Gap(AdminSpacing.xl),
            Expanded(
              child: _Grouped(title: 'Opened on a value', initial: 'web'),
            ),
          ],
        ),
      ],
    );
  }
}

class const _Grouped({
  required final String title,
  required final String? initial,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DemoSection(title),
        PinnedOpen(
          makeRoom: true,
          child: LiveValue<String?>(
            initial: initial,
            builder: (v, set) => Select<String>(
              value: v,
              onChanged: set,
              options: _destinations,
              hint: 'Where the link leads',
            ),
          ),
        ),
      ],
    );
  }
}

const _delivery = [
  SelectOption(
    value: 'post',
    label: 'Post',
    description: 'Three to five days',
    icon: Icons.local_post_office_outlined,
  ),
  SelectOption(
    value: 'courier',
    label: 'Courier',
    description: 'The next working day',
    icon: Icons.local_shipping_outlined,
  ),
  SelectOption(
    value: 'pickup',
    label: 'Pick-up point',
    description: 'Not for orders over 20 kg',
    icon: Icons.storefront_outlined,
    enabled: false,
  ),
];

/// Options that can't be picked, each saying why, in the three appearances:
/// the arrow keys pass over them.
class SelectDisabledOptionsDemo extends StatelessWidget {
  @Preview(name: 'Select / disabled options', wrapper: adminUiPreview)
  const SelectDisabledOptionsDemo({super.key});

  Widget _select(SelectAppearance appearance) => LiveValue<String?>(
    initial: 'post',
    builder: (v, set) => Select<String>(
      value: v,
      onChanged: set,
      options: _delivery,
      appearance: appearance,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      maxWidth: 420,
      children: [
        const DemoSection('In the list'),
        PinnedOpen(makeRoom: true, child: _select(SelectAppearance.dropdown)),
        const Gap(AdminSpacing.xl),
        const DemoSection('Pills'),
        _select(SelectAppearance.segmented),
        const Gap(AdminSpacing.xl),
        const DemoSection('Radios'),
        _select(SelectAppearance.radio),
      ],
    );
  }
}

/// A narrow select at the foot of the viewport: its list opens above it, at
/// the minimum width, kept on screen.
class SelectFlipDemo extends StatelessWidget {
  @Preview(name: 'Select / flips near the bottom', wrapper: adminUiPreview)
  const SelectFlipDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Align(
        alignment: AlignmentDirectional.bottomStart,
        child: Padding(
          padding: const EdgeInsets.all(AdminSpacing.xxl),
          child: PinnedOpen(
            child: LiveValue<String?>(
              initial: 'za',
              builder: (v, set) => Select<String>(
                value: v,
                onChanged: set,
                options: _countries,
                width: 160,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _clients = [
  SelectOption(value: 'acme', label: 'Acme Labs'),
  SelectOption(value: 'globex', label: 'Globex'),
  SelectOption(value: 'initech', label: 'Initech'),
];

/// Typed text that names no option made a value: a client added by its
/// name, a person invited by an email address, and the list's offer as it
/// stands once "Acme" is typed.
class SelectCreateDemo extends StatelessWidget {
  @Preview(name: 'Select / creates from typed text', wrapper: adminUiPreview)
  const SelectCreateDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return const DemoPage(
      maxWidth: 420,
      children: [
        DemoSection('Adds a client by its name'),
        _Creating(hint: 'Client'),
        Gap(AdminSpacing.xl),

        DemoSection('Invites a person by an email address'),
        _Creating(hint: 'Manager', invite: true),
        Gap(AdminSpacing.xl),

        DemoSection('"Acme" typed: the match, then the offer'),
        PinnedOpen(
          makeRoom: true,
          child: _Typed('Acme', child: _Creating(hint: 'Client')),
        ),
      ],
    );
  }
}

/// A select over [_clients] whose typed text makes a new one, after a short
/// latency; with [invite], only an email address does.
class const _Creating({required final String hint, final bool invite = false})
    extends StatefulWidget {
  @override
  State<_Creating> createState() => _CreatingState();
}

class _CreatingState extends State<_Creating> {
  final _options = [..._clients];
  String? _value;

  Future<SelectOption<String>> _create(String text) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final option = SelectOption(value: 'new-${_options.length}', label: text);
    setState(() => _options.add(option));
    return option;
  }

  @override
  Widget build(BuildContext context) {
    return Select<String>(
      value: _value,
      onChanged: (v) => setState(() => _value = v),
      options: _options,
      hint: widget.hint,
      onCreate: _create,
      canCreate: widget.invite
          ? (text) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)
          : null,
      createLabel: widget.invite ? (text) => 'Invite “$text”' : null,
    );
  }
}

/// Types [text] into the filter box of the list a [PinnedOpen] around it
/// opens, as a user would, once that list is built.
class const _Typed(final String text, {required final Widget child})
    extends StatefulWidget {
  @override
  State<_Typed> createState() => _TypedState();
}

class _TypedState extends State<_Typed> {
  @override
  void initState() {
    super.initState();
    // The list opens a frame after this one and builds the frame after.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => WidgetsBinding.instance.addPostFrameCallback((_) => _type()),
    );
  }

  void _type() {
    if (!mounted) return;
    EditableTextState? box;
    void visit(Element element) {
      if (box != null) return;
      if (element case StatefulElement(:final EditableTextState state)
          when element.findAncestorWidgetOfExactType<ListboxMenu>() != null) {
        box = state;
        return;
      }
      element.visitChildElements(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildElements(visit);
    box?.userUpdateTextEditingValue(
      TextEditingValue(
        text: widget.text,
        selection: TextSelection.collapsed(offset: widget.text.length),
      ),
      SelectionChangedCause.keyboard,
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
