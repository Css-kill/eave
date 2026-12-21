#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Whether this macOS has the menu bar restriction that exam (assessment)
/// mode uses, in the private MenuBarClientCore framework. macOS 27 and later.
BOOL NotchMenuBarVisibilityIsAvailable(void);

/// Leaves only the given apps' icons and the system's own in the menu bar.
/// `completion` runs on the main queue with the assertion that holds the
/// restriction, or nil and a reason. The restriction lasts until the
/// assertion is invalidated or this process ends.
void NotchMenuBarVisibilityActivate(NSArray<NSString *> *allowedBundleIdentifiers,
                                    void (^completion)(id _Nullable assertion, NSString *_Nullable error));

void NotchMenuBarVisibilityInvalidate(id assertion);

NS_ASSUME_NONNULL_END
