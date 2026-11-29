package com.example.lingoforge_flutter

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/// ويدجت الشاشة الرئيسية: بيعرض كلمة النهاردة من تفضيلات
/// فلاتر المشتركة (المفتاح lf_widget_word اللي التطبيق بيكتبه)
/// والدوسة عليه بتفتح التطبيق.
class TodaysWordWidget : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray
    ) {
        for (id in ids) {
            val prefs = context.getSharedPreferences(
                "FlutterSharedPreferences", Context.MODE_PRIVATE
            )
            val word = prefs.getString("flutter.lf_widget_word", null)
                ?: "Open LingoForge to see today's word"
            val views = RemoteViews(context.packageName, R.layout.todays_word_widget)
            views.setTextViewText(R.id.widget_word, word)
            val intent = Intent(context, MainActivity::class.java)
            val pending = PendingIntent.getActivity(
                context, 0, intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            manager.updateAppWidget(id, views)
        }
    }
}
