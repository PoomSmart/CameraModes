#import "Common.h"
#import <version.h>

NSMutableArray *enabledModes;

/*
   Camera modes (iOS 9 - 14) : 5, 2, 1, 0, (6), 4, 3
        5 - Time-Lapse
        2 - Slo-mo
        1 - Video
        0 - Photo
        6 - Portrait
        4 - Square
        3 - Panorama
 */

 /*
   Camera modes (iOS 15+) : 5, 2, (7), 1, 0, (6), 4, 3
        5 - Time-Lapse
        2 - Slo-mo
        7 - Cinematic
        1 - Video
        0 - Photo
        6 - Portrait
        4 - Square
        3 - Panorama
 */

static NSMutableArray *modesHook(NSArray *modes) {
    NSMutableArray *newModes = [NSMutableArray arrayWithArray:modes];
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:PREF_PATH];
    NSMutableArray *enabledModes = [NSMutableArray arrayWithArray:prefs[kEnabledModesKey]];
    [enabledModes filterUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id evaluatedObject, NSDictionary <NSString *, id> * bindings) {
        return [newModes containsObject:evaluatedObject];
    }]];

    BOOL shouldUse = enabledModes.count > 0;
    return shouldUse ? enabledModes : newModes;
}

static NSInteger effectiveCameraMode(CAMViewfinderViewController *controller, NSInteger origMode) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
    NSArray *modes = IS_IOS_OR_NEWER(iOS_27_0) ? [controller currentCaptureModes] : [controller modesForModeDial:nil];
#pragma clang diagnostic pop
    if (modes.count == 0)
        return origMode;
    if ([modes containsObject:@(origMode)])
        return origMode;
    NSCAssert(modes.count != 0, @"There is no available camera mode.");
    return ((NSNumber *)modes[0]).intValue;
}

%group iOS27

%hook CAMViewfinderViewController

- (NSArray <NSNumber *> *)currentCaptureModes {
    return modesHook(%orig);
}

%end

%end

%group PreiOS27

%hook CAMViewfinderViewController

- (NSMutableArray *)modesForModeDial:(id)arg1 {
    return modesHook(%orig);
}

%end

%end

%hook CAMViewfinderViewController

- (void)changeToMode:(NSInteger)mode device:(NSInteger)device animated:(BOOL)animated {
    %orig(effectiveCameraMode(self, mode), device, animated);
}

%end

%ctor {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:PREF_PATH];
    id val = prefs[@"tweakEnabled"];
    BOOL tweakEnabled = val ? [val boolValue] : YES;
    if (!tweakEnabled) return;
    if (IS_IOS_OR_NEWER(iOS_27_0)) {
        %init(iOS27);
    } else {
        %init(PreiOS27);
    }
    %init;
}
