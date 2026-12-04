package com.mgo.merchant

import com.razorpay.Checkout
import com.razorpay.PaymentData
import com.razorpay.PaymentResultWithDataListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * Also opens Razorpay, offered beside Google Play billing. It is called only
 * after the merchant picks it on Google Play's choice screen.
 */
class MainActivity : FlutterActivity(), PaymentResultWithDataListener {
    private var waiting: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.mgo.merchant/razorpay")
            .setMethodCallHandler { call, result ->
                if (call.method != "pay") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (waiting != null) {
                    result.error("busy", "A payment is already open.", null)
                    return@setMethodCallHandler
                }
                waiting = result
                try {
                    val options = JSONObject()
                        .put("name", "My Gold Online")
                        .put("description", call.argument<String>("description"))
                        .put("order_id", call.argument<String>("orderId"))
                        .put("amount", call.argument<Int>("amount"))
                        .put("currency", call.argument<String>("currency"))
                        .put("prefill", JSONObject().put("contact", call.argument<String>("phone")))
                    Checkout().apply { setKeyID(call.argument<String>("keyId")!!) }
                        .open(this, options)
                } catch (error: Exception) {
                    waiting = null
                    result.error("failed", error.message, null)
                }
            }
    }

    override fun onPaymentSuccess(paymentId: String?, data: PaymentData?) {
        val result = waiting ?: return
        waiting = null
        val order = data?.orderId
        val signature = data?.signature
        if (paymentId == null || order == null || signature == null) {
            result.error("failed", "Razorpay returned no signature.", null)
        } else {
            result.success(
                mapOf("paymentId" to paymentId, "orderId" to order, "signature" to signature),
            )
        }
    }

    override fun onPaymentError(code: Int, response: String?, data: PaymentData?) {
        val result = waiting ?: return
        waiting = null
        // Closing the screen is not a failure.
        if (code == Checkout.PAYMENT_CANCELED) {
            result.success(null)
        } else {
            result.error("failed", response, null)
        }
    }
}
