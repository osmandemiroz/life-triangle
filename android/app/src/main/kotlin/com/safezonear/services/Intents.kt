package com.safezonear.services

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import androidx.core.content.FileProvider
import com.safezonear.BuildConfig
import com.safezonear.data.EmergencyContact
import java.io.File

/** The activity a composable runs in. */
tailrec fun Context.findActivity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.findActivity()
    else -> null
}

/** Opens another app; returns false when none can handle it. */
fun Context.open(intent: Intent): Boolean = try {
    startActivity(if (findActivity() == null) intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) else intent)
    true
} catch (_: ActivityNotFoundException) {
    false
} catch (_: SecurityException) {
    false
}

fun Context.openLink(url: String): Boolean = open(Intent(Intent.ACTION_VIEW, Uri.parse(url)))

/** Opens the dialer with the number filled in. The user places the call. */
fun Context.dial(uri: Uri): Boolean = open(Intent(Intent.ACTION_DIAL, uri))

/** Opens the user's messages app with the text ready for everyone in the plan. The user sends it. */
fun Context.composeText(contacts: List<EmergencyContact>, body: String): Boolean {
    val numbers = contacts.map { it.dialableNumber }.filter { it.isNotEmpty() }.joinToString(";")
    return open(Intent(Intent.ACTION_SENDTO, Uri.fromParts("smsto", numbers, null)).putExtra("sms_body", body))
}

fun Context.shareText(text: String, link: String? = null): Boolean =
    open(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, listOfNotNull(text, link).joinToString("\n")), null))

fun Context.sharePdf(file: File, title: String): Boolean {
    val uri = FileProvider.getUriForFile(this, "${BuildConfig.APPLICATION_ID}.files", file)
    val send = Intent(Intent.ACTION_SEND).setType("application/pdf").putExtra(Intent.EXTRA_STREAM, uri).putExtra(Intent.EXTRA_SUBJECT, title).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    send.clipData = android.content.ClipData.newRawUri(title, uri)
    return open(Intent.createChooser(send, title).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
}

fun Context.openAppSettings(): Boolean = open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)))
