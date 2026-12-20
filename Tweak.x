#import <UIKit/UIKit.h>
#import <CoreMotion/CoreMotion.h>
#import <QuartzCore/QuartzCore.h>

@interface SBIconController : UIViewController
+ (instancetype)sharedInstance;
@end

static UIDynamicAnimator *animator = nil;
static UIGravityBehavior *gravity = nil;
static UICollisionBehavior *collision = nil;
static CMMotionManager *motionManager = nil;
static NSMutableArray<UIView *> *activeIcons = nil;
static NSMapTable<UIView *, NSValue *> *originalCenters = nil;
static BOOL isGravityActive = NO;
static CFTimeInterval lastShakeTime = 0;

static UIView *findBestIconListView(UIView *rootView) {
    UIView *bestList = nil;
    NSUInteger maxIcons = 0;
    CGRect screenBounds = [UIScreen mainScreen].bounds;

    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:rootView];
    while (queue.count > 0) {
        UIView *curr = queue.firstObject;
        [queue removeObjectAtIndex:0];

        if (curr.hidden || curr.alpha < 0.01) continue;

        if ([curr isKindOfClass:NSClassFromString(@"SBIconListView")]) {
            CGRect frameInScreen = [curr convertRect:curr.bounds toView:nil];
            CGRect intersection = CGRectIntersection(screenBounds, frameInScreen);
            if (!CGRectIsNull(intersection) &&
                intersection.size.width > screenBounds.size.width * 0.5 &&
                intersection.size.height > 150.0) {

                NSUInteger iconCount = 0;
                for (UIView *sub in curr.subviews) {
                    if ([sub isKindOfClass:NSClassFromString(@"SBIconView")] && !sub.hidden) {
                        iconCount++;
                    }
                }
                if (iconCount > maxIcons) {
                    maxIcons = iconCount;
                    bestList = curr;
                }
            }
        }
        for (UIView *sub in curr.subviews) {
            [queue addObject:sub];
        }
    }
    return bestList;
}

static void toggleGravity(void) {
    CFTimeInterval now = CACurrentMediaTime();
    if (now - lastShakeTime < 0.8) return;
    lastShakeTime = now;

    if (!isGravityActive) {
        Class iconControllerClass = NSClassFromString(@"SBIconController");
        if (!iconControllerClass) return;

        SBIconController *controller = [iconControllerClass sharedInstance];
        if (!controller || !controller.view) return;

        UIView *listView = findBestIconListView(controller.view);
        if (!listView) return;

        if (!activeIcons) activeIcons = [NSMutableArray array];
        if (!originalCenters) originalCenters = [NSMapTable weakToStrongObjectsMapTable];
        [activeIcons removeAllObjects];
        [originalCenters removeAllObjects];

        for (UIView *sub in listView.subviews) {
            if ([sub isKindOfClass:NSClassFromString(@"SBIconView")] && !sub.hidden && sub.alpha > 0.01) {
                [activeIcons addObject:sub];
                [originalCenters setObject:[NSValue valueWithCGPoint:sub.center] forKey:sub];
            }
        }
        if (activeIcons.count == 0) return;

        isGravityActive = YES;
        animator = [[UIDynamicAnimator alloc] initWithReferenceView:listView];
        gravity = [[UIGravityBehavior alloc] initWithItems:activeIcons];
        collision = [[UICollisionBehavior alloc] initWithItems:activeIcons];
        collision.translatesReferenceBoundsIntoBoundary = YES;

        [animator addBehavior:gravity];
        [animator addBehavior:collision];

        if (!motionManager) {
            motionManager = [[CMMotionManager alloc] init];
            motionManager.accelerometerUpdateInterval = 0.05;
        }
        if (motionManager.accelerometerAvailable) {
            [motionManager startAccelerometerUpdatesToQueue:[NSOperationQueue mainQueue]
                                                withHandler:^(CMAccelerometerData *data, NSError *error) {
                if (data && gravity) {
                    gravity.gravityDirection = CGVectorMake(data.acceleration.x * 1.5, -data.acceleration.y * 1.5);
                }
            }];
        }
    } else {
        isGravityActive = NO;
        [motionManager stopAccelerometerUpdates];
        [animator removeAllBehaviors];
        animator = nil;
        gravity = nil;
        collision = nil;

        [UIView animateWithDuration:0.35 animations:^{
            for (UIView *icon in activeIcons) {
                NSValue *val = [originalCenters objectForKey:icon];
                if (val) {
                    icon.transform = CGAffineTransformIdentity;
                    icon.center = [val CGPointValue];
                }
            }
        } completion:^(BOOL finished) {
            [activeIcons removeAllObjects];
            [originalCenters removeAllObjects];
        }];
    }
}

%hook UIWindow

- (void)motionEnded:(UIEventSubtype)motion withEvent:(UIEvent *)event {
    %orig;
    if (motion == UIEventSubtypeMotionShake) {
        toggleGravity();
    }
}

%end

