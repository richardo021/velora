import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/fields.dart';
import 'labels.dart';
import 'transaction.dart';

String methodLabel(BuildContext context, Kind kind) => kind == Kind.income
    ? context.t('Cara terima', 'Received by')
    : context.t('Cara bayar', 'Paid with');

Future<Method?> pickMethod(BuildContext context, Kind kind, Method method) =>
    pickOne(
      context,
      title: methodLabel(context, kind),
      // Orang tidak menerima uang lewat kartunya sendiri.
      values: kind == Kind.income
          ? const [Method.cash, Method.transfer, Method.wallet, Method.qris]
          : Method.values,
      value: method,
      name: context.store.methodName,
    );
