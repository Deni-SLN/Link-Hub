// SPDX-License-Identifier: GPL-3.0-or-later
package app.nectarlink.android.ui.remote

import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.PointerInputChange
import androidx.compose.ui.input.pointer.PointerInputScope
import androidx.compose.ui.input.pointer.positionChange
import app.nectarlink.android.core.Core
import kotlin.math.abs
import kotlin.math.hypot

/** Movement in reference-density pixels, so a swipe moves the pointer the same on every phone. */
internal const val TOUCHPAD_REFERENCE_DENSITY = 2.625f

/**
 * A laptop touchpad over this area: one finger moves the PC's pointer, a tap
 * clicks, tap then drag holds the button, two fingers scroll and a two-finger
 * tap right-clicks. [onTouch] follows the finger (null once it lifts),
 * [onDragging] says when the button is held, and [onTap] runs after a click.
 */
internal suspend fun PointerInputScope.touchpadGestures(
    pcId: String,
    core: Core,
    sensitivity: Float,
    onStatus: (Core.RemoteAccess) -> Unit,
    onTouch: (Offset?) -> Unit = {},
    onTouches: (List<Offset>) -> Unit = {},
    onDragging: (Boolean) -> Unit = {},
    onTap: () -> Unit = {},
) {
    val tapSlop = viewConfiguration.touchSlop
    val toReference = TOUCHPAD_REFERENCE_DENSITY / density
    val tapTimeoutMs = 240L
    val doubleTapWindowMs = 260L
    var lastSingleTapTime = 0L

    awaitEachGesture {
        val firstDown = awaitFirstDown(requireUnconsumed = false)
        val downTime = System.currentTimeMillis()
        var maxPointers = 1
        var totalMoved = 0f
        var scrollAccumX = 0f
        var scrollAccumY = 0f
        var prevSpan: Float? = null
        var pinchAccum = 0f
        var threeFingerAccumX = 0f
        var threeFingerAccumY = 0f
        var threeFingerTriggered = false
        var isDragHold = (downTime - lastSingleTapTime) <= doubleTapWindowMs
        var dragStarted = false
        val ballistics = TouchpadBallistics()

        onTouch(firstDown.position)
        onTouches(listOf(firstDown.position))

        // A drag holds the PC's left button: if the gesture is cancelled midway (the
        // screen goes away, the sensitivity changes), let go of it, or it stays held.
        try {
            while (true) {
                val event = awaitPointerEvent()
                val changes = event.changes
                var pressedCount = 0
                var firstPressed: PointerInputChange? = null
                for (i in 0 until changes.size) {
                    val c = changes[i]
                    if (c.pressed) {
                        if (firstPressed == null) firstPressed = c
                        pressedCount++
                    }
                }
                if (pressedCount == 0 || firstPressed == null) break

                if (pressedCount > maxPointers) {
                    maxPointers = pressedCount
                    if (dragStarted) {
                        core.remoteButton(pcId, "left", "up", onStatus)
                        dragStarted = false
                        onDragging(false)
                    }
                    isDragHold = false
                }

                if (pressedCount == 1 && maxPointers == 1) {
                    val change = firstPressed
                    onTouch(change.position)
                    onTouches(listOf(change.position))
                    val delta = change.positionChange()
                    val dist = hypot(delta.x, delta.y)
                    totalMoved += dist

                    if (isDragHold && !dragStarted && totalMoved > tapSlop * 0.6f) {
                        dragStarted = true
                        onDragging(true)
                        core.remoteButton(pcId, "left", "down", onStatus)
                    }

                    if (dist > 0f) {
                        val dtMs = change.uptimeMillis - change.previousUptimeMillis
                        val gain = ballistics.gain(dist * toReference, dtMs)
                        core.remoteMove(
                            pcId,
                            delta.x * toReference * gain * sensitivity,
                            delta.y * toReference * gain * sensitivity,
                        )
                        change.consume()
                    }
                } else if (pressedCount == 2) {
                    val activePositions = ArrayList<Offset>(2)
                    var avgDx = 0f
                    var avgDy = 0f
                    for (i in 0 until changes.size) {
                        val c = changes[i]
                        if (c.pressed) {
                            activePositions.add(c.position)
                            val d = c.positionChange()
                            avgDx += d.x
                            avgDy += d.y
                            c.consume()
                        }
                    }
                    onTouch(firstPressed.position)
                    onTouches(activePositions)
                    avgDx /= 2f
                    avgDy /= 2f
                    val moveMag = hypot(avgDx, avgDy)
                    totalMoved += moveMag

                    val span = if (activePositions.size == 2) {
                        hypot(
                            activePositions[0].x - activePositions[1].x,
                            activePositions[0].y - activePositions[1].y,
                        )
                    } else {
                        null
                    }
                    val spanDelta = if (span != null && prevSpan != null) span - prevSpan else 0f
                    prevSpan = span

                    if (abs(spanDelta) > moveMag * 1.15f && abs(spanDelta) > 1.2f) {
                        pinchAccum += spanDelta * toReference
                        val pinchStepPx = 28f
                        if (abs(pinchAccum) >= pinchStepPx) {
                            core.remoteKey(
                                pcId,
                                if (pinchAccum > 0f) "zoom_in" else "zoom_out",
                                onStatus = onStatus,
                            )
                            pinchAccum = 0f
                            scrollAccumX = 0f
                            scrollAccumY = 0f
                        }
                    } else {
                        scrollAccumX += avgDx * toReference
                        scrollAccumY += avgDy * toReference
                        val stepPx = 8f
                        if (abs(scrollAccumX) >= stepPx || abs(scrollAccumY) >= stepPx) {
                            val notchesX = -(scrollAccumX / 36f)
                            val notchesY = -(scrollAccumY / 28f)
                            scrollAccumX = 0f
                            scrollAccumY = 0f
                            core.remoteScroll(pcId, notchesX, notchesY, fast = true)
                        }
                    }
                } else if (pressedCount >= 3) {
                    val activePositions = ArrayList<Offset>(pressedCount)
                    var avgDx = 0f
                    var avgDy = 0f
                    for (i in 0 until changes.size) {
                        val c = changes[i]
                        if (c.pressed) {
                            activePositions.add(c.position)
                            val d = c.positionChange()
                            avgDx += d.x
                            avgDy += d.y
                            c.consume()
                        }
                    }
                    onTouch(firstPressed.position)
                    onTouches(activePositions)
                    prevSpan = null
                    avgDx /= pressedCount
                    avgDy /= pressedCount
                    totalMoved += hypot(avgDx, avgDy)

                    if (!threeFingerTriggered) {
                        threeFingerAccumX += avgDx * toReference
                        threeFingerAccumY += avgDy * toReference
                        val swipeThreshold = 42f
                        if (hypot(threeFingerAccumX, threeFingerAccumY) >= swipeThreshold) {
                            threeFingerTriggered = true
                            if (abs(threeFingerAccumY) >= abs(threeFingerAccumX)) {
                                if (threeFingerAccumY < 0f) {
                                    core.remoteKey(pcId, "task_view", onStatus = onStatus)
                                } else {
                                    core.remoteKey(pcId, "d", listOf("win"), onStatus)
                                }
                            } else {
                                if (threeFingerAccumX < 0f) {
                                    core.remoteKey(pcId, "left", listOf("alt"), onStatus)
                                } else {
                                    core.remoteKey(pcId, "right", listOf("alt"), onStatus)
                                }
                            }
                        }
                    }
                }
            }
        } catch (e: kotlinx.coroutines.CancellationException) {
            if (dragStarted) {
                core.remoteButton(pcId, "left", "up", onStatus)
                onDragging(false)
            }
            onTouch(null)
            onTouches(emptyList())
            throw e
        }

        onTouch(null)
        onTouches(emptyList())
        val elapsed = System.currentTimeMillis() - downTime
        if (dragStarted) {
            core.remoteButton(pcId, "left", "up", onStatus)
            onDragging(false)
            lastSingleTapTime = 0L
        } else if (elapsed <= tapTimeoutMs && totalMoved <= tapSlop * 1.5f) {
            if (maxPointers == 1) {
                lastSingleTapTime = System.currentTimeMillis()
                core.remoteButton(pcId, "left", "click", onStatus)
                onTap()
            } else if (maxPointers == 2) {
                lastSingleTapTime = 0L
                core.remoteButton(pcId, "right", "click", onStatus)
            } else if (maxPointers == 3) {
                lastSingleTapTime = 0L
                core.remoteButton(pcId, "middle", "click", onStatus)
            }
        } else {
            lastSingleTapTime = 0L
        }
    }
}
