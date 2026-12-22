package com.safezonear

import android.content.Context
import android.icu.lang.UCharacter
import android.icu.util.ULocale
import android.text.TextUtils
import android.view.View
import androidx.annotation.PluralsRes
import androidx.annotation.StringRes
import java.util.Locale

/**
 * Localized text for the plain model types, which have no `Context` of their own.
 *
 * Unit tests run without Android resources, so until [attach] is called every lookup returns a
 * stable placeholder instead of crashing.
 */
object L10n {
    @Volatile
    private var context: Context? = null

    fun attach(context: Context) {
        this.context = context
    }

    val isAttached: Boolean get() = context != null

    val locale: Locale
        get() = context?.resources?.configuration?.locales?.get(0) ?: Locale.getDefault()

    /** Capitals for small labels. ICU also drops the accents Greek capitals don't take. */
    fun uppercase(text: String): String = if (isAttached) UCharacter.toUpperCase(ULocale.forLocale(locale), text) else text.uppercase(locale)

    val isRtl: Boolean get() = TextUtils.getLayoutDirectionFromLocale(locale) == View.LAYOUT_DIRECTION_RTL

    fun string(@StringRes id: Int, vararg args: Any): String {
        val resources = context?.resources ?: return "string/$id" + args.joinToString("") { " $it" }
        return if (args.isEmpty()) resources.getString(id) else resources.getString(id, *args)
    }

    fun plural(@PluralsRes id: Int, count: Int, vararg args: Any): String =
        context?.resources?.getQuantityString(id, count, *args) ?: ("plurals/$id" + args.joinToString("") { " $it" })
}

/** The app's text in the user's language. */
fun tr(@StringRes id: Int, vararg args: Any): String = L10n.string(id, *args)

/** Text that changes with a count, which is its first number. */
fun trn(@PluralsRes id: Int, vararg args: Any): String = L10n.plural(id, args.firstNotNullOf { it as? Int }, *args)
