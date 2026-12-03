# Gastos

App móvil (Flutter) para registrar gastos e ingresos, con resumen, gráficos y presupuestos por categoría. Los datos se guardan localmente en el teléfono (SQLite).

## Funciones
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
- `lib/data/`: modelos, base de datos (`repo.dart`) y estado (`app_state.dart`)
- `lib/ui/`: pantallas (inicio, agregar, resumen, presupuestos, ajustes)
- `test/`: pruebas de datos y de interfaz
