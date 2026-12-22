import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'dates.dart';
import 'money.dart';
import 'widgets.dart';

enum FieldKind { text, quantity, money }

/// Papan ketik menutupi pilihan lain dan tombol Simpan. Yang dilepas fokus
/// kolomnya, bukan halamannya, supaya papan ketik tidak muncul lagi setelah
/// pilihan atau kalender ditutup.
void closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

/// Isi awal kolom uang. Nol berarti belum diisi.
String moneyInput(int amount) =>
    amount == 0 ? '' : formatQty(amount.toDouble());

/// Kolom isian di dalam [Form]. [check] mengembalikan penjelasan bila isinya
/// belum benar.
class InputField extends StatelessWidget {
  const InputField({
    super.key,
    required this.label,
    this.hint,
    required this.controller,
    this.kind = FieldKind.text,
    this.check,
    this.autofocus = false,
    this.last = true,
    this.onDone,
  });

  final String label;

  /// Tampil selama kolomnya kosong.
  final String? hint;

  final TextEditingController controller;
  final FieldKind kind;
  final String? Function(String text)? check;
  final bool autofocus;

  /// Bila tidak, tombol di papan ketik pindah ke kolom berikutnya.
  final bool last;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    autofocus: autofocus,
    style: TextTheme.of(context).titleLarge
        ?.copyWith(fontWeight: FontWeight.w500),
    keyboardType: switch (kind) {
      FieldKind.text => TextInputType.text,
      FieldKind.quantity => const TextInputType.numberWithOptions(
        decimal: true,
      ),
      FieldKind.money => TextInputType.number,
    },
    // Tulisan yang panjang turun ke baris berikutnya, bukan bergeser keluar.
    maxLines: kind == FieldKind.text ? null : 1,
    textCapitalization: TextCapitalization.sentences,
    textInputAction: last ? TextInputAction.done : TextInputAction.next,
    inputFormatters: [
      // Baris barunya hanya karena lebar kolom, juga untuk teks yang ditempel.
      if (kind == FieldKind.text)
        FilteringTextInputFormatter.deny('\n', replacementString: ' '),
      if (kind == FieldKind.money) _ThousandsFormatter(),
      if (kind == FieldKind.quantity)
        FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
    ],
    onFieldSubmitted: (_) => onDone?.call(),
    validator: (text) => check?.call(text!.trim()),
    decoration: InputDecoration(
      // Nama yang panjang mengecil, bukan terpotong.
      label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      hintText: hint,
      // Bila diucapkan, "Rp" menjadi perhentian tersendiri.
      prefix: kind == FieldKind.money
          ? const ExcludeSemantics(child: Text('Rp'))
          : null,
    ),
  );
}

/// Memberi titik ribuan selagi mengetik: "16300" menjadi "16.300".
class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String digits(String text) => text.replaceAll(RegExp(r'\D'), '');
    final all = digits(newValue.text);
    if (all.isEmpty) return TextEditingValue.empty;
    if (all.length > 12) return oldValue;
    final text = formatQty(double.parse(all));
    // Kursor tetap di belakang angka yang sama walau jumlah titiknya berubah.
    final end = newValue.selection.end.clamp(0, newValue.text.length);
    var digitsAfter = digits(newValue.text.substring(end)).length;
    var cursor = text.length;
    while (cursor > 0 && (digitsAfter > 0 || text[cursor - 1] == '.')) {
      if (text[--cursor] != '.') digitsAfter--;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}

/// Memilih satu dari beberapa yang semuanya langsung terlihat. Tiap barisnya
/// penuh dari tepi ke tepi.
class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    this.label,
    required this.values,
    required this.value,
    required this.name,
    this.icon,
    required this.onPick,
    this.missing,
  });

  final String? label;
  final Iterable<T> values;
  final T? value;
  final String Function(T value) name;
  final IconData Function(T value)? icon;
  final ValueChanged<T> onPick;

  /// Penjelasan bila belum ada yang dipilih saat disimpan.
  final String? missing;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    return FormField<T>(
      validator: (_) => value == null ? missing : null,
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (label case final label?) Text(label, style: text.bodyLarge),
          LayoutBuilder(
            builder: (context, room) =>
                _buttons(context, room.maxWidth, (option) {
                  closeKeyboard();
                  onPick(option);
                  field.didChange(option);
                }),
          ),
          if (field.errorText case final error?)
            Text(
              error,
              style: text.bodyMedium?.copyWith(
                color: ColorScheme.of(context).error,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buttons(BuildContext context, double room, ValueChanged<T> onPick) {
    final options = [
      for (final value in values)
        (
          name: name(value),
          icon: icon?.call(value),
          picked: value == this.value,
          onTap: () => onPick(value),
        ),
    ];
    final names = [for (final option in options) option.name];
    final text = TextTheme.of(context);
    if (icon == null) {
      // Di HP sempit hurufnya sedikit mengecil, supaya tetap sebaris.
      for (final size in const [16.0, 15.0]) {
        final style = text.bodyMedium?.copyWith(
          fontSize: size,
          height: 1.2,
          fontWeight: FontWeight.w500,
        );
        final least = _Segments.frame + widest(context, names, style).line;
        if (least * names.length <= room - _Segments.frame) {
          return _Segments(options, style: style);
        }
      }
    }

    const gap = 8.0;
    final frame = _Choice.frame(withIcon: icon != null);
    int columns(double least) => (room + gap) ~/ (frame + least + gap);
    // Begitu juga di sini, supaya tetap dua kolom.
    final style = [text.bodyLarge, text.bodyMedium].firstWhere(
      (style) => columns(widest(context, names, style).word) >= 2,
      orElse: () => text.bodyLarge,
    );
    final (:word, :line) = widest(context, names, style);
    // Nama yang panjang turun ke baris kedua, bukan menghabiskan satu baris.
    final count = max(min(columns(word), 2), columns(line)).clamp(1, 3);
    return Column(
      spacing: gap,
      children: [
        for (var i = 0; i < options.length; i += count)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: [
                for (final option in options.skip(i).take(count))
                  Expanded(child: _Choice(option, style: style)),
              ],
            ),
          ),
      ],
    );
  }
}

typedef _Option = ({
  String name,
  IconData? icon,
  bool picked,
  VoidCallback onTap,
});

class _Choice extends StatelessWidget {
  const _Choice(this.option, {required this.style});

  static const _side = 12.0, _icon = 22.0, _gap = 8.0;

  /// Lebar tombolnya selain tulisannya.
  static double frame({required bool withIcon}) =>
      2 * _side + (withIcon ? _icon + _gap : 0);

  final _Option option;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final (:name, :icon, :picked, :onTap) = option;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: picked,
        child: Material(
          color: picked
              ? colors.secondaryContainer
              : colors.surfaceContainerLowest,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: const .all(.circular(16)),
            side: BorderSide(
              color: picked ? colors.primary : colors.outline,
              width: picked ? 2.5 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: _side,
                  vertical: 10,
                ),
                child: Row(
                  spacing: _gap,
                  children: [
                    if (icon != null)
                      Icon(icon, size: _icon, color: colors.primary),
                    Expanded(
                      child: Text(
                        name,
                        textAlign: icon == null
                            ? TextAlign.center
                            : TextAlign.start,
                        style: style?.copyWith(
                          color: picked
                              ? colors.onSecondaryContainer
                              : colors.onSurface,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Beberapa pilihan pendek dalam satu baris.
class _Segments extends StatelessWidget {
  const _Segments(this.options, {required this.style});

  static const _side = 4.0;

  /// Lebar bingkainya, sama dengan jarak tulisan dari kedua tepi tombolnya.
  static const frame = 2 * _side;

  final List<_Option> options;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    const corner = BorderRadius.all(.circular(12));
    final picked = options.indexWhere((option) => option.picked);
    return Container(
      padding: const EdgeInsets.all(_side),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: const .all(.circular(16)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            // Tanpa pilihan, tandanya tidak tampil dan tidak bergeser keluar.
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: picked < 0 ? 0 : 1,
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment(
                  2 * max(picked, 0) / (options.length - 1) - 1,
                  0,
                ),
                child: FractionallySizedBox(
                  widthFactor: 1 / options.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.secondary,
                      borderRadius: corner,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (:name, icon: _, :picked, :onTap) in options)
                Expanded(
                  child: MergeSemantics(
                    child: Semantics(
                      button: true,
                      selected: picked,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          borderRadius: corner,
                          onTap: onTap,
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                              horizontal: _side,
                              vertical: 6,
                            ),
                            child: Text(
                              name,
                              textAlign: TextAlign.center,
                              style: style?.copyWith(
                                color: picked
                                    ? colors.onSecondary
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Baris isian yang membuka pilihannya saat ditekan.
class PickRow extends StatelessWidget {
  const PickRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.check,
  });

  final String label;
  final String value;
  final Future<void> Function() onTap;

  /// Mengembalikan penjelasan bila pilihannya belum benar.
  final String? Function()? check;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final name = Text(
      label,
      style: text.bodyLarge?.copyWith(color: colors.onSurfaceVariant),
    );
    final content = isCramped(context)
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              name,
              Text(value, style: text.titleMedium),
            ],
          )
        : Row(
            spacing: 16,
            children: [
              name,
              Expanded(
                child: Text(
                  value,
                  style: text.titleMedium,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          );
    return FormField<void>(
      validator: (_) => check?.call(),
      builder: (field) => TapRow(
        onTap: () async {
          closeKeyboard();
          await onTap();
          if (field.mounted) field.didChange(null);
        },
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  content,
                  if (field.errorText case final error?)
                    Text(
                      error,
                      style: text.bodyMedium?.copyWith(color: colors.error),
                    ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

/// Lembar berisi pilihan. Hasilnya null bila ditutup tanpa memilih. [add]
/// membuat pilihan baru di tempat.
Future<T?> pickOne<T extends Object>(
  BuildContext context, {
  required String title,
  required Iterable<T> values,
  required T? value,
  required String Function(T value) name,
  String Function(T value)? detail,
  IconData Function(T value)? icon,
  TextStyle? Function(T value)? style,
  ({String label, Future<T?> Function() create})? add,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        top: 24,
        bottom: 16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              cardSide(context),
              0,
              cardSide(context),
              8,
            ),
            child: Semantics(
              header: true,
              child: MoneyText(title, style: text.titleLarge),
            ),
          ),
          for (final option in values)
            Semantics(
              selected: option == value,
              child: TapRow(
                onTap: () => Navigator.pop(context, option),
                child: Row(
                  spacing: 14,
                  children: [
                    if (icon != null)
                      Icon(icon(option), color: colors.primary, size: 26),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name(option),
                            style: style?.call(option) ?? text.titleMedium,
                          ),
                          if (detail != null)
                            MoneyText(
                              detail(option),
                              style: text.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (option == value)
                      Icon(Icons.check, color: colors.primary),
                  ],
                ),
              ),
            ),
          if (add case (:final label, :final create))
            TapRow(
              onTap: () async {
                final created = await create();
                if (created != null && context.mounted) {
                  Navigator.pop(context, created);
                }
              },
              child: Row(
                spacing: 14,
                children: [
                  Icon(Icons.add, color: colors.primary, size: 26),
                  Expanded(
                    child: Text(
                      label,
                      style: text.titleMedium?.copyWith(color: colors.primary),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  },
);

/// Kalender. [last] kosong berarti tidak boleh melewati hari ini.
Future<DateTime?> pickDate(
  BuildContext context, {
  required String title,
  required DateTime initial,
  DateTime? last,
}) => showDialog<DateTime>(
  context: context,
  builder: (context) => MediaQuery.withClampedTextScaling(
    // Lebih besar dari ini, angka tanggal tidak muat di kotaknya.
    maxScaleFactor: min(1.3, MediaQuery.sizeOf(context).width / 320),
    child: _Calendar(
      title: title,
      initial: initial,
      last: last ?? context.store.today,
    ),
  ),
);

class _Calendar extends StatefulWidget {
  const _Calendar({
    required this.title,
    required this.initial,
    required this.last,
  });

  final String title;
  final DateTime initial;
  final DateTime last;

  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  late DateTime _chosen = widget.initial;

  @override
  Widget build(BuildContext context) {
    // Sejajar dengan nama bulan di kalender Flutter.
    const side = 24.0;
    final screen = MediaQuery.sizeOf(context);
    // Di HP yang direbahkan, kalendernya di kanan supaya tetap terlihat semua.
    final beside = screen.width > screen.height && screen.height < 560;
    // Lebih sempit dari 288, nama bulan yang panjang terpotong.
    final width = (screen.width - 40).clamp(288.0, beside ? 640.0 : 400.0);
    final room = beside ? 200.0 : width - 2 * side;
    final text = TextTheme.of(context);
    final title = Text(widget.title, style: text.titleLarge);
    final day = Text(
      MaterialLocalizations.of(context).formatMediumDate(_chosen),
      style: text.titleMedium?.copyWith(color: ColorScheme.of(context).primary),
    );
    final heading = Semantics(
      namesRoute: true,
      // Tanpa ini, pembaca layar menganggap seluruh jendela sebagai judul.
      container: true,
      child: beside
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, day],
            )
          : Sides(left: title, right: day),
    );
    final calendar = CalendarDatePicker(
      initialDate: widget.initial,
      currentDate: context.store.today,
      firstDate: DateTime(2000),
      lastDate: widget.initial.isAfter(widget.last)
          ? widget.initial
          : widget.last,
      onDateChanged: (day) => setState(() => _chosen = day),
    );
    final buttons = TwoButtons(
      room: room,
      other: (context.t('Batal', 'Cancel'), () => Navigator.pop(context)),
      main: (
        context.t('Pilih', 'Choose'),
        () => Navigator.pop(context, _chosen),
      ),
    );
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      constraints: BoxConstraints(maxWidth: width),
      child: beside
          ? Padding(
              padding: const EdgeInsets.fromLTRB(side, side, 8, side),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: room,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: SingleChildScrollView(child: heading)),
                        buttons,
                      ],
                    ),
                  ),
                  Expanded(child: calendar),
                ],
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(side, side, side, 8),
                  child: heading,
                ),
                Flexible(child: calendar),
                Padding(
                  padding: const EdgeInsets.fromLTRB(side, 0, side, side),
                  child: buttons,
                ),
              ],
            ),
    );
  }
}

/// Batas atas untuk tanggal yang boleh di masa depan.
DateTime farAhead(DateTime today) => later(Period.year, today, 50);
