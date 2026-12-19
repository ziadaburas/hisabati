package com.own7x.hisabati

import android.accounts.Account
import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "hisabati/google_token"
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSilentToken" -> {
                        val email = call.argument<String>("email") ?: ""
                        val scopes = call.argument<List<String>>("scopes") ?: emptyList()
                        val clearOldToken = call.argument<String>("clearOldToken")

                        if (email.isEmpty() || scopes.isEmpty()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }

                        executor.execute {
                            val token = fetchTokenSilently(email, scopes, clearOldToken)
                            mainHandler.post {
                                result.success(token)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun fetchTokenSilently(
        email: String,
        scopes: List<String>,
        clearOldToken: String?
    ): String? {
        return try {
            val authUtilClass = Class.forName("com.google.android.gms.auth.GoogleAuthUtil")

            if (!clearOldToken.isNullOrEmpty()) {
                try {
                    val clearMethod = authUtilClass.getMethod(
                        "clearToken",
                        Context::class.java,
                        String::class.java
                    )
                    clearMethod.invoke(null, applicationContext, clearOldToken)
                } catch (_: Throwable) {
                }
            }

            val scopeString = "oauth2:${scopes.joinToString(" ")}"
            val account = Account(email, "com.google")
            val getTokenMethod = authUtilClass.getMethod(
                "getToken",
                Context::class.java,
                Account::class.java,
                String::class.java
            )
            getTokenMethod.invoke(null, applicationContext, account, scopeString) as? String
        } catch (_: Throwable) {
            null
        }
    }

    override fun onDestroy() {
        executor.shutdown()
        super.onDestroy()
    }
}
