import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/accounts/account_card.dart';
import 'package:money_app/accounts/account_page.dart';

import 'package:money_app/core/dates.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/recurring/recurring.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  Account saved(String name) =>
      store.accounts.singleWhere((account) => account.name == name);

  Finder onCard(String text) =>
      find.descendant(of: find.byType(AccountCard), matching: find.text(text));

  Future<void> openNew(WidgetTester tester) async {
    await tester.openApp();
    await tester.openAccounts();
    await tester.tapText('Tambah akun');
  }

  testWidgets('memilih GoPay mengisi nama dan jenisnya, kartunya ikut tampil', (
    tester,
  ) async {
    await openNew(tester);
    await tester.tapText('GoPay');
    await tester.fill('Saldo sekarang', '250000');
    expect(onCard('Saldo'), findsOne);
    expect(onCard('Rp250.000'), findsOne);
    // Selain jenisnya, hanya nama dan saldo yang ditanyakan.
    expect(find.byType(TextField, skipOffstage: false), findsExactly(2));

    await tester.tapText('Simpan');
    expect(find.text('Akun GoPay tersimpan'), findsOne);
    final gopay = saved('GoPay');
    expect(gopay.kind, AccountKind.wallet);
    expect(gopay.balance, 250000);
  });

  testWidgets('semua akun tampil sebagai kartu besar, satu per satu ke bawah', (
    tester,
  ) async {
    store
      ..saveAccount(
        const Account(name: 'Bank Central Asia', kind: AccountKind.bank),
        balance: 67165000,
      )
      ..saveAccount(
        const Account(name: 'GoPay', kind: AccountKind.wallet),
        balance: 450000,
      );
    final semantics = tester.ensureSemantics();
    await tester.openApp();
    await tester.openAccounts();
    final cards = find.byType(AccountCard);
    expect(
      [
        for (final card in tester.widgetList<AccountCard>(cards))
          card.account.id,
      ],
      [for (final account in store.accounts) account.id],
    );
    final places = [for (var i = 0; i < 3; i++) tester.getRect(cards.at(i))];
    for (final (i, place) in places.indexed) {
      expect((place.left, place.right), (20, 411 - 20));
      if (i > 0) expect(place.top, greaterThan(places[i - 1].bottom));
    }
    expect(onCard('Rp67.165.000'), findsOne);

    // Tiap kartu adalah satu tombol untuk pembaca layar.
    await tester.reveal(onCard('Rp450.000'));
    expect(
      find.semantics.byLabel('GoPay, 450000 rupiah'),
      isSemantics(isButton: true, hasTapAction: true),
    );
    await tester.tapText('Rp450.000');
    expect(
      tester.widget<AccountPage>(find.byType(AccountPage)).account?.name,
      'GoPay',
    );
    semantics.dispose();
  });

  testWidgets('saldo yang disembunyikan tertutup juga di daftar akun, dan bisa '
      'dibuka dari sana', (tester) async {
    store.earn(750000);
    await tester.openApp();
    await tester.touch(hideButton);
    await tester.openAccounts();
    expect(onCard('Rp••••••'), findsOne);
    expect(find.textContaining('750'), findsNothing);
    await tester.touch(showButton);
    expect(onCard('Rp750.000'), findsOne);
    await tester.goBack();
    expect(onHero('Rp••••••'), findsNothing);
  });

  testWidgets('saldo yang disembunyikan tidak bocor lewat pilihan akun', (
    tester,
  ) async {
    store.earn(750000);
    final semantics = tester.ensureSemantics();
    await tester.openApp();
    await tester.touch(hideButton);
    Future<void> expectHidden(String choice) async {
      await tester.tapText(choice);
      expect(find.textContaining('750'), findsNothing);
      expect(
        find.semantics.byLabel('Uang Tunai\ndisembunyikan'),
        findsOne,
        reason: choice,
      );
      await tester.goBack();
    }

    await tester.tapText('Uang keluar');
    await expectHidden('Dibayar dari');
    await tester.goBack();
    await tester.openMenu('Rencana');
    await tester.tapText('Utang dan piutang');
    await tester.tapText('Tambah');
    await expectHidden('Uangnya masuk ke');
    semantics.dispose();
  });

  testWidgets('di layar lebar kartunya tidak ikut membesar', (tester) async {
    await tester.openApp(size: const Size(800, 1280));
    await tester.openAccounts();
    final card = tester.getRect(find.byType(AccountCard));
    expect(card.width, 420);
    expect(card.center.dx, 400);
  });

  testWidgets('saldo yang belum disimpan ditanyakan sebelum ditinggal', (
    tester,
  ) async {
    store.saveAccount(const Account(name: 'Bank Jago', kind: AccountKind.bank));
    await tester.openApp();
    await tester.openAccounts();
    await tester.touch(onCard('Saldo').last);
    await tester.fill('Saldo sekarang', '75000');
    await tester.goBack();
    expect(find.text('Keluar tanpa menyimpan?'), findsOne);
    await tester.tapText('Lanjut mengisi');
    await tester.tapText('Simpan');
    expect(saved('Bank Jago').balance, 75000);
  });

  testWidgets('ganti dari GoPay ke bank lain menanyakan namanya lagi', (
    tester,
  ) async {
    await openNew(tester);
    await tester.tapText('GoPay');
    await tester.tapText('Bank lain');
    expect(onCard('Akun baru'), findsOne);
    await tester.tapText('Simpan');
    expect(find.text('Isi namanya, misalnya BCA'), findsOne);
    expect(store.accounts, hasLength(1));
  });

  testWidgets('nama yang diketik sendiri tetap ada saat jenisnya diganti', (
    tester,
  ) async {
    await openNew(tester);
    await tester.fill('Nama akun', 'Dana');
    await tester.tapText('Dompet digital lain');
    await tester.tapText('Simpan');
    expect(saved('Dana').kind, AccountKind.wallet);
  });

  testWidgets('bank yang dikenal dari namanya langsung terpilih', (
    tester,
  ) async {
    await openNew(tester);
    await tester.fill('Nama akun', 'Tabungan mandiri');
    final chosen = find.ancestor(
      of: find.text('Bank Mandiri'),
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.selected == true,
      ),
    );
    expect(chosen, findsOne);
    expect(onCard('Saldo'), findsOne);

    // Yang dikenal menentukan jenisnya juga.
    await tester.fill('Nama akun', 'Gopay');
    await tester.tapText('Simpan');
    expect(saved('Gopay').kind, AccountKind.wallet);
  });

  testWidgets('dompet kedua juga berupa kartu tunai', (tester) async {
    await openNew(tester);
    await tester.tapText('Bank BRI');
    await tester.tapText('Tunai');
    await tester.fill('Nama akun', 'Celengan');
    expect(onCard('Celengan'), findsOne);
    expect(onCard('Saldo'), findsOne);
    await tester.tapText('Simpan');
    expect(saved('Celengan').kind, AccountKind.cash);
  });

  testWidgets('dua akun di bank yang sama tetap bisa dibedakan', (
    tester,
  ) async {
    for (final name in ['BRI Simpedes', 'BRI Britama']) {
      store.saveAccount(Account(name: name, kind: AccountKind.bank));
    }
    await tester.openApp();
    await tester.openAccounts();
    expect(onCard('Saldo BRI Simpedes'), findsOne);
    expect(onCard('Saldo BRI Britama'), findsOne);
  });

  testWidgets('akun yang masih berisi dihapus dengan memindahkan uang dan '
      'transaksi rutinnya', (tester) async {
    final bank = store.bank;
    final gopay = store.saveAccount(
      const Account(name: 'GoPay', kind: AccountKind.wallet),
    );
    store
      ..earn(50000, to: bank)
      ..saveRecurring(
        Recurring(
          name: 'Listrik',
          amount: 1,
          accountId: bank,
          categoryId: store.categoryId('bills'),
          every: Period.month,
          start: today,
        ),
      );
    await tester.openApp();
    await tester.openAccounts();
    await tester.tapText('BCA');
    await tester.tapText('Hapus akun');
    expect(find.text('Pindahkan Rp50.000 ke mana?'), findsOne);
    await tester.touch(find.text('GoPay').last);
    expect(find.text('Hapus akun BCA?'), findsOne);
    // Belum ada yang berubah sebelum dijawab.
    expect(store.account(bank).balance, 50000);
    await tester.tapText('Hapus');
    expect(find.text('Akun BCA sudah dihapus'), findsOne);
    expect(find.byType(AccountPage), findsNothing);
    expect(store.accounts.map((a) => a.id), [store.cash, gopay]);
    expect(store.account(gopay).balance, 50000);
    expect(store.recurring.single.accountId, gopay);
  });

  testWidgets('akun yang masih berisi tidak berubah bila batal dihapus', (
    tester,
  ) async {
    final bank = store.bank;
    store.earn(50000, to: bank);
    await tester.openApp();
    await tester.openAccounts();
    await tester.tapText('BCA');
    await tester.tapText('Hapus akun');
    await tester.touch(find.text('Uang Tunai').last);
    await tester.tapText('Batal');
    expect(store.account(bank).balance, 50000);
    expect(find.byType(AccountPage), findsOne);
  });

  testWidgets('akun kosong dihapus setelah ditanya, dan satu-satunya akun '
      'tetap ada', (tester) async {
    final bank = store.bank;
    store
      ..earn(50000, to: bank)
      ..move(50000, bank, store.cash);
    await tester.openApp();
    await tester.openAccounts();
    Future<void> delete(String name) async {
      await tester.waitForNewsToGo();
      await tester.tapText(name);
      await tester.tapText('Hapus akun');
      await tester.tapText('Hapus');
    }

    await delete('BCA');
    expect(find.text('Akun BCA sudah dihapus'), findsOne);
    expect(find.byType(AccountPage), findsNothing);
    expect(store.accounts, hasLength(1));

    store.saveAccount(store.accounts.single, balance: 0);
    await delete('Uang Tunai');
    expect(find.textContaining('satu-satunya akun'), findsOne);
    expect(store.accounts, hasLength(1));
  });

  testWidgets('akun bawaan tetap mengikuti bahasa setelah saldonya diubah', (
    tester,
  ) async {
    await tester.openApp();
    await tester.openAccounts();
    await tester.tapText('Uang Tunai');
    await tester.fill('Saldo sekarang', '20000');
    await tester.tapText('Simpan');
    expect(store.totalBalance, 20000);
    store.set('language', Language.en.name);
    await tester.pumpAndSettle();
    expect(find.text('Cash'), findsOne);
  });

  testWidgets('saldo tidak pernah minus, dan bisa dicocokkan', (tester) async {
    store.spend(50000);
    await tester.openApp();
    expect(onHero('-Rp50.000'), findsNothing);
    expect(store.totalBalance, 0);
    // Ajakan ini hanya untuk yang belum punya catatan.
    expect(find.text('Isi saldo Anda'), findsNothing);
    await tester.openAccounts();
    await tester.tapText('Uang Tunai');
    expect(find.byType(AccountPage), findsOne);
    expect(onCard('Rp0'), findsOne);
    expect(onCard('Saldo'), findsOne);
    await tester.fill('Saldo sekarang', '20000');
    await tester.tapText('Simpan');
    expect(store.totalBalance, 20000);
  });

  testWidgets('kartu ditahan lalu digeser untuk mengubah urutannya', (
    tester,
  ) async {
    for (final name in ['BCA', 'Dana']) {
      store.saveAccount(Account(name: name, kind: AccountKind.bank));
    }
    List<String> order() => [
      for (final account in store.accounts) store.accountName(account),
    ];
    await tester.openApp();
    await tester.openAccounts();
    expect(order(), ['Uang Tunai', 'BCA', 'Dana']);

    final height = tester.getSize(find.byType(AccountButton).first).height + 16;
    Future<void> drag(String name, double cards, {required bool hold}) async {
      final finger = await tester.startGesture(
        tester.getCenter(find.text(name)),
      );
      if (hold) await tester.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(0, cards * height / 10));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await finger.up();
      await tester.pumpAndSettle();
    }

    await drag('BCA', -1.2, hold: true);
    expect(order(), ['BCA', 'Uang Tunai', 'Dana']);
    expect(
      tester.getCenter(find.text('BCA')).dy,
      lessThan(tester.getCenter(find.text('Uang Tunai')).dy),
    );
    // Tanpa ditahan, halamannya yang bergulir.
    await drag('Uang Tunai', -1.2, hold: false);
    expect(order(), ['BCA', 'Uang Tunai', 'Dana']);
    expect(find.byType(AccountPage), findsNothing);
    // Yang baru ada di paling bawah, dan yang dihapus tidak mengacaukannya.
    store
      ..deleteAccount(store.accounts.first.id!)
      ..saveAccount(const Account(name: 'Jenius', kind: AccountKind.bank));
    expect(order(), ['Uang Tunai', 'Dana', 'Jenius']);
  });
}
