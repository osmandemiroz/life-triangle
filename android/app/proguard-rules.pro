# kotlinx.serialization keeps its own generated serializers; ARCore ships consumer rules.
-keepattributes *Annotation*, InnerClasses

# The advertising ID library is left out on purpose. RevenueCat only uses it when an app asks it to
# collect device identifiers, and this app never does.
-dontwarn com.google.android.gms.ads.identifier.AdvertisingIdClient$Info
-dontwarn com.google.android.gms.ads.identifier.AdvertisingIdClient
