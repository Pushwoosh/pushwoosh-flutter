package com.pushwoosh.plugin;

import android.app.Activity;
import android.content.Intent;
import android.os.Handler;
import android.os.Looper;
import android.text.TextUtils;
import android.util.Log;
import com.pushwoosh.internal.utils.PWLog;

import androidx.annotation.NonNull;

import com.pushwoosh.Pushwoosh;
import com.pushwoosh.badge.PushwooshBadge;
import com.pushwoosh.RegisterForPushNotificationsResultData;
import com.pushwoosh.exception.GetTagsException;
import com.pushwoosh.exception.PushwooshException;
import com.pushwoosh.exception.RegisterForPushNotificationsException;
import com.pushwoosh.exception.SetUserException;
import com.pushwoosh.exception.SetEmailException;
import com.pushwoosh.exception.UnregisterForPushNotificationException;
import com.pushwoosh.function.Callback;
import com.pushwoosh.inapp.InAppManager;
import com.pushwoosh.inapp.ui.PushwooshInAppUi;
import com.pushwoosh.notification.PushwooshNotificationSettings;
import com.pushwoosh.tags.Tags;
import com.pushwoosh.tags.TagsBundle;

import org.json.JSONArray;
import org.json.JSONObject;

import java.lang.IllegalStateException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;
import io.flutter.plugin.common.PluginRegistry;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;

public class PushwooshPlugin implements MethodCallHandler, PluginRegistry.NewIntentListener, FlutterPlugin, ActivityAware {
    public static boolean listen;
    public static boolean showForegroundPush = true;
    public static MethodChannel channel;
    public static EventChannel receiveChannel;
    public static EventChannel acceptChannel;
    public static EventChannel openChannel;
    public static StreamHandler receiveHandler = new StreamHandler();
    public static StreamHandler acceptHandler = new StreamHandler();
    public static DeepLinkStreamHandler openHandler = new DeepLinkStreamHandler();
    public static BinaryMessenger messenger;
    public static ActivityPluginBinding activityPluginBinding;
    public static PushwooshPlugin pluginInstance;

    // Per instance: the static above is whatever engine attached last, not the one this engine has.
    private ActivityPluginBinding ownActivityPluginBinding;

    public static String cachedDeepLink;

    // JavaScript interface variables
    private static final Map<String, FlutterJavaScriptInterface> jsInterfaces = new ConcurrentHashMap<>();
    public static EventChannel jsInterfaceChannel;
    // volatile: sendJavaScriptInterfaceCall reads this off the main looper.
    public static volatile EventChannel.EventSink jsInterfaceEventSink;

    private void onAttachedToEngine(BinaryMessenger messenger) {
        PushwooshPlugin.messenger = messenger;

        PushwooshPlugin.channel = new MethodChannel(messenger, "pushwoosh");
        PushwooshPlugin.channel.setMethodCallHandler(new PushwooshPlugin());

        PushwooshPlugin.receiveChannel = new EventChannel(messenger, "pushwoosh/receive");
        PushwooshPlugin.acceptChannel = new EventChannel(messenger, "pushwoosh/accept");
        PushwooshPlugin.openChannel = new EventChannel(messenger, "pushwoosh/deeplink");
        PushwooshPlugin.jsInterfaceChannel = new EventChannel(messenger, "pushwoosh/jsinterface");

        PushwooshPlugin.receiveChannel.setStreamHandler(receiveHandler);
        PushwooshPlugin.acceptChannel.setStreamHandler(acceptHandler);
        PushwooshPlugin.openChannel.setStreamHandler(openHandler);
        
        // Set JavaScript interface stream handler
        PushwooshPlugin.jsInterfaceChannel.setStreamHandler(new EventChannel.StreamHandler() {
            @Override
            public void onListen(Object arguments, EventChannel.EventSink events) {
                jsInterfaceEventSink = events;
            }

            @Override
            public void onCancel(Object arguments) {
                jsInterfaceEventSink = null;
            }
        });
    }

    private static void handleCachedLinkIntent(PushwooshPlugin instance, Activity activity) {
        if (activity != null && activity.getIntent() != null) {
            instance.handleIntent(activity.getIntent());
        }
        if (cachedDeepLink != null) {
            forwardDeepLinkToFlutter(cachedDeepLink);
            cachedDeepLink = null;
        }
    }


    @Override
    public void onAttachedToEngine(FlutterPluginBinding binding) {
        pluginInstance = new PushwooshPlugin();
        pluginInstance.onAttachedToEngine(binding.getBinaryMessenger());
        if (activityPluginBinding != null) {
            PushwooshPlugin.handleCachedLinkIntent(pluginInstance, activityPluginBinding.getActivity());
        }
    }

    @Override
    public void onDetachedFromEngine(FlutterPluginBinding binding) {
        if (PushwooshPlugin.channel != null) {
            PushwooshPlugin.channel.setMethodCallHandler(null);
            PushwooshPlugin.channel = null;
        }
        if (PushwooshPlugin.receiveChannel != null) {
            PushwooshPlugin.receiveChannel.setStreamHandler(null);
            PushwooshPlugin.receiveChannel = null;
        }
        if (PushwooshPlugin.acceptChannel != null) {
            PushwooshPlugin.acceptChannel.setStreamHandler(null);
            PushwooshPlugin.acceptChannel = null;
        }
        if (PushwooshPlugin.openChannel != null) {
            PushwooshPlugin.openChannel.setStreamHandler(null);
            PushwooshPlugin.openChannel = null;
        }
        if (PushwooshPlugin.jsInterfaceChannel != null) {
            PushwooshPlugin.jsInterfaceChannel.setStreamHandler(null);
            PushwooshPlugin.jsInterfaceChannel = null;
        }

        PushwooshPlugin.receiveHandler.onCancel(null);
        PushwooshPlugin.acceptHandler.onCancel(null);
        PushwooshPlugin.openHandler.onCancel(null);
        // The js interface stream handler is anonymous, so its onCancel is unreachable from here.
        PushwooshPlugin.jsInterfaceEventSink = null;

        PushwooshPlugin.pluginInstance = null;
        PushwooshPlugin.messenger = null;
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
        activityPluginBinding = binding;
        ownActivityPluginBinding = binding;
        // Neither the listener nor the binding may come from a static: another engine nulls or retargets those.
        binding.addOnNewIntentListener(this);
        handleIntent(binding.getActivity().getIntent());
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity();
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
        onAttachedToActivity(binding);
    }

    @Override
    public void onDetachedFromActivity() {
        if (ownActivityPluginBinding != null) {
            ownActivityPluginBinding.removeOnNewIntentListener(this);
            // Only our own binding may be cleared from the static; another engine's is still live.
            if (activityPluginBinding == ownActivityPluginBinding) {
                activityPluginBinding = null;
            }
            ownActivityPluginBinding = null;
        }
    }

    @Override
    public void onMethodCall(MethodCall call, Result result) {
        Pushwoosh pushwooshInstance = Pushwoosh.getInstance();
        switch (call.method) {
            case "getPlatformVersion":
                result.success("Android " + android.os.Build.VERSION.RELEASE);
                break;
            case "initialize":
                initialize(call, pushwooshInstance);
                break;
            case "enableHuaweiNotifications":
                enableHuaweiNotifications();
                break;
            case "getInstance":
                result.success(pushwooshInstance);
                break;
            case "registerForPushNotifications":
                registerForPushNotifications(call, result);
                break;
            case "unregisterForPushNotifications":
                unregisterForPushNotifications(call, result);
                break;
            case "getPushToken":
                result.success(pushwooshInstance.getPushToken());
                break;
            case "getHWID":
                result.success(pushwooshInstance.getHwid());
                break;
            case "setTags":
                setTags(call, result);
                break;
            case "getTags":
                getTags(call, result);
                break;
            case "startListening":
                PushwooshPlugin.listen = true;
                break;
            case "setShowForegroundPush":
                setShowForegroundPush(call);
                break;
            case "showForegroundAlert":
                showForegroundAlert(call, result);
                break;
            case "postEvent":
                postEvent(call, result);
                break;
            case "setMultiNotificationMode":
                setMultiNotificationMode(call);
                break;
            case "setUserId":
                setUserId(call, result);
                break;
            case "setAppCode":
                setAppCode(call, result);
                break;
            case "getAppCode":
                getAppCode(result);
                break;
            case "presentInApp":
                presentInApp(call, result);
                break;
            case "setLanguage":
                setLanguage(call, result);
                break;
            case "setEmail":
                setEmail(call, result);
                break;
            case "setEmails":
                setEmails(call, result);
                break;
            case "setUserEmails":
                setUserEmails(call, result);
                break;
            case "addToApplicationIconBadgeNumber":
                addToApplicationIconBadgeNumber(call, result);
                break;
            case "setApplicationIconBadgeNumber":
                setApplicationIconBadgeNumber(call, result);
                break;
            case "getApplicationIconBadgeNumber":
                result.success(PushwooshBadge.getBadgeNumber());
                break;
            case "registerSmsNumber":
                registerSmsNumber(call, result);
                break;
            case "registerWhatsappNumber":
                registerWhatsappNumber(call, result);
                break;
            case "startServerCommunication":
                startServerCommunication();
                break;
            case "stopServerCommunication":
                stopServerCommunication();
                break;
            case "addJavascriptInterface":
                handleAddJavascriptInterface(call, result);
                break;
            case "removeJavascriptInterface":
                handleRemoveJavascriptInterface(call, result);
                break;
            case "sendJavaScriptResponse":
                handleSendJavaScriptResponse(call, result);
                break;
            case "defaultSetup":
            case "defaultStart":
            case "startLiveActivityWithToken":
            case "stopLiveActivity":
                // Live Activities are iOS-only; the shared Dart API must still complete on Android
                result.success(null);
                break;
            default:
                result.notImplemented();
                break;
        }
    }


    @Override
    public boolean onNewIntent(Intent intent) {
        handleIntent(intent);
        return false;
    }

    private void handleIntent(Intent intent) {
        // An add-to-app host may hand the plugin an activity whose getIntent() is null.
        if (intent == null) {
            return;
        }
        String action = intent.getAction();
        String url = intent.getDataString();

        if (Intent.ACTION_VIEW.equals(action)) {
            forwardDeepLinkToFlutter(url);
        }
    }

    private static void forwardDeepLinkToFlutter(final String deepLink) {
        if (TextUtils.isEmpty(deepLink)) {
            return;
        }
        final DeepLinkStreamHandler openHandler = PushwooshPlugin.openHandler;
        if (openHandler != null) {
            Handler handler = new Handler(Looper.getMainLooper());
            handler.post(new Runnable() {
                @Override
                public void run() {
                    openHandler.sendDeepLink(deepLink);
                }
            });
        } else {
            cachedDeepLink = deepLink;
        }
    }

    public static void onMessageReceived(final Map<String, Object> map, final boolean fromBackground) {
        final StreamHandler receiveHandler = PushwooshPlugin.receiveHandler;
        if (receiveHandler != null) {
            Handler handler = new Handler(Looper.getMainLooper());
            handler.post(new Runnable() {
                public void run() {
                    receiveHandler.sendEvent(map, fromBackground);
                }
            });
        }
    }

    public static void onMessageAccepted(final Map<String, Object> map, final boolean fromBackground) {
        final StreamHandler acceptHandler = PushwooshPlugin.acceptHandler;
        if (acceptHandler != null) {
            Handler handler = new Handler(Looper.getMainLooper());
            handler.post(new Runnable() {
                public void run() {
                    acceptHandler.sendEvent(map, fromBackground);
                }
            });
        }
    }

    public static void callToFlutter(String methode, Map<String, Object> arg) {
        MethodChannel channel = PushwooshPlugin.channel;
        boolean listen = PushwooshPlugin.listen;
        if (channel != null && listen) {
            channel.invokeMethod(methode, arg);
        }
    }

    private void registerForPushNotifications(MethodCall call, final Result result) {
        final SafeResult safeResult = new SafeResult(result);

        Pushwoosh.getInstance().registerForPushNotifications(new Callback<RegisterForPushNotificationsResultData, RegisterForPushNotificationsException>() {
            @Override
            public void process(com.pushwoosh.function.Result<RegisterForPushNotificationsResultData, RegisterForPushNotificationsException> resultRequest) {
                try {
                    if (resultRequest.isSuccess() && resultRequest.getData() != null) {
                        safeResult.success(resultRequest.getData().getToken());
                    } else {
                        sendResultException(safeResult, resultRequest.getException());
                    }
                } catch (Exception e) {
                    sendResultException(safeResult, e);
                }
            }
        });
    }

    private void sendResultException(Result result, Exception e) {
        if (e == null || result == null) {
            return;
        }
        String message = e.getMessage();
        PWLog.error("PushwooshPlugin", "Error: " + message, e);
        result.error(e.getClass().getSimpleName(), message, Log.getStackTraceString(e));
    }

    private void unregisterForPushNotifications(MethodCall call, final Result result) {
        final SafeResult safeResult = new SafeResult(result);

        Pushwoosh.getInstance().unregisterForPushNotifications(new Callback<String, UnregisterForPushNotificationException>() {
            @Override
            public void process(com.pushwoosh.function.Result<String, UnregisterForPushNotificationException> resultRequest) {
                try {
                    if (resultRequest.isSuccess()) {
                        safeResult.success(resultRequest.getData());
                    } else {
                        sendResultException(safeResult, resultRequest.getException());
                    }
                } catch (Exception e) {
                    sendResultException(safeResult, e);
                }
            }
        });
    }

    private void getTags(MethodCall call, final Result result) {
        final SafeResult safeResult = new SafeResult(result);

        Pushwoosh.getInstance().getTags(new Callback<TagsBundle, GetTagsException>() {
            @Override
            public void process(com.pushwoosh.function.Result<TagsBundle, GetTagsException> resultRequest) {
                try {
                    if (resultRequest.isSuccess()) {
                        TagsBundle data = resultRequest.getData();
                        Map<String, Object> map = data != null ? data.getMap() : null;
                        Map<String, Object> mapParsed = new HashMap<>();
                        if (map != null) {
                            Iterator it = map.entrySet().iterator();
                            while (it.hasNext()) {
                                Map.Entry pair = (Map.Entry)it.next();
                                if (pair.getValue() instanceof JSONArray) {
                                    Object value = data.getList((String) pair.getKey());
                                    if (value != null) {
                                        mapParsed.put((String) pair.getKey(), value);
                                    }
                                } else {
                                    mapParsed.put((String) pair.getKey(), pair.getValue());
                                }
                            }
                            safeResult.success(mapParsed);
                        } else {
                            sendResultException(safeResult, new GetTagsException("No tags were received from server"));
                        }
                    } else {
                        sendResultException(safeResult, resultRequest.getException());
                    }
                } catch (Exception e) {
                    sendResultException(safeResult, e);
                }
            }
        });
    }

    private void setTags(MethodCall call, final Result result) {
        final SafeResult safeResult = new SafeResult(result);

        Map<String, String> map = call.argument("tags");
        if (map == null) {
            sendResultException(safeResult, new IllegalArgumentException("Tags argument is missing or invalid"));
            return;
        }
        JSONObject json = new JSONObject(map);
        Pushwoosh.getInstance().setTags(Tags.fromJson(json), new Callback<Void, PushwooshException>() {
            @Override
            public void process(com.pushwoosh.function.Result<Void, PushwooshException> resultRequest) {
                try {
                    if (resultRequest.isSuccess()) {
                        safeResult.success(null);
                    } else {
                        sendResultException(safeResult, resultRequest.getException());
                    }
                } catch (IllegalStateException e) {
                    sendResultException(safeResult, e);
                }
            }
        });
    }

    private void showForegroundAlert(MethodCall call, Result result) {
        if (call.arguments == null) {
            result.success(showForegroundPush);
        } else {
            showForegroundPush = (Boolean) call.arguments;
        }
    }

    @SuppressWarnings("unchecked")
    private void postEvent(MethodCall call, Result result) {
        final SafeResult safeResult = new SafeResult(result);

        try {
            List<Object> args = call.arguments();
            if (args == null || args.size() < 2) {
                sendResultException(safeResult, new IllegalArgumentException("Invalid arguments for postEvent"));
                return;
            }
            String method = (String) args.get(0);
            Map<String, Object> map = (Map<String, Object>) args.get(1);
            if (method == null || map == null) {
                sendResultException(safeResult, new IllegalArgumentException("Method or event data missing"));
                return;
            }

            JSONObject jsonObject = new JSONObject(map);
            InAppManager.getInstance().postEvent(method, Tags.fromJson(jsonObject));
            safeResult.success(null);
        } catch (Exception e) {
            sendResultException(safeResult, e);
        }
    }

    private void setMultiNotificationMode(MethodCall call) {
        Object on = call.argument("on");
        if (on instanceof Boolean) {
            PushwooshNotificationSettings.setMultiNotificationMode((Boolean) on);
        }
    }

    private void setUserId(MethodCall call, Result result) {
        try {
            Pushwoosh.getInstance().setUserId((String) call.argument("userId"));
            result.success(null);
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void setAppCode(MethodCall call, Result result) {
        try {
            Pushwoosh.getInstance().setAppId((String) call.argument("appCode"), (String) call.argument("baseUrl"));
            result.success(null);
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void getAppCode(Result result) {
        try {
            // Android returns "" when no app code is set, iOS returns nil: normalize to one contract.
            String appCode = Pushwoosh.getInstance().getApplicationCode();
            result.success(TextUtils.isEmpty(appCode) ? null : appCode);
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    /**
     * Presents a native in-app from a config map. The module handles threading and image
     * prefetch itself, and swallows an unparseable config into a logged no-op — so a
     * successful result here means "handed over", not "shown on screen".
     */
    private void presentInApp(MethodCall call, Result result) {
        try {
            Object arguments = call.arguments;
            if (!(arguments instanceof Map)) {
                result.error("presentInApp", "config must be a map", null);
                return;
            }
            @SuppressWarnings("unchecked")
            Map<String, Object> config = (Map<String, Object>) arguments;
            PushwooshInAppUi.present(config);
            result.success(null);
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void setLanguage(MethodCall call, Result result) {
        try {
            Pushwoosh.getInstance().setLanguage((String) call.argument("language"));
            result.success(null);
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void setEmail(MethodCall call, Result result) {
        try {
            String email = (String) call.argument("email");
            Pushwoosh.getInstance().setEmail(email, new Callback<Boolean, SetEmailException>() {
                @Override
                public void process(com.pushwoosh.function.Result<Boolean, SetEmailException> resultRequest) {
                    if (resultRequest.isSuccess()) {
                        result.success(null);
                    } else {
                        sendResultException(result, resultRequest.getException());
                    }
                }
            });
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void setEmails(MethodCall call, Result result) {
        try {
            List<String> emails = (List<String>) call.argument("emails");
            Pushwoosh.getInstance().setEmail(emails, new Callback<Boolean, SetEmailException>() {
                @Override
                public void process(com.pushwoosh.function.Result<Boolean, SetEmailException> resultRequest) {
                    if (resultRequest.isSuccess()) {
                        result.success(null);
                    } else {
                        sendResultException(result, resultRequest.getException());
                    }
                }
            });
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void setUserEmails(MethodCall call, Result result) {
        try {
            String userId = (String) call.argument("userId");
            List<String> emails = (List<String>) call.argument("emails");
            Pushwoosh.getInstance().setUser(userId, emails, new Callback<Boolean, SetUserException>() {
                @Override
                public void process(com.pushwoosh.function.Result<Boolean, SetUserException> resultRequest) {
                    if (resultRequest.isSuccess()) {
                        result.success(null);
                    } else {
                        sendResultException(result, resultRequest.getException());
                    }
                }
            });
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void registerSmsNumber(MethodCall call, Result result) {
        try {
            Pushwoosh.getInstance().registerSMSNumber((String) call.argument("number"));
            result.success(null);
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void registerWhatsappNumber(MethodCall call, Result result) {
        try {
            Pushwoosh.getInstance().registerWhatsappNumber((String) call.argument("number"));
            result.success(null);
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void startServerCommunication() {
        Pushwoosh.getInstance().startServerCommunication();
    }

    private void stopServerCommunication() {
        Pushwoosh.getInstance().stopServerCommunication();
    }

    private void setApplicationIconBadgeNumber(MethodCall call, Result result) {
        try {
            PushwooshBadge.setBadgeNumber((int) call.argument("badges"));
            result.success(null);
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void addToApplicationIconBadgeNumber(MethodCall call, Result result) {
        try {
            PushwooshBadge.addBadgeNumber((int) call.argument("badges"));
            result.success(null);
        } catch (Exception e) {
            sendResultException(result, e);
        }
    }

    private void initialize(MethodCall call, Pushwoosh pushwooshInstance) {
        String appId = call.argument("app_id");
        if (appId == null) {
            return;
        }
        String baseUrl = call.argument("base_url");
        if (baseUrl != null) {
            pushwooshInstance.setAppId(appId, baseUrl);
        } else {
            pushwooshInstance.setAppId(appId);
        }
    }

    private void enableHuaweiNotifications() {
        Pushwoosh.getInstance().enableHuaweiPushNotifications();
    }

    private void setShowForegroundPush(MethodCall call) {
        if (call.argument("show_foreground_push") instanceof Boolean) {
            PushwooshPlugin.showForegroundPush =
                    call.argument("show_foreground_push");
        } else {
            PushwooshPlugin.showForegroundPush = false;
        }
    }

    // JavaScript Interface Methods
    private void handleAddJavascriptInterface(MethodCall call, Result result) {
        try {
            String interfaceName = call.argument("interfaceName");
            List<String> methodNames = call.argument("methodNames");
            
            if (interfaceName == null || methodNames == null) {
                result.error("INVALID_ARGUMENTS", "Interface name and method names are required", null);
                return;
            }

            FlutterJavaScriptInterface jsInterface = new FlutterJavaScriptInterface(interfaceName, methodNames);
            jsInterfaces.put(interfaceName, jsInterface);
            
            InAppManager.getInstance().addJavascriptInterface(jsInterface, interfaceName);
            
            result.success(null);
        } catch (Exception e) {
            result.error("ADD_JS_INTERFACE_ERROR", e.getMessage(), null);
        }
    }

    private void handleRemoveJavascriptInterface(MethodCall call, Result result) {
        try {
            String interfaceName = call.argument("interfaceName");
            
            if (interfaceName == null) {
                result.error("INVALID_ARGUMENTS", "Interface name is required", null);
                return;
            }

            jsInterfaces.remove(interfaceName);
            InAppManager.getInstance().removeJavascriptInterface(interfaceName);
            
            result.success(null);
        } catch (Exception e) {
            result.error("REMOVE_JS_INTERFACE_ERROR", e.getMessage(), null);
        }
    }

    private void handleSendJavaScriptResponse(MethodCall call, Result result) {
        try {
            String callbackId = call.argument("callbackId");
            Boolean success = call.argument("success");
            Object data = call.argument("data");
            String error = call.argument("error");
            
            if (callbackId == null || success == null) {
                result.error("INVALID_ARGUMENTS", "Callback ID and success flag are required", null);
                return;
            }

            FlutterJavaScriptInterface.sendResponse(callbackId, success, data, error);
            
            result.success(null);
        } catch (Exception e) {
            result.error("SEND_JS_RESPONSE_ERROR", e.getMessage(), null);
        }
    }

    // Static method to send events to Flutter
    public static void sendJavaScriptInterfaceCall(Map<String, Object> callData) {
        if (jsInterfaceEventSink != null) {
            new Handler(Looper.getMainLooper()).post(() -> {
                // Re-read: the check above ran on another thread, onCancel may have nulled it since.
                EventChannel.EventSink sink = jsInterfaceEventSink;
                if (sink != null) {
                    sink.success(callData);
                }
            });
        }
    }


    private static class StreamHandler implements EventChannel.StreamHandler {
        private EventChannel.EventSink events;
        private Map<String, Object> startPushNotification;

        private void sendEvent(Map<String, Object> map, boolean fromBackground) {
            if (events != null) {
                events.success(convertMap(map, fromBackground));
            } else {
                //flutter app is not initialized yet, so save push notification, we send it to listener later
                startPushNotification = map;
            }
        }

        private Map<String, Object> convertMap(Map<String, Object> map, boolean fromBackground) {
            HashMap<String, Object> mapForFlutter = new HashMap<>();
            Object title = map.get("title");
            mapForFlutter.put("title", title == null ? "" : title);
            Object body = map.get("body");
            mapForFlutter.put("message", body == null ? "" : body);
            Object customData = map.get("userdata");
            mapForFlutter.put("customData", customData == null ? new HashMap<String, Object>() : customData);
            mapForFlutter.put("fromBackground", fromBackground);
            mapForFlutter.put("payload", map);
            return mapForFlutter;
        }

        @Override
        public void onListen(Object arguments, EventChannel.EventSink events) {
            this.events = events;

            if (startPushNotification != null) {
                sendEvent(startPushNotification, true);
                startPushNotification = null;
            }
        }

        @Override
        public void onCancel(Object arguments) {
            this.events = null;
        }
    }

    private static class DeepLinkStreamHandler implements EventChannel.StreamHandler {
        private EventChannel.EventSink events;
        private String cachedDeepLink;

        @Override
        public void onListen(Object arguments, EventChannel.EventSink events) {
            this.events = events;
            if (cachedDeepLink != null) {
                events.success(cachedDeepLink);
                cachedDeepLink = null;
            }
        }

        @Override
        public void onCancel(Object arguments) {
            this.events = null;
        }

        private void sendDeepLink(String deepLink) {
            if (events != null) {
                events.success(deepLink);
            } else {
                //flutter app is not initialized yet, caching deep link to send it later
                cachedDeepLink = deepLink;
            }
        }
    }

    private class SafeResult implements MethodChannel.Result {
        private boolean isSubmitted = false;
        private final MethodChannel.Result delegate;

        public SafeResult(MethodChannel.Result delegate) {
            this.delegate = delegate;
        }

        @Override
        public synchronized void success(Object data) {
            if (!isSubmitted) {
                isSubmitted = true;
                delegate.success(data);
            }
        }

        @Override
        public synchronized void error(String errorCode, String errorMessage, Object errorDetails) {
            if (!isSubmitted) {
                isSubmitted = true;
                delegate.error(errorCode, errorMessage, errorDetails);
            }
        }

        @Override
        public synchronized void notImplemented() {
            if (!isSubmitted) {
                isSubmitted = true;
                delegate.notImplemented();
            }
        }
    }
}
