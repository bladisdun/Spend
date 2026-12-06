# Wallet

App móvil (Flutter) para llevar tus gastos personales. Todo se guarda en el teléfono (SQLite), en pesos colombianos.

## Qué hace

- **Registro rápido** de gastos, ingresos y transferencias.
- **Carteras y bolsillos**: Nu, Bancolombia, efectivo, tarjetas de crédito; dentro, cajitas o CDTs con rendimiento automático según su tasa E.A. (editable cuando el banco la cambia).
- **Suscripciones y recurrentes**: registra lo que pagas cada semana, mes, año, etc.
  - Cada cobro **siempre se confirma a mano** ("Registrar pago" u "Omitir"); nunca se descuenta solo.
  - Tarjeta **"Por pagar este mes"** en Inicio y acceso desde Presupuestos.
  - Lo pendiente se suma a cada presupuesto por categoría y avisa si te vas a pasar.
  - **Recordatorios** locales antes del cobro (por defecto 2 días antes, ajustable por suscripción). Son aproximados: Android puede retrasarlos unos minutos.
- **Lista de compras**: agrega artículos con cantidad y precio estimado, ponlos en el carrito y registra la compra como un gasto con un toque.
- **Resumen** con gráficos por mes y **presupuestos** por categoría.
- **Respaldo** exportable/importable en JSON.

## Ejecutar

```bash
flutter pub get
flutter run
flutter test
```

### Notas de compilación (notificaciones)

- Android: `compileSdk` 37 y *core library desugaring* están activados en `android/app/build.gradle.kts`. Si falla la compilación, instala la plataforma Android SDK 37 y ejecuta `flutter clean`.
- iOS: el permiso de notificaciones se pide la primera vez que guardas una suscripción con aviso.
