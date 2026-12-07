import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../../preview_shell.dart';
import '../../demo_kit.dart';

/// Pickers that make a value of what is typed into them: a select adds a
/// client by its name, a multi-select adds several, and a reference field
/// invites a person by an email address. Each made value comes after a short
/// latency, as from a server.
class CreateFromTextDemo extends StatefulWidget {
  @Preview(name: 'Creates from typed text', wrapper: adminUiPreview)
  const CreateFromTextDemo({super.key});

  @override
  State<CreateFromTextDemo> createState() => _CreateFromTextDemoState();
}

class _Person {
  final String id;
  final String name;
  final String email;
  const _Person(this.id, this.name, this.email);
}

const _latency = Duration(milliseconds: 600);

class _CreateFromTextDemoState extends State<CreateFromTextDemo> {
  final _scope = LocalScope();
  late final _client = _scope.text('client');
  late final _clients = _scope.list('clients');
  late final _manager = _scope.textOrNull('manager');

  final _options = [
    const SelectOption(value: 'acme', label: 'Acme Labs'),
    const SelectOption(value: 'globex', label: 'Globex'),
    const SelectOption(value: 'initech', label: 'Initech'),
  ];

  final _people = [
    const _Person('p-1', 'Ada Moreau', 'ada@example.com'),
    const _Person('p-2', 'Ravi Shah', 'ravi@example.com'),
    const _Person('p-3', 'Lena Fritz', 'lena@example.com'),
  ];

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  Future<SelectOption<String>> _addClient(String name) async {
    await Future<void>.delayed(_latency);
    final option = SelectOption(value: 'c-${_options.length}', label: name);
    setState(() => _options.add(option));
    return option;
  }

  Future<_Person> _invite(String email) async {
    await Future<void>.delayed(_latency);
    final person = _Person('p-${_people.length + 1}', email, email);
    _people.add(person);
    return person;
  }

  Future<ReferencePage<_Person>> _search(String query, {String? cursor}) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final q = query.toLowerCase();
    return ReferencePage([
      for (final p in _people)
        if (p.name.toLowerCase().contains(q) ||
            p.email.toLowerCase().contains(q))
          p,
    ]);
  }

  Future<List<_Person>> _resolve(Iterable<String> ids) async => [
    for (final p in _people)
      if (ids.contains(p.id)) p,
  ];

  static bool _isEmail(String text) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text);

  @override
  Widget build(BuildContext context) {
    return DemoPage(
      maxWidth: 520,
      children: [
        const DemoSection('A select adds a client by its name'),
        SelectField(
          _client,
          label: 'Client',
          options: _options,
          onCreate: _addClient,
        ),
        const Gap(AdminSpacing.xl),
        const DemoSection('A multi-select adds several'),
        MultiSelectField(
          _clients,
          label: 'Clients',
          options: _options,
          onCreate: _addClient,
        ),
        const Gap(AdminSpacing.xl),
        const DemoSection('A reference invites a person by an email address'),
        SingleReferenceField<_Person, String>(
          _manager,
          label: 'Manager',
          addLabel: 'Choose a manager',
          idOf: (p) => p.id,
          resolve: _resolve,
          search: _search,
          tile: (context, p) => ReferenceTileCard(
            title: p.name,
            subtitle: p.name == p.email ? 'Invited' : p.email,
          ),
          onCreate: _invite,
          canCreate: _isEmail,
          createLabel: (email) => 'Invite “$email”',
        ),
      ],
    );
  }
}
