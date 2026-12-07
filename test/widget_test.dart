// Pruebas unitarias de la lógica de negocio del gestor de gastos.
//
// Cubren las reglas que la auditoría del código señaló como defectuosas:
// que los ingresos no se cuenten como gastos, que el gasto se calcule sobre
// el mes de la transacción y que no puedan existir dos presupuestos para la
// misma categoría y período.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:gestor_de_gastos/providers/expense_provider.dart';
import 'package:gestor_de_gastos/services/database_service.dart';
import 'package:gestor_de_gastos/models/budget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ExpenseProvider provider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    provider = ExpenseProvider();
    await provider.init();
  });

  final hoy = DateTime.now();
  final esteMes = DateTime(hoy.year, hoy.month, 10);
  final mesPasado = DateTime(hoy.year, hoy.month - 1, 10);

  group('Agregaciones del mes', () {
    test('el total del mes no incluye los ingresos', () async {
      await provider.addExpense(
          title: 'Almuerzo', amount: 100, categoryId: 'food', date: esteMes);
      await provider.addExpense(
          title: 'Sueldo',
          amount: 2000,
          categoryId: 'other',
          date: esteMes,
          isIncome: true);

      expect(provider.totalCurrentMonth, 100);
    });

    test('el gasto por categoría no incluye los ingresos', () async {
      await provider.addExpense(
          title: 'Mercado', amount: 150, categoryId: 'food', date: esteMes);
      await provider.addExpense(
          title: 'Reintegro',
          amount: 400,
          categoryId: 'food',
          date: esteMes,
          isIncome: true);

      expect(provider.totalByCategory['food'], 150);
    });

    test('una categoría con solo ingresos no aparece entre los gastos',
        () async {
      await provider.addExpense(
          title: 'Sueldo',
          amount: 2000,
          categoryId: 'other',
          date: esteMes,
          isIncome: true);

      expect(provider.totalByCategory.containsKey('other'), isFalse);
    });

    test('el gastado por categoría no incluye los ingresos', () async {
      await provider.addExpense(
          title: 'Farmacia', amount: 80, categoryId: 'health', date: esteMes);
      await provider.addExpense(
          title: 'Devolución',
          amount: 300,
          categoryId: 'health',
          date: esteMes,
          isIncome: true);

      expect(provider.spentInCategory('health'), 80);
    });
  });

  group('Gasto por mes concreto', () {
    test('cuenta solo las transacciones del mes indicado', () async {
      await provider.addExpense(
          title: 'Cine', amount: 60, categoryId: 'entertainment', date: esteMes);
      await provider.addExpense(
          title: 'Concierto',
          amount: 250,
          categoryId: 'entertainment',
          date: mesPasado);

      final deEsteMes = provider.spentInCategoryOn(
          'entertainment', esteMes.year, esteMes.month);
      final delPasado = provider.spentInCategoryOn(
          'entertainment', mesPasado.year, mesPasado.month);

      expect(deEsteMes, 60);
      expect(delPasado, 250);
    });

    test('un gasto de otro mes no suma en el mes activo', () async {
      await provider.addExpense(
          title: 'Alquiler', amount: 450, categoryId: 'home', date: mesPasado);

      expect(provider.spentInCategoryOn('home', esteMes.year, esteMes.month), 0);
    });
  });

  group('Presupuestos', () {
    test('no se duplican para la misma categoría y período', () async {
      final db = DatabaseService();
      await db.insertBudget(Budget(
          id: 'b1',
          categoryId: 'food',
          limit: 300,
          month: esteMes.month,
          year: esteMes.year));
      await db.insertBudget(Budget(
          id: 'b2',
          categoryId: 'food',
          limit: 500,
          month: esteMes.month,
          year: esteMes.year));

      final lista = await db.getBudgets(esteMes.month, esteMes.year);
      final deComida = lista.where((b) => b.categoryId == 'food').toList();

      expect(deComida.length, 1);
      expect(deComida.first.limit, 500); // prevalece el último fijado
    });

    test('dos meses distintos sí pueden tener su propio límite', () async {
      final db = DatabaseService();
      await db.insertBudget(Budget(
          id: 'b1',
          categoryId: 'food',
          limit: 300,
          month: esteMes.month,
          year: esteMes.year));
      await db.insertBudget(Budget(
          id: 'b2',
          categoryId: 'food',
          limit: 400,
          month: mesPasado.month,
          year: mesPasado.year));

      expect((await db.getBudgets(esteMes.month, esteMes.year)).length, 1);
      expect((await db.getBudgets(mesPasado.month, mesPasado.year)).length, 1);
    });
  });

  group('Categorías', () {
    test('se precargan las ocho categorías base una sola vez', () async {
      expect(provider.categories.length, 8);
      await provider.init(); // segunda ejecución
      expect(provider.categories.length, 8);
    });

    test('una categoría editada conserva su identificador', () async {
      await provider.addCategory(name: 'Mascotas', icon: '🐾', color: 0xFF43A047);
      final creada =
          provider.categories.firstWhere((c) => c.name == 'Mascotas');

      await provider.updateCategory(creada.copyWith(name: 'Mascota'));

      expect(provider.categories.where((c) => c.id == creada.id).length, 1);
      expect(
          provider.categories.firstWhere((c) => c.id == creada.id).name,
          'Mascota');
    });
  });
}
