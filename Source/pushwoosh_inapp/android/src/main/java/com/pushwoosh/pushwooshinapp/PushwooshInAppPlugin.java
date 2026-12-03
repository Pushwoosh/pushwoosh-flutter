package com.pushwoosh.pushwooshinapp;

import android.content.Context;
import android.view.View;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;

import com.pushwoosh.inline.PushwooshInline;
import com.pushwoosh.inline.PushwooshInlineBanner;
import com.pushwoosh.inline.PushwooshInlineColorScheme;
import com.pushwoosh.inline.PushwooshInlineListener;
import com.pushwoosh.inline.PushwooshInlineListenerAdapter;
import com.pushwoosh.inline.PushwooshInlineView;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.StandardMessageCodec;
import io.flutter.plugin.platform.PlatformView;
import io.flutter.plugin.platform.PlatformViewFactory;

public class PushwooshInAppPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private static final String SLOT_VIEW_TYPE = "pushwoosh_inapp/inline_slot";

    private MethodChannel channel;
    private EventChannel events;
    private EventChannel.EventSink eventSink;
    private PushwooshInlineListener listener;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        BinaryMessenger messenger = binding.getBinaryMessenger();
        channel = new MethodChannel(messenger, "pushwoosh_inapp");
        channel.setMethodCallHandler(this);
        events = new EventChannel(messenger, "pushwoosh_inapp/inline_events");
        events.setStreamHandler(this);
        binding.getPlatformViewRegistry().registerViewFactory(SLOT_VIEW_TYPE, new InlineSlotFactory(messenger));
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        channel.setMethodCallHandler(null);
        events.setStreamHandler(null);
        onCancel(null);
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        String slotId = stringArgument(call, "slotId");
        String bannerId = stringArgument(call, "bannerId");
        switch (call.method) {
            case "requestSlots":
                List<String> slotIds = call.argument("slotIds");
                PushwooshInline.requestSlots(slotIds, error -> {
                    if (error == null) {
                        result.success(null);
                    } else {
                        result.error(String.valueOf(error.getCode()), error.getMessage(), null);
                    }
                });
                break;
            case "banner":
                result.success(bannerValue(PushwooshInline.getBanner(slotId)));
                break;
            case "trackShown":
                PushwooshInline.trackShown(slotId, bannerId);
                result.success(null);
                break;
            case "trackClick":
                PushwooshInline.trackClick(slotId, bannerId, call.argument("elementId"));
                result.success(null);
                break;
            case "dismiss":
                PushwooshInline.dismiss(slotId, bannerId);
                result.success(null);
                break;
            case "setColorScheme":
                PushwooshInline.setColorScheme(colorScheme(call.argument("colorScheme")));
                result.success(null);
                break;
            default:
                result.notImplemented();
        }
    }

    @Override
    public void onListen(Object arguments, EventChannel.EventSink sink) {
        eventSink = sink;
        listener = new PushwooshInlineListenerAdapter() {
            @Override
            public void onSlotUpdated(@NonNull String slotId, @Nullable PushwooshInlineBanner banner) {
                sendEvent("updated", slotId, banner, null);
            }

            @Override
            public void onSlotShown(@NonNull String slotId, @NonNull PushwooshInlineBanner banner) {
                sendEvent("shown", slotId, banner, null);
            }

            @Override
            public void onSlotClicked(@NonNull String slotId, @NonNull PushwooshInlineBanner banner, @Nullable String elementId) {
                sendEvent("clicked", slotId, banner, elementId);
            }

            @Override
            public void onSlotDismissed(@NonNull String slotId, @NonNull PushwooshInlineBanner banner) {
                sendEvent("dismissed", slotId, banner, null);
            }
        };
        PushwooshInline.setListener(listener);
    }

    @Override
    public void onCancel(Object arguments) {
        eventSink = null;
        if (listener != null && PushwooshInline.getListener() == listener) {
            PushwooshInline.setListener(null);
        }
        listener = null;
    }

    private void sendEvent(String event, String slotId, PushwooshInlineBanner banner, String elementId) {
        if (eventSink == null) {
            return;
        }
        Map<String, Object> value = new HashMap<>();
        value.put("event", event);
        value.put("slotId", slotId);
        value.put("banner", bannerValue(banner));
        value.put("elementId", elementId);
        eventSink.success(value);
    }

    private static Map<String, Object> bannerValue(PushwooshInlineBanner banner) {
        if (banner == null) {
            return null;
        }
        Map<String, Object> value = new HashMap<>();
        value.put("slotId", banner.getSlotId());
        value.put("bannerId", banner.getBannerId());
        value.put("version", banner.getVersion());
        value.put("format", banner.getFormat());
        value.put("html", banner.getHtml());
        value.put("payload", banner.getPayload());
        value.put("expireDate", banner.getExpireDate());
        value.put("isTest", banner.isTest());
        return value;
    }

    private static PushwooshInlineColorScheme colorScheme(String name) {
        if ("system".equals(name)) {
            return PushwooshInlineColorScheme.SYSTEM;
        }
        if ("light".equals(name)) {
            return PushwooshInlineColorScheme.LIGHT;
        }
        if ("dark".equals(name)) {
            return PushwooshInlineColorScheme.DARK;
        }
        return PushwooshInlineColorScheme.APP;
    }

    private static String stringArgument(MethodCall call, String key) {
        Object value = call.hasArgument(key) ? call.argument(key) : null;
        return value instanceof String ? (String) value : "";
    }

    private static final class InlineSlotFactory extends PlatformViewFactory {
        private final BinaryMessenger messenger;

        InlineSlotFactory(BinaryMessenger messenger) {
            super(StandardMessageCodec.INSTANCE);
            this.messenger = messenger;
        }

        @NonNull
        @Override
        public PlatformView create(Context context, int viewId, @Nullable Object args) {
            Object slotId = args instanceof Map ? ((Map<?, ?>) args).get("slotId") : null;
            MethodChannel viewChannel = new MethodChannel(messenger, SLOT_VIEW_TYPE + "/" + viewId);
            InlineSlotContainer container = new InlineSlotContainer(context, slotId instanceof String ? (String) slotId : "");
            PushwooshInlineView view = container.getSlotView();
            view.setOnHeightChangeListener(heightDp -> viewChannel.invokeMethod("heightChanged", (double) heightDp));
            viewChannel.setMethodCallHandler((call, result) -> {
                if ("setVisibleArea".equals(call.method)) {
                    Object clip = call.argument("clip");
                    container.setVisibleArea(clip instanceof List ? (List<?>) clip : null, Boolean.TRUE.equals(call.argument("hidden")));
                    result.success(null);
                } else {
                    result.notImplemented();
                }
            });
            return new PlatformView() {
                @Override
                public View getView() {
                    return container;
                }

                @Override
                public void dispose() {
                    view.setOnHeightChangeListener(null);
                    viewChannel.setMethodCallHandler(null);
                }
            };
        }
    }
}
