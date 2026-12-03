package co.edu.gastos.gastos

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** "Por pagar": próximos cobros de suscripciones. Los textos los publica la app de Flutter. */
class PendingWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val rows = listOf(
            Triple(R.id.pending_row1, R.id.pending_name1, R.id.pending_amount1),
            Triple(R.id.pending_row2, R.id.pending_name2, R.id.pending_amount2),
            Triple(R.id.pending_row3, R.id.pending_name3, R.id.pending_amount3),
        )
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.widget_pending)
            val total = widgetData.getString("pending_total", null)
            views.setTextViewText(R.id.pending_total, total ?: "")
            views.setTextViewText(
                R.id.pending_subtitle,
                widgetData.getString("pending_subtitle", "Abre Wallet para cargar tus cobros"),
            )
            rows.forEachIndexed { i, (row, name, amount) ->
                val n = widgetData.getString("pending_name${i + 1}", null)
                if (n == null) {
                    views.setViewVisibility(row, View.GONE)
                } else {
                    views.setViewVisibility(row, View.VISIBLE)
                    views.setTextViewText(name, n)
                    views.setTextViewText(amount, widgetData.getString("pending_amount${i + 1}", ""))
                }
            }
            val more = widgetData.getString("pending_more", null)
            views.setViewVisibility(R.id.pending_more, if (more == null) View.GONE else View.VISIBLE)
            if (more != null) views.setTextViewText(R.id.pending_more, more)
            views.setOnClickPendingIntent(
                R.id.widget_pending_root,
                HomeWidgetLaunchIntent.getActivity(
                    context, MainActivity::class.java, Uri.parse("wallet://pending")
                ),
            )
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
