package com.pushwoosh.pushwooshinapp;

import android.content.Context;
import android.graphics.Rect;
import android.graphics.RectF;
import android.view.View;
import android.view.ViewParent;
import android.view.ViewTreeObserver;
import android.widget.FrameLayout;

import com.pushwoosh.inline.PushwooshInlineView;

import java.util.List;

import io.flutter.embedding.android.FlutterView;

/**
 * Holds the slot view and clips it to the part of the screen Flutter draws the slot in, invisible while a
 * route is open over the slot: the native SDK counts a banner as shown by its own view geometry
 * (getGlobalVisibleRect, which takes the clip bounds of the parents), and Flutter clips platform views and
 * covers them with its routes only when it draws them. The slot view sits in a second frame, so the clip also
 * reaches the slot's parent, which the SDK checks for a control-group slot.
 */
final class InlineSlotContainer extends FrameLayout implements ViewTreeObserver.OnPreDrawListener {
    private final PushwooshInlineView slotView;
    private final Rect clipBounds = new Rect();
    private final int[] location = new int[2];
    private final int[] hostLocation = new int[2];
    private RectF flutterClip;

    InlineSlotContainer(Context context, String slotId) {
        super(context);
        slotView = new PushwooshInlineView(context, slotId);
        FrameLayout frame = new FrameLayout(context);
        frame.addView(slotView, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT));
        addView(frame, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT));
    }

    PushwooshInlineView getSlotView() {
        return slotView;
    }

    /** [clip] = left, top, right, bottom in Flutter's logical pixels from the top left of the FlutterView, null = no clip. */
    void setVisibleArea(List<?> clip, boolean hidden) {
        flutterClip = clip != null && clip.size() == 4
                ? new RectF(number(clip.get(0)), number(clip.get(1)), number(clip.get(2)), number(clip.get(3)))
                : null;
        setVisibility(hidden ? INVISIBLE : VISIBLE);
        applyClip();
    }

    @Override
    protected void onAttachedToWindow() {
        super.onAttachedToWindow();
        getViewTreeObserver().addOnPreDrawListener(this);
    }

    @Override
    protected void onDetachedFromWindow() {
        getViewTreeObserver().removeOnPreDrawListener(this);
        super.onDetachedFromWindow();
    }

    /** Flutter moves its platform views on every frame: the clip follows before the frame is drawn. */
    @Override
    public boolean onPreDraw() {
        applyClip();
        return true;
    }

    private void applyClip() {
        if (flutterClip == null) {
            if (getClipBounds() != null) {
                setClipBounds(null);
            }
            return;
        }
        View host = flutterView();
        getLocationInWindow(location);
        if (host != null) {
            host.getLocationInWindow(hostLocation);
        } else {
            hostLocation[0] = 0;
            hostLocation[1] = 0;
        }
        float density = getResources().getDisplayMetrics().density;
        int dx = location[0] - hostLocation[0];
        int dy = location[1] - hostLocation[1];
        Rect next = new Rect(Math.round(flutterClip.left * density) - dx, Math.round(flutterClip.top * density) - dy,
                Math.round(flutterClip.right * density) - dx, Math.round(flutterClip.bottom * density) - dy);
        if (!next.intersect(0, 0, getWidth(), getHeight())) {
            next.setEmpty();
        }
        if (!next.equals(getClipBounds())) {
            clipBounds.set(next);
            setClipBounds(clipBounds);
        }
    }

    private View flutterView() {
        for (ViewParent parent = getParent(); parent instanceof View; parent = parent.getParent()) {
            if (parent instanceof FlutterView) {
                return (View) parent;
            }
        }
        return null;
    }

    private static float number(Object value) {
        return value instanceof Number ? ((Number) value).floatValue() : 0f;
    }
}
