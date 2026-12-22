package com.safezonear.services

import android.app.Activity
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.revenuecat.purchases.CustomerInfo
import com.revenuecat.purchases.LogLevel
import com.revenuecat.purchases.PurchaseParams
import com.revenuecat.purchases.Purchases
import com.revenuecat.purchases.PurchasesConfiguration
import com.revenuecat.purchases.PurchasesError
import com.revenuecat.purchases.PurchasesErrorCode
import com.revenuecat.purchases.PurchasesException
import com.revenuecat.purchases.PurchasesTransactionException
import com.revenuecat.purchases.awaitOfferings
import com.revenuecat.purchases.awaitPurchase
import com.revenuecat.purchases.awaitRestore
import com.revenuecat.purchases.getCustomerInfoWith
import com.revenuecat.purchases.interfaces.UpdatedCustomerInfoListener
import com.safezonear.BuildConfig
import com.safezonear.R
import com.safezonear.tr
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.launch

/** SafeZone Pro: which plans are on sale, buying them, and whether Pro is unlocked. */
class ProStore {
    enum class Activity { Idle, Purchasing, Restoring }

    var isPro: Boolean by mutableStateOf(false)
        private set

    /** The plan behind [isPro], when it's known. */
    var membership: ProMembership? by mutableStateOf(null)
        private set

    /** Every plan on sale, once prices have loaded. */
    var plans: List<ProPlan> by mutableStateOf(emptyList())
        private set
    var isLoadingPlans: Boolean by mutableStateOf(false)
        private set
    var activity: Activity by mutableStateOf(Activity.Idle)
        private set

    /** A problem to show the person, already in plain language. */
    var message: String? by mutableStateOf(null)

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    fun plan(term: ProPlan.Term): ProPlan? = plans.firstOrNull { it.term == term }

    /** The free trial to mention outside the Pro screen, e.g. "7 days", if this person can start one. */
    val featuredTrialDuration: String? get() = plan(ProPlan.Term.Annual)?.trialDuration

    /** Sets up purchases and follows the customer's plan. Call once at launch. */
    fun configure(context: Context) {
        val key = BuildConfig.REVENUECAT_KEY
        if (key.isEmpty() || Purchases.isConfigured) return
        Purchases.logLevel = if (BuildConfig.DEBUG) LogLevel.WARN else LogLevel.ERROR
        Purchases.configure(PurchasesConfiguration.Builder(context, key).build())
        Purchases.sharedInstance.updatedCustomerInfoListener = UpdatedCustomerInfoListener(::apply)
        // Answers from the copy saved on the phone first, so Pro works offline.
        Purchases.sharedInstance.getCustomerInfoWith(onError = { AppLog.purchases("Could not read the plan: ${it.code}") }, onSuccess = ::apply)
        scope.launch { loadPlans() }
    }

    /** Loads the plans and their prices, if they aren't loaded already. */
    suspend fun loadPlans() {
        if (!Purchases.isConfigured || plans.isNotEmpty() || isLoadingPlans) return
        isLoadingPlans = true
        try {
            val offerings = Purchases.sharedInstance.awaitOfferings()
            plans = ProPlan.plansOffering(offerings.current, offerings[PLANS_OFFERING])?.availablePackages.orEmpty().mapNotNull(ProPlan::of)
        } catch (error: PurchasesException) {
            AppLog.purchases("Could not load the plans", error)
        } finally {
            isLoadingPlans = false
        }
    }

    suspend fun purchase(plan: ProPlan, activity: android.app.Activity?) {
        val item = plan.storePackage
        if (!Purchases.isConfigured || item == null || activity == null) {
            message = tr(R.string.safezone_pro_isnt_available_right_now_check_your)
            return
        }
        if (this.activity != Activity.Idle) return
        message = null
        this.activity = Activity.Purchasing
        try {
            apply(Purchases.sharedInstance.awaitPurchase(PurchaseParams.Builder(activity, item).build()).customerInfo)
        } catch (error: PurchasesTransactionException) {
            if (!error.userCancelled) message = message(error.error)
        } finally {
            this.activity = Activity.Idle
        }
    }

    /** Restores purchases made on another device with the same Google Account. */
    suspend fun restore() {
        if (!Purchases.isConfigured || activity != Activity.Idle) return
        message = null
        activity = Activity.Restoring
        try {
            apply(Purchases.sharedInstance.awaitRestore())
            if (!isPro) message = tr(R.string.no_safezone_pro_purchase_was_found_for_this_goog)
        } catch (error: PurchasesException) {
            message = message(error.error)
        } finally {
            activity = Activity.Idle
        }
    }

    private fun apply(info: CustomerInfo) {
        val entitlement = info.entitlements[ENTITLEMENT]
        isPro = entitlement?.isActive == true
        membership = if (isPro) entitlement?.let(ProMembership::of) else null
    }

    private fun message(error: PurchasesError): String? = when (error.code) {
        PurchasesErrorCode.PurchaseCancelledError -> null
        PurchasesErrorCode.PaymentPendingError -> tr(R.string.your_purchase_is_waiting_for_approval_safezone_p)
        PurchasesErrorCode.NetworkError -> tr(R.string.youre_offline_connect_to_the_internet_and_try_ag)
        else -> {
            AppLog.purchases("Purchase failed: ${error.code}")
            tr(R.string.the_purchase_couldnt_be_completed_please_try_aga)
        }
    }

    /** Shows prices or an unlocked plan without a store, for tests and screenshots. */
    internal fun preview(plans: List<ProPlan> = ProPlan.previews, membership: ProMembership? = null) {
        this.plans = plans
        this.membership = membership
        isPro = membership != null
    }

    companion object {
        const val ENTITLEMENT = "life_triangle_pro"
        const val PLANS_OFFERING = "safezone_pro"
    }
}
