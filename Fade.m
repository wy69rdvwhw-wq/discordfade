#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

static NSString *const kMaskName = @"bannerFade";

// Topmost, deepest banner-sized view under the finger
static UIView *findBanner(UIView *view, CGPoint p, UIWindow *window) {
    if (view.hidden || view.alpha < 0.01) return nil;
    for (UIView *sub in view.subviews.reverseObjectEnumerator) {
        UIView *found = findBanner(sub, p, window);
        if (found) return found;
    }
    CGRect r = [view convertRect:view.bounds toView:window];
    BOOL sized = r.size.width >= window.bounds.size.width * 0.8 &&
                 r.size.height >= 80 && r.size.height <= 300;
    return (sized && CGRectContainsPoint(r, p)) ? view : nil;
}

static __weak UIView *gBanner;
static UIView *gPanel;

static void applyFade(UIView *banner, double amount) {
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (amount < 0.01) {
        banner.layer.mask = nil;
    } else {
        CAGradientLayer *mask = [CAGradientLayer layer];
        mask.name = kMaskName;
        mask.frame = banner.bounds;
        double start = 1.0 - amount;
        NSMutableArray *colors = [NSMutableArray arrayWithObject:(id)UIColor.blackColor.CGColor];
        NSMutableArray *stops = [NSMutableArray arrayWithObject:@0.0];
        for (int i = 0; i <= 16; i++) {
            double t = i / 16.0;
            double alpha = 1.0 - t * t * (3.0 - 2.0 * t); // smooth, no visible line
            [colors addObject:(id)[UIColor colorWithWhite:0 alpha:alpha].CGColor];
            [stops addObject:@(start + amount * t)];
        }
        mask.colors = colors;
        mask.locations = stops;
        banner.layer.mask = mask;
    }
    [CATransaction commit];
}

@interface BannerFade : NSObject
@end

@implementation BannerFade
+ (void)changed:(UISlider *)slider {
    if (gBanner) applyFade(gBanner, slider.value);
    [NSUserDefaults.standardUserDefaults setFloat:slider.value forKey:kMaskName];
}

+ (void)done {
    [gPanel removeFromSuperview];
    gPanel = nil;
}

+ (void)pressed:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIWindow *window = (UIWindow *)g.view;
    UIView *banner = findBanner(window, [g locationInView:window], window);
    if (!banner) return;
    [self done];
    gBanner = banner;

    NSNumber *saved = [NSUserDefaults.standardUserDefaults objectForKey:kMaskName];
    float amount = saved ? saved.floatValue : 0.6f;

    CGFloat w = window.bounds.size.width;
    CGFloat y = window.bounds.size.height - window.safeAreaInsets.bottom - 76;
    gPanel = [[UIView alloc] initWithFrame:CGRectMake(16, y, w - 32, 60)];
    gPanel.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.95];
    gPanel.layer.cornerRadius = 16;

    UISlider *slider = [[UISlider alloc] initWithFrame:CGRectMake(16, 10, w - 128, 40)];
    slider.value = amount;
    [slider addTarget:self action:@selector(changed:) forControlEvents:UIControlEventValueChanged];
    [gPanel addSubview:slider];

    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.frame = CGRectMake(w - 100, 10, 60, 40);
    [button setTitle:@"Done" forState:UIControlStateNormal];
    [button addTarget:self action:@selector(done) forControlEvents:UIControlEventTouchUpInside];
    [gPanel addSubview:button];

    [window addSubview:gPanel];
    applyFade(banner, amount);
}
@end

__attribute__((constructor)) static void start(void) {
    [NSNotificationCenter.defaultCenter
        addObserverForName:UIWindowDidBecomeKeyNotification
        object:nil queue:NSOperationQueue.mainQueue
        usingBlock:^(NSNotification *note) {
            UIWindow *window = note.object;
            for (UIGestureRecognizer *g in window.gestureRecognizers)
                if ([g.name isEqualToString:kMaskName]) return;
            UILongPressGestureRecognizer *press =
                [[UILongPressGestureRecognizer alloc]
                    initWithTarget:BannerFade.class action:@selector(pressed:)];
            press.name = kMaskName;
            press.numberOfTouchesRequired = 2;
            press.cancelsTouchesInView = NO;
            [window addGestureRecognizer:press];
        }];
}
