package com.safezonear.services

import com.revenuecat.purchases.EntitlementInfo
import com.revenuecat.purchases.Offering
import com.revenuecat.purchases.Package
import com.revenuecat.purchases.PeriodType
import com.revenuecat.purchases.models.Period
import com.safezonear.R
import com.safezonear.tr

/**
 * One way to buy SafeZone Pro. Google Play can't share an app's purchases with a family, so Android
 * offers the plans for one person only and leaves out the family ones sold on iOS.
 */
data class ProPlan(
    val id: String,
    val productId: String,
    val term: Term,
    /** The local price, e.g. "$29.99" or "₺1.499,99". */
    val price: String,
    val priceMicros: Long,
    /** The yearly price spread over twelve months, e.g. "$2.49". */
    val pricePerMonth: String? = null,
    /** Length of the free trial this person may start. Google Play only lists it to those who can. */
    val trialDays: Int? = null,
    val storePackage: Package? = null,
) {
    enum class Term {
        Annual, Monthly, Lifetime;

        val title: String
            get() = when (this) {
                Annual -> tr(R.string.annual)
                Monthly -> tr(R.string.monthly)
                Lifetime -> tr(R.string.lifetime)
            }

        companion object {
            /** The term an identifier names, for purchases made before this app version. */
            fun named(identifier: String): Term? = when {
                "monthly" in identifier -> Monthly
                "annual" in identifier || "yearly" in identifier -> Annual
                "lifetime" in identifier -> Lifetime
                else -> null
            }

            fun of(period: Period?): Term? = when {
                period == null -> Lifetime
                period.unit == Period.Unit.MONTH && period.value == 1 -> Monthly
                period.unit == Period.Unit.YEAR && period.value == 1 -> Annual
                else -> null
            }
        }
    }

    val trialDuration: String? get() = trialDays?.let(Format::days)

    /** What one payment buys, e.g. "$29.99/year". A lifetime plan is just its price. */
    val billedPrice: String
        get() = when (term) {
            Term.Annual -> tr(R.string.year, price)
            Term.Monthly -> tr(R.string.month, price)
            Term.Lifetime -> price
        }

    /** How much a year of this plan saves over twelve months of [monthly], or null when too small to mention. */
    fun savings(monthly: ProPlan?): Double? {
        if (term != Term.Annual || monthly?.term != Term.Monthly || monthly.priceMicros <= 0) return null
        return (1 - priceMicros.toDouble() / (monthly.priceMicros * 12)).takeIf { it >= 0.05 }
    }

    companion object {
        fun of(item: Package): ProPlan? {
            val product = item.product
            if (isFamily(item.identifier, product.id)) return null
            val term = Term.of(product.period) ?: return null
            val trial = product.subscriptionOptions?.freeTrial?.freePhase?.billingPeriod
            return ProPlan(
                id = item.identifier, productId = product.id, term = term,
                price = product.price.formatted, priceMicros = product.price.amountMicros,
                pricePerMonth = if (term == Term.Annual) product.pricePerMonth(com.safezonear.L10n.locale)?.formatted else null,
                trialDays = trial?.days, storePackage = item,
            )
        }

        private val Period.days: Int
            get() = value * when (unit) {
                Period.Unit.WEEK -> 7
                Period.Unit.MONTH -> 30
                Period.Unit.YEAR -> 365
                else -> 1
            }

        fun isFamily(packageId: String, productId: String) = packageId.startsWith("family") || "family" in productId

        /**
         * The offering whose packages are subscription plans: the current one once it has them, otherwise
         * the named one. The current offering still serves the original one-time unlock to old versions.
         */
        fun plansOffering(current: Offering?, named: Offering?): Offering? {
            fun hasSubscriptions(offering: Offering?) = offering?.availablePackages?.any { it.product.period != null } == true
            return when {
                hasSubscriptions(current) -> current
                hasSubscriptions(named) -> named
                else -> current ?: named
            }
        }

        /** US-priced plans for tests and screenshots, with no network. */
        val previews = listOf(
            ProPlan("\$rc_annual", "safezone_pro_annual", Term.Annual, "$29.99", 29_990_000, "$2.50", 7),
            ProPlan("\$rc_monthly", "safezone_pro_monthly", Term.Monthly, "$6.99", 6_990_000),
            ProPlan("\$rc_lifetime", "safezone_pro_lifetime_individual", Term.Lifetime, "$74.99", 74_990_000),
        )
    }
}

/** The plan behind an active SafeZone Pro. */
data class ProMembership(
    val term: ProPlan.Term?,
    val isTrial: Boolean = false,
    val willRenew: Boolean = false,
    /** When the current period ends. Null for lifetime purchases. */
    val expirationDate: Long? = null,
) {
    /** True for a subscription the person can manage or cancel. */
    val isManageable: Boolean get() = expirationDate != null

    companion object {
        fun of(entitlement: EntitlementInfo) = ProMembership(
            term = ProPlan.Term.named(listOfNotNull(entitlement.productIdentifier, entitlement.productPlanIdentifier).joinToString(" ")),
            isTrial = entitlement.periodType == PeriodType.TRIAL,
            willRenew = entitlement.willRenew,
            expirationDate = entitlement.expirationDate?.time,
        )
    }
}
