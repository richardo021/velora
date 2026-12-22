import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';

/// Gambar yang bisa dipilih untuk kategori. Kuncinya tersimpan di catatan.
const categoryIcons = {
  'food': Icons.restaurant,
  'coffee': Icons.local_cafe_outlined,
  'transport': Icons.directions_bus_outlined,
  'fuel': Icons.local_gas_station_outlined,
  'shopping': Icons.shopping_bag_outlined,
  'clothes': Icons.checkroom,
  'bills': Icons.receipt_long_outlined,
  'phone': Icons.smartphone,
  'home': Icons.home_outlined,
  'repair': Icons.build_outlined,
  'fun': Icons.sports_esports_outlined,
  'travel': Icons.luggage_outlined,
  'sport': Icons.fitness_center,
  'health': Icons.medical_services_outlined,
  'child': Icons.child_friendly_outlined,
  'pet': Icons.pets_outlined,
  'school': Icons.school_outlined,
  'charity': Icons.volunteer_activism_outlined,
  'salary': Icons.payments_outlined,
  'bonus': Icons.star_outline,
  'gift': Icons.card_giftcard,
  'business': Icons.storefront_outlined,
  'other': Icons.category_outlined,
};

IconData categoryIcon(String key) =>
    categoryIcons[key] ?? Icons.category_outlined;

IconData accountIcon(AccountKind kind) => switch (kind) {
  AccountKind.cash => Icons.account_balance_wallet_outlined,
  AccountKind.bank => Icons.account_balance_outlined,
  AccountKind.wallet => Icons.smartphone,
  AccountKind.saving => Icons.savings_outlined,
};
