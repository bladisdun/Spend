# Gastos

App móvil (Flutter) para registrar gastos e ingresos, con resumen, gráficos y presupuestos por categoría. Los datos se guardan localmente en el teléfono (SQLite).

## Funciones
- **Carteras y bolsillos:** organiza tu dinero por lugar (Nu, Bancolombia, efectivo, tarjeta de crédito) y divídelo en bolsillos (cajitas, CDT). Las transferencias entre bolsillos no cuentan como gasto ni ingreso.
- **Rendimientos automáticos:** fija la tasa efectiva anual de un bolsillo y la app calcula el interés día a día; si la tasa cambia, registras la nueva y rige desde ese día. Los CDT dejan de rendir al vencer.
- **Tarjetas de crédito:** cupo usado y disponible, día de corte y de pago. Pagarla es una transferencia desde una cuenta.
- **Patrimonio total:** suma de todos tus bolsillos menos lo que debes.
- Registro rápido de gastos e ingresos (monto, categoría, fecha, nota); editar y borrar con deshacer.
- Resumen mensual: dona por categoría y barras de los últimos 6 meses.
- Presupuestos mensuales por categoría con alerta de color (80 % y 100 %).
- Categorías personalizables y respaldo exportar/importar en JSON.

## Ejecutar
Requiere [Flutter](https://docs.flutter.dev/get-started/install) y un emulador o celular Android/iOS.

```bash
flutter pub get
flutter run
```

APK para instalar: `flutter build apk`

## Pruebas
```bash
flutter test
```

## Estructura
- `lib/data/`: modelos, base de datos y migraciones (`repo.dart`), cálculo de rendimientos (`yield.dart`) y estado (`app_state.dart`)
- `lib/ui/`: pantallas (inicio, carteras, agregar, resumen, presupuestos, ajustes)
- `test/`: pruebas de datos y de interfaz
