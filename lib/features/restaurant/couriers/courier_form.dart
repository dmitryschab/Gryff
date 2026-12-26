import 'package:flutter/services.dart';

import '../../../core/brand.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/store.dart';
import '../../../ui/kit.dart';
import '../widgets/note_box.dart';
import '../widgets/outside_sheet.dart';

Future<void> showCourierForm(BuildContext context) => showGSheet<void>(
  context,
  title: context.tr('Add to your team', 'Ins Team aufnehmen'),
  builder: (_) => const _CourierForm(),
);

Future<void> showCourier(BuildContext context, Courier courier) => showGSheet<void>(
  context,
  title: courier.name,
  builder: (_) => _CourierForm(courier: courier),
);

/// Adds somebody to the own team or changes them. A new person gets a code to
/// sign in with.
class _CourierForm extends StatefulWidget {
  const _CourierForm({this.courier});

  final Courier? courier;

  @override
  State<_CourierForm> createState() => _CourierFormState();
}

class _CourierFormState extends State<_CourierForm> {
  late final _name = TextEditingController(text: widget.courier?.name);
  late final _phone = TextEditingController(text: widget.courier?.phone);
  late Vehicle _vehicle = widget.courier?.vehicle ?? Vehicle.ebike;
  bool _checked = false;
  Courier? _added;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool get _nameOk => _name.text.trim().isNotEmpty;
  bool get _phoneOk => _phone.text.replaceAll(RegExp(r'\D'), '').length >= 9;

  void _save() {
    setState(() => _checked = true);
    if (!_nameOk || !_phoneOk) return;
    final store = GryffScope.read(context);
    final name = _name.text.trim(), phone = _phone.text.trim();
    final courier = widget.courier;
    if (courier == null) {
      FocusScope.of(context).unfocus();
      final added = store.addToTeam(store.operatorRestaurantId, name: name, vehicle: _vehicle, phone: phone);
      setState(() => _added = added);
      return;
    }
    store.update(() {
      courier
        ..name = name
        ..phone = phone
        ..vehicle = _vehicle;
    });
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final added = _added;
    if (added != null) return _Invite(added);
    final courier = widget.courier;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GField(
          label: context.tr('First name', 'Vorname'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          error: _checked && !_nameOk ? context.tr('Enter a first name.', 'Gib einen Vornamen ein.') : null,
        ),
        const SizedBox(height: 16),
        Text(context.tr('Vehicle', 'Fahrzeug'), style: GText.smallStrong),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final v in Vehicle.values)
              GChip(
                v.label(context),
                icon: vehicleIcon(v.name),
                selected: v == _vehicle,
                onTap: () => setState(() => _vehicle = v),
              ),
          ],
        ),
        const SizedBox(height: 16),
        GField(
          label: context.tr('Mobile number', 'Handynummer'),
          hint: '+41 79 123 45 67',
          controller: _phone,
          keyboardType: TextInputType.phone,
          onChanged: (_) => setState(() {}),
          error: _checked && !_phoneOk
              ? context.tr('Enter the whole number.', 'Gib die ganze Nummer ein.')
              : null,
        ),
        const SizedBox(height: 24),
        GButton(
          courier == null
              ? context.tr('Add and invite', 'Aufnehmen und einladen')
              : context.tr('Save', 'Speichern'),
          onPressed: _save,
        ),
        if (courier != null) ..._more(context, courier),
      ],
    );
  }

  List<Widget> _more(BuildContext context, Courier courier) => [
    const SizedBox(height: 8),
    GButton(
      context.tr('Call ${courier.name}', '${courier.name} anrufen'),
      kind: GButtonKind.soft,
      icon: Icons.call_rounded,
      onPressed: () => showCall(context, name: courier.name, phone: courier.phone),
    ),
    const SizedBox(height: 8),
    if (courier.orderId == null)
      GButton(
        context.tr('Remove from the team', 'Aus dem Team entfernen'),
        kind: GButtonKind.danger,
        onPressed: () => _remove(context, courier),
      )
    else
      NoteBox(
        context.tr(
          '${courier.name} has a delivery right now. You can remove ${courier.name} once it is done.',
          '${courier.name} hat gerade eine Lieferung. Danach kannst du ${courier.name} entfernen.',
        ),
      ),
  ];

  Future<void> _remove(BuildContext context, Courier courier) async {
    final store = GryffScope.read(context);
    final navigator = Navigator.of(context);
    final sure = await showGDialog(
      context,
      title: context.tr('Remove ${courier.name}?', '${courier.name} entfernen?'),
      message: context.tr(
        '${courier.name} loses access to the orders of your restaurant.',
        '${courier.name} sieht die Bestellungen deines Restaurants dann nicht mehr.',
      ),
      confirmLabel: context.tr('Remove', 'Entfernen'),
      danger: true,
    );
    if (!sure) return;
    store.removeFromTeam(courier);
    navigator.pop();
  }
}

/// The code a new courier signs in with.
class _Invite extends StatelessWidget {
  const _Invite(this.courier);

  final Courier courier;

  String get _code {
    final n = courier.id.codeUnits.fold<int>(courier.name.length, (a, b) => (a * 131 + b) % 900000) + 100000;
    return '${n ~/ 1000} ${'${n % 1000}'.padLeft(3, '0')}';
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        context.tr(
          '${courier.name} is on your team. This code opens the courier side of ${Brand.name}:',
          '${courier.name} ist im Team. Mit diesem Code öffnet sich die Kurierseite von ${Brand.name}:',
        ),
        style: GText.body,
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(color: courier.color, borderRadius: GRadius.cardAll),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(_code, style: GText.bigNumber.onPlate),
        ),
      ),
      const SizedBox(height: 16),
      GButton(
        context.tr('Send by text message', 'Per SMS senden'),
        icon: Icons.sms_outlined,
        onPressed: () => showOutside(
          context,
          title: context.tr('Send the code', 'Code senden'),
          icon: Icons.sms_outlined,
          value: courier.phone,
          message: context.tr(
            'In the finished app your messages open here with the code, ready to send.',
            'In der fertigen App öffnet sich hier deine Nachrichten-App mit dem Code.',
          ),
        ),
      ),
      const SizedBox(height: 8),
      GButton(
        context.tr('Copy code', 'Code kopieren'),
        kind: GButtonKind.soft,
        icon: Icons.copy_rounded,
        onPressed: () {
          Clipboard.setData(ClipboardData(text: _code));
          GToast.show(
            context,
            context.tr('Code copied', 'Code kopiert'),
            icon: Icons.check_rounded,
            bottom: 24,
          );
        },
      ),
    ],
  );
}
