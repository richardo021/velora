import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/widgets.dart';
import '../transactions/category.dart';
import 'chart_views.dart';
import 'export.dart';
import 'period_chart.dart';
import 'report.dart';
import 'spending_page.dart';

/// Grafik dan ringkasan per hari, minggu, bulan, atau tahun.
class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  Period _period = Period.month;

  /// Berapa periode sebelum yang sekarang.
  int _back = 0;

  /// Sampai jendela berkas HP tertutup. Yang kedua akan ditolak Android.
  bool _saving = false;

  void _usePeriod(Period period) => setState(() {
    _period = period;
    _back = 0;
  });

  Future<void> _save(Span span, {required bool pdf}) async {
    final store = context.store;
    final name =
        '${context.t('laporan', 'report')}-${switch (_period) {
          Period.month => dayKey(span.start).substring(0, 7),
          Period.year => '${span.start.year}',
          _ => dayKey(span.start),
        }}';
    setState(() => _saving = true);
    try {
      final bytes = pdf
          ? await store.pdf(
              span,
              await rootBundle.load('assets/fonts/Lexend.ttf'),
            )
          : utf8.encode(store.csv(span));
      if (!mounted) return;
      await saveFile(
        context,
        name: pdf ? '$name.pdf' : '$name.csv',
        type: pdf ? 'application/pdf' : 'text/csv',
        bytes: bytes,
        news: context.t('Laporan tersimpan', 'Report saved'),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    if (store.firstDay == null) {
      return MenuPage(
        title: context.t('Laporan', 'Reports'),
        children: [
          EmptyNote(
            icon: Icons.bar_chart,
            title: context.t('Belum ada laporan', 'No report yet'),
            body: context.t(
              'Grafiknya muncul setelah Anda mencatat uang masuk atau keluar.',
              'Charts appear once you record money in or out.',
            ),
          ),
        ],
      );
    }

    final (:flows, :selected) = store.flowWindow(
      _period,
      _back,
      PeriodChart.count(context, _period),
    );
    final flow = flows[selected];
    final name = store.spanName(_period, flow.span);
    final categories = store.expensesByCategory(flow.span);
    void select(int i) => setState(() => _back += selected - i);

    return MenuPage(
      title: context.t('Laporan', 'Reports'),
      children: [
        PeriodPicker(value: _period, onPick: _usePeriod),
        const SizedBox(height: 20),
        StepBar(
          label: name,
          onBack: () => setState(() => _back++),
          onForward: _back == 0 ? null : () => setState(() => _back--),
        ),
        const SizedBox(height: 16),
        Panel(
          title: context.t('Uang masuk dan keluar', 'Money in and out'),
          children: [
            FlowView(
              period: _period,
              flows: flows,
              selected: selected,
              onSelect: select,
            ),
          ],
        ),
        if (categories.isNotEmpty) ...[
          const SizedBox(height: 16),
          Panel(
            title: context.t('Pengeluaran terbesar', 'Biggest expenses'),
            children: [
              Text(
                context.t(
                  'Tekan untuk melihat transaksinya',
                  'Tap one to see its records',
                ),
                style: TextTheme.of(context).bodyMedium
                    ?.copyWith(color: ColorScheme.of(context).onSurfaceVariant),
              ),
              const SizedBox(height: 6),
              for (final (:category, :amount) in categories)
                _CategoryBar(
                  icon: categoryIcon(category.icon),
                  name: store.categoryName(category),
                  amount: amount,
                  share: amount / flow.expense,
                  onTap: () => push<void>(
                    context,
                    SpendingPage(
                      category: category,
                      period: _period,
                      back: _back,
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Panel(
          title: context.t(
            'Uang Anda dari waktu ke waktu',
            'Your money over time',
          ),
          children: [
            MoneyOverTime(
              period: _period,
              flows: flows,
              selected: selected,
              onSelect: select,
            ),
            const SizedBox(height: 12),
            Text(
              context.t(
                'Semua saldo dan tabungan, ditambah piutang, dikurangi utang.',
                'All balances and savings, plus what others owe you, minus '
                    'what you owe.',
              ),
              style: TextTheme.of(context).bodyMedium
                  ?.copyWith(color: ColorScheme.of(context).onSurfaceVariant),
            ),
          ],
        ),
        Heading(context.t('Simpan laporan', 'Save this report')),
        Semantics(
          liveRegion: _saving,
          child: Text(
            _saving
                ? context.t(
                    'Sedang menyiapkan laporan…',
                    'Preparing your report…',
                  )
                : context.t('Waktu: $name', 'Period: $name'),
            style: TextTheme.of(context).bodyLarge,
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _saving ? null : () => _save(flow.span, pdf: true),
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: Text(context.t('PDF untuk dicetak', 'PDF to print')),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _saving ? null : () => _save(flow.span, pdf: false),
          icon: const Icon(Icons.table_chart_outlined),
          label: Text(context.t('CSV untuk Excel', 'CSV for Excel')),
        ),
      ],
    );
  }
}

/// Bagian satu kategori dari semua pengeluaran.
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.icon,
    required this.name,
    required this.amount,
    required this.share,
    required this.onTap,
  });

  final IconData icon;
  final String name;
  final int amount;
  final double share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          borderRadius: const .all(.circular(12)),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              spacing: 6,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      Sides(
                        left: Row(
                          spacing: 10,
                          children: [
                            Icon(icon, size: 24, color: colors.primary),
                            Expanded(child: Text(name, style: text.bodyLarge)),
                          ],
                        ),
                        right: Money(amount, style: text.titleMedium),
                      ),
                      Row(
                        children: [
                          Expanded(child: Meter(share)),
                          // Selebar "100%", supaya semua batang sama panjang.
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: MediaQuery.textScalerOf(context)
                                  .scale(56),
                            ),
                            child: Text(
                              percentOf(share),
                              textAlign: TextAlign.end,
                              style: text.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!isCramped(context))
                  Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
