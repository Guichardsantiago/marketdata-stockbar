#import "TouchBarPrivate.h"
#import <objc/runtime.h>

// Private C functions exported by DFRFoundation.framework.
extern void DFRElementSetControlStripPresenceForIdentifier(NSTouchBarItemIdentifier identifier, BOOL display);
extern void DFRSystemModalShowsCloseBoxWhenFrontMost(BOOL show);

// Private class methods that exist at runtime but are not in the public headers.
@interface NSTouchBarItem (DFRPrivate)
+ (void)addSystemTrayItem:(NSTouchBarItem *)item;
+ (void)removeSystemTrayItem:(NSTouchBarItem *)item;
@end

@interface NSTouchBar (DFRPrivate)
// The `placement:` overload with a nil tray identifier presents a persistent
// bar with no per-tray close affordance (this is what Pock uses).
+ (void)presentSystemModalTouchBar:(NSTouchBar *)touchBar placement:(long long)placement systemTrayItemIdentifier:(NSTouchBarItemIdentifier)identifier;
+ (void)dismissSystemModalTouchBar:(NSTouchBar *)touchBar;
@end

// Private AppKit class whose top-level views host the presented function row,
// including the system close button we want to hide.
@interface NSFunctionRow : NSObject
+ (NSArray *)_topLevelViews;
@end

@implementation TBPrivate

+ (void)addSystemTrayItem:(NSTouchBarItem *)item {
    [NSTouchBarItem addSystemTrayItem:item];
}

+ (void)removeSystemTrayItem:(NSTouchBarItem *)item {
    [NSTouchBarItem removeSystemTrayItem:item];
}

+ (void)setControlStripPresenceFor:(NSTouchBarItemIdentifier)identifier display:(BOOL)display {
    DFRElementSetControlStripPresenceForIdentifier(identifier, display);
}

+ (void)presentSystemModal:(NSTouchBar *)touchBar identifier:(NSTouchBarItemIdentifier)identifier {
    if (@available(macOS 10.14, *)) {
        // placement:1 with a nil tray identifier => persistent bar, no close box
        // tied to a tray item. The `identifier` argument is intentionally unused.
        [NSTouchBar presentSystemModalTouchBar:touchBar placement:1 systemTrayItemIdentifier:nil];
    }
}

+ (void)dismissSystemModal:(NSTouchBar *)touchBar {
    if (@available(macOS 10.14, *)) {
        [NSTouchBar dismissSystemModalTouchBar:touchBar];
    }
}

+ (void)setShowsCloseBoxWhenFrontMost:(BOOL)show {
    DFRSystemModalShowsCloseBoxWhenFrontMost(show);
}

+ (void)hideCloseButton {
    Class bgClass = NSClassFromString(@"NSFunctionRowBackgroundColorView");
    Class stackClass = NSClassFromString(@"NSStackView");
    if (bgClass == nil || ![NSFunctionRow respondsToSelector:@selector(_topLevelViews)]) {
        return;
    }
    for (id obj in [NSFunctionRow _topLevelViews]) {
        if (![obj isKindOfClass:[NSView class]] || object_getClass(obj) != bgClass) {
            continue;
        }
        for (NSView *sub in [(NSView *)obj subviews]) {
            if (![sub isKindOfClass:stackClass]) {
                continue;
            }
            for (NSView *child in sub.subviews) {
                if ([child isKindOfClass:[NSButton class]]) {
                    child.hidden = YES;
                }
            }
        }
    }
}

@end
