// Runs duo_headroom.cpp against stand-ins for the few UIKit classes it touches:
//
//   clang++ -fobjc-arc -framework Foundation -framework CoreGraphics \
//     tools/ios/duo_headroom.cpp tools/ios/duo_headroom_test.mm -o t && ./t

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

@interface UIScreen : NSObject
@property CGFloat real;
@property(readonly) CGFloat currentEDRHeadroom;
@end
@implementation UIScreen
- (CGFloat)currentEDRHeadroom { return self.real; }
@end

@interface UIScene : NSObject
@end
@implementation UIScene
@end
@interface UIWindowScene : UIScene
@property(strong) UIScreen *screen;
@end
@implementation UIWindowScene
@end

static NSSet *scenes = nil;
static BOOL started = YES;
@interface UIApplication : NSObject
@end
@implementation UIApplication
+ (UIApplication *)sharedApplication { static UIApplication *a = [UIApplication new]; return started ? a : nil; }
- (NSSet *)connectedScenes { return scenes; }
@end

static int failed = 0;
static void check(const char *what, UIScreen *screen, CGFloat want) {
	const CGFloat got = screen.currentEDRHeadroom;
	printf("%s %s: %.2f, expected %.2f\n", got == want ? "ok  " : "FAIL", what, got, want);
	failed += got != want;
}

int main() {
	@autoreleasepool {
		UIScreen *outer = [UIScreen new];
		UIScreen *inner = [UIScreen new];
		UIWindowScene *scene = [UIWindowScene new];
		started = NO;
		outer.real = 1.0;
		check("before the app is up", outer, 1.0);
		started = YES;
		scenes = nil;
		check("no scenes yet", outer, 1.0);
		scenes = [NSSet setWithObjects:scene, [UIScene new], nil];
		check("a window without a screen", outer, 1.0);
		scene.screen = outer;
		outer.real = 8.0;
		check("an ordinary iPhone or a folded Duo", outer, 8.0);
		outer.real = 1.0;
		check("the same with its screen at full brightness", outer, 1.0);
		scene.screen = inner;
		inner.real = 6.0;
		check("an opened Duo", outer, 6.0);
		inner.real = 1.0;
		check("an opened Duo at full brightness", outer, 1.0);
		outer.real = 3.0;
		inner.real = 6.0;
		check("both screens lit: the system's answer stands", outer, 3.0);
	}
	return failed ? 1 : 0;
}
