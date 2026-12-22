import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'fields.dart';
import 'widgets.dart';

/// Satu kolom isian. [check] mengembalikan penjelasan bila isinya belum benar.
typedef Field = ({
  String label,
  String value,
  FieldKind kind,
  String? Function(String text)? check,
});

/// Lembar isian kecil. Hasilnya null bila dibatalkan.
Future<List<String>?> showEditSheet(
  BuildContext context, {
  required String title,
  required List<Field> fields,
  String? Function(List<String> values)? summary,
  ({String label, VoidCallback action})? deletion,
}) => showModalBottomSheet<List<String>>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  // Sentuhan tidak sengaja di luar lembar tidak membuang yang sudah diketik.
  isDismissible: false,
  enableDrag: false,
  builder: (context) => _EditSheet(
    title: title,
    fields: fields,
    summary: summary,
    deletion: deletion,
  ),
);

class _EditSheet extends StatefulWidget {
  const _EditSheet({
    required this.title,
    required this.fields,
    this.summary,
    this.deletion,
  });

  final String title;
  final List<Field> fields;
  final String? Function(List<String> values)? summary;
  final ({String label, VoidCallback action})? deletion;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  final _form = GlobalKey<FormState>();
  late final _inputs = [
    for (final field in widget.fields) TextEditingController(text: field.value),
  ];

  List<String> get _values => [for (final input in _inputs) input.text.trim()];

  @override
  void dispose() {
    for (final input in _inputs) {
      input.dispose();
    }
    super.dispose();
  }

  void _finish() {
    if (_form.currentState!.validate()) Navigator.pop(context, _values);
  }

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      onChanged: () => setState(() {}),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          24,
          20,
          20 +
              MediaQuery.viewInsetsOf(context).bottom +
              MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(widget.title, style: text.titleLarge),
            ),
            for (final (i, field) in widget.fields.indexed) ...[
              const SizedBox(height: 26),
              InputField(
                label: field.label,
                controller: _inputs[i],
                kind: field.kind,
                check: field.check,
                autofocus: i == 0,
                last: i == _inputs.length - 1,
                onDone: i == _inputs.length - 1 ? _finish : null,
              ),
            ],
            if (widget.summary?.call(_values) case final summary?) ...[
              const SizedBox(height: 18),
              MoneyText(
                summary,
                style: text.titleMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 26),
            FilledButton(
              onPressed: _finish,
              child: Text(context.t('Selesai', 'Done')),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.t('Batal', 'Cancel')),
            ),
            if (widget.deletion case (:final label, :final action)) ...[
              const SizedBox(height: 10),
              DeleteButton(
                label: label,
                onPressed: () {
                  Navigator.pop(context);
                  action();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
