package com.anilcancakir.magic_location

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The Android half of `magic_location`, on the channel of that name. What the
 * answers mean, and in which order they are asked, is decided in Dart.
 */
class MagicLocationPlugin :
    FlutterPlugin,
    ActivityAware,
    MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel

    private lateinit var permission: LocationPermission

    private lateinit var location: CurrentLocation

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        permission = LocationPermission(binding.applicationContext)
        location = CurrentLocation(binding.applicationContext)
        channel = MethodChannel(binding.binaryMessenger, "magic_location")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "isOn" -> result.success(location.isOn())
            "authorize" -> permission.authorize(result, call.argument<Boolean>("precise")!!)
            "status" -> result.success(permission.status())
            "lastFix" -> result.success(location.lastFix(call.argument<Boolean>("precise")!!))
            "fix" -> location.fix(result, call.argument<Boolean>("precise")!!)
            "cancel" -> {
                location.cancel()
                result.success(null)
            }
            "openSettings" -> result.success(permission.openSettings())
            else -> result.notImplemented()
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        location.cancel()
        // An engine destroyed in a configuration change never hears that its
        // activity is gone for good.
        permission.detach()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) = permission.attach(binding)

    override fun onDetachedFromActivityForConfigChanges() = permission.detachForConfigChange()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = permission.attach(binding)

    override fun onDetachedFromActivity() {
        location.cancel()
        permission.detach()
    }
}
