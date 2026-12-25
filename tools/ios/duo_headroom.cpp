// Keeps HDR on when an iPhone Duo is opened. tools/patch_info_plist.py adds this
// file to the exported Xcode project.
//
// Godot asks UIScreen.mainScreen how much brighter than white the screen can go
// right now, and clips the picture to the answer. On an opened Duo that question
// goes to the folded outer screen, which is off and answers 1.0, so the game
// loses its HDR (godotengine/godot#126829, open in December 2026).
//
// While mainScreen answers "no more than white", this asks the screen the game's
// window is really on. In every other case the system's own answer is passed on
// unchanged. Remove this file, and its line in patch_info_plist.py, once the
// project is on a Godot version that asks the right screen.
//
// Plain C++ through the Objective-C runtime, because that is what Godot's
// template compiles. tools/ios/duo_headroom_test.mm checks it on a Mac.

#include <CoreGraphics/CoreGraphics.h>
#include <objc/message.h>
#include <objc/runtime.h>

namespace {

typedef CGFloat (*Ask)(id, SEL);
Ask system_answer = nullptr;

id send(id object, const char *message) {
	return reinterpret_cast<id (*)(id, SEL)>(objc_msgSend)(object, sel_registerName(message));
}

bool is_a(id object, Class kind) {
	return object && kind && reinterpret_cast<BOOL (*)(id, SEL, Class)>(objc_msgSend)(object, sel_registerName("isKindOfClass:"), kind);
}

// The brightest answer among the screens this app has a window scene on. Called
// on the main thread, once a frame, by Godot's own drawing.
CGFloat headroom(id screen, SEL message) {
	CGFloat best = system_answer(screen, message);
	if (best > 1.0) {
		return best;
	}
	Class application = objc_getClass("UIApplication");
	Class window_scene = objc_getClass("UIWindowScene");
	Class screen_kind = objc_getClass("UIScreen");
	if (!application || !window_scene) {
		return best;
	}
	id app = send(reinterpret_cast<id>(application), "sharedApplication");
	id scenes = app ? send(send(app, "connectedScenes"), "allObjects") : nullptr;
	const unsigned long count = scenes ? reinterpret_cast<unsigned long (*)(id, SEL)>(objc_msgSend)(scenes, sel_registerName("count")) : 0;
	for (unsigned long i = 0; i < count; i++) {
		id scene = reinterpret_cast<id (*)(id, SEL, unsigned long)>(objc_msgSend)(scenes, sel_registerName("objectAtIndex:"), i);
		if (!is_a(scene, window_scene)) {
			continue;
		}
		id other = send(scene, "screen");
		if (other != screen && is_a(other, screen_kind)) {
			const CGFloat answer = system_answer(other, message);
			best = answer > best ? answer : best;
		}
	}
	return best;
}

__attribute__((constructor)) void install() {
	Class screen = objc_getClass("UIScreen");
	Method method = screen ? class_getInstanceMethod(screen, sel_registerName("currentEDRHeadroom")) : nullptr;
	if (method) {   // iOS 16 and later
		system_answer = reinterpret_cast<Ask>(method_getImplementation(method));
		method_setImplementation(method, reinterpret_cast<IMP>(headroom));
	}
}

} // namespace
