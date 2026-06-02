#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Swift-visible wrapper around the private AppKit / DFRFoundation symbols that
/// allow an app to keep a custom item in the Touch Bar Control Strip and to
/// present a system-modal Touch Bar that is visible regardless of which app is
/// frontmost. These are the same SPIs used by projects like Pock.
@interface TBPrivate : NSObject

+ (void)addSystemTrayItem:(NSTouchBarItem *)item;
+ (void)removeSystemTrayItem:(NSTouchBarItem *)item;
+ (void)setControlStripPresenceFor:(NSTouchBarItemIdentifier)identifier display:(BOOL)display NS_SWIFT_NAME(setControlStripPresence(for:display:));
+ (void)presentSystemModal:(NSTouchBar *)touchBar identifier:(NSTouchBarItemIdentifier)identifier;
+ (void)dismissSystemModal:(NSTouchBar *)touchBar;
+ (void)setShowsCloseBoxWhenFrontMost:(BOOL)show;

/// Walks the presented function-row view tree and hides the system close (✕)
/// button. The `setShowsCloseBoxWhenFrontMost:` preference is unreliable for a
/// background (LSUIElement) agent that is never frontmost, so we remove the
/// button directly — the same technique Pock uses.
+ (void)hideCloseButton;

@end

NS_ASSUME_NONNULL_END
