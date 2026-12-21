#import "NotchMenuBarVisibility.h"
#import <dlfcn.h>

// MenuBarClientCore is private and may change in any release: every class
// and method is looked up at run time, and anything missing means
// "unavailable" rather than a crash. Approach as Hidden Bar (MIT) does it.
static NSString *const FrameworkPath = @"/System/Library/PrivateFrameworks/MenuBarClientCore.framework/MenuBarClientCore";

// Declared so ARC sees the alloc/init family and the block types.
@protocol NotchAssessmentModeConfiguration <NSObject>
- (instancetype)initWithAllowedSystemItems:(NSArray<NSNumber *> *)systemItems
                  allowedBundleIdentifiers:(NSArray<NSString *> *)bundleIdentifiers;
@end

@protocol NotchAssessmentModeAssertion <NSObject>
- (void)activateWithConfiguration:(id)configuration completionHandler:(void (^)(NSError *_Nullable error))handler;
- (void)invalidate;
@end

static Class ConfigurationClass(void) { return NSClassFromString(@"MBAssessmentModeConfiguration"); }
static Class AssertionClass(void) { return NSClassFromString(@"MBAssessmentModeAssertion"); }

BOOL NotchMenuBarVisibilityIsAvailable(void) {
    static BOOL available;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (!dlopen(FrameworkPath.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL)) {
            return;
        }
        Class configuration = ConfigurationClass();
        Class assertion = AssertionClass();
        available = configuration && assertion
            && [configuration instancesRespondToSelector:@selector(initWithAllowedSystemItems:allowedBundleIdentifiers:)]
            && [assertion instancesRespondToSelector:@selector(activateWithConfiguration:completionHandler:)]
            && [assertion instancesRespondToSelector:@selector(invalidate)];
    });
    return available;
}

void NotchMenuBarVisibilityActivate(NSArray<NSString *> *allowedBundleIdentifiers,
                                    void (^completion)(id _Nullable, NSString *_Nullable)) {
    void (^finish)(id, NSString *) = ^(id assertion, NSString *error) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(assertion, error); });
    };
    if (!NotchMenuBarVisibilityIsAvailable()) {
        finish(nil, @"MenuBarClientCore is unavailable");
        return;
    }
    // System items by number: the clock, Wi-Fi, battery and Control Center
    // stay. Icons a system agent owns (the input menu, Search) are not among
    // them; those stay only when their bundle identifier is allowed.
    NSMutableArray<NSNumber *> *systemItems = [NSMutableArray arrayWithCapacity:64];
    for (int item = 0; item < 64; item++) {
        [systemItems addObject:@(item)];
    }
    @try {
        id<NotchAssessmentModeConfiguration> configuration = [(id<NotchAssessmentModeConfiguration>)[ConfigurationClass() alloc]
            initWithAllowedSystemItems:systemItems
              allowedBundleIdentifiers:[allowedBundleIdentifiers copy]];
        id<NotchAssessmentModeAssertion> assertion = [[AssertionClass() alloc] init];
        if (!configuration || !assertion) {
            finish(nil, @"could not create the restriction");
            return;
        }
        [assertion activateWithConfiguration:configuration completionHandler:^(NSError *error) {
            finish(error ? nil : assertion, error.localizedDescription);
        }];
    } @catch (NSException *exception) {
        finish(nil, [NSString stringWithFormat:@"%@: %@", exception.name, exception.reason]);
    }
}

void NotchMenuBarVisibilityInvalidate(id assertion) {
    @try {
        if ([assertion respondsToSelector:@selector(invalidate)]) {
            [(id<NotchAssessmentModeAssertion>)assertion invalidate];
        }
    } @catch (NSException *exception) {
        NSLog(@"menu bar restriction: invalidate raised %@", exception.name);
    }
}
