.pragma library

// How far the source scrolls for a wheel event (ED-11, ED-33): four lines a notch of a wheel, a
// touchpad's movement as it is, both times Settings → Editor → Scrolling speed (a percentage).
// Wayland gives a wheel's notch a small pixel delta as well (about 15 px), so the pixels count only
// while a touchpad's gesture runs (an event with a scroll phase); a wheel's events have none.
function pixels(angleY, pixelY, gesture, lineHeight, speed) {
    const moved = gesture && pixelY !== 0 ? pixelY : angleY / 120 * 4 * lineHeight
    return moved * speed / 100
}
