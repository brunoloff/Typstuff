import QtQuick
import QtTest
import "../../src/ui/qml/Wheel.js" as Wheel

// ED-11, ED-33: four lines a notch times the speed; a touchpad's pixels only during its gesture.
TestCase {
    name: "Wheel"

    function test_a_notch_is_four_lines_times_the_speed() {
        compare(Wheel.pixels(120, 0, false, 10, 100), 40)
        compare(Wheel.pixels(-120, 0, false, 10, 250), -100)
    }

    // Wayland: a wheel's notch also reports ~15 px, which must not replace the four lines.
    function test_a_wheels_pixels_are_ignored() {
        compare(Wheel.pixels(120, 15, false, 10, 600), 240)
    }

    function test_a_touchpads_gesture_moves_by_its_pixels() {
        compare(Wheel.pixels(24, 30, true, 10, 200), 60)
    }

    // A gesture event with no pixels (some drivers) falls back to its angle.
    function test_a_gesture_without_pixels_uses_its_angle() {
        compare(Wheel.pixels(60, 0, true, 10, 100), 20)
    }
}
