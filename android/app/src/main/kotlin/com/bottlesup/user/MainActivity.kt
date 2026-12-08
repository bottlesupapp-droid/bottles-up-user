package com.bottlesup.user

import com.google.android.play.agesignals.AgeSignalsAccessRequest
import com.google.android.play.agesignals.AgeSignalsManagerFactory
import com.google.android.play.agesignals.AgeSignalsRequest
import com.google.android.play.agesignals.model.AgeSignalsStatus
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.btlup.pop/age_signal").setMethodCallHandler { call, result ->
            val minimumAge = call.argument<Int>("minimumAge")
            if (call.method == "ask" && minimumAge != null) askAge(minimumAge, result) else result.notImplemented()
        }
    }

    // "Is this person at least this old?", answered by Google Play (Play Age Signals) for lib/core/age/age_signal.dart.
    // Only the answer goes to the app. Google's terms allow it to be used for age-appropriate access and nothing else.
    private fun askAge(minimumAge: Int, result: MethodChannel.Result) {
        val manager = AgeSignalsManagerFactory.create(applicationContext)
        manager.requestAgeSignalsAccess(AgeSignalsAccessRequest.builder().setActivity(this).build())
            .addOnSuccessListener { access ->
                if (access.ageSignalsStatus() != AgeSignalsStatus.SHARED) {
                    result.success("notShared")
                } else {
                    manager.checkAgeSignals(AgeSignalsRequest.builder().build())
                        .addOnSuccessListener { signals ->
                            val lower: Int? = signals.ageLower()
                            result.success(if (lower == null) "notShared" else if (lower >= minimumAge) "adult" else "underage")
                        }
                        .addOnFailureListener { result.success("unavailable") }
                }
            }
            .addOnFailureListener { result.success("unavailable") }
    }
}
