// A second display with twice the pixels, so that pictures of the app are sharp. Only for GitHub's Macs.
#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)rate;
@end
@interface CGVirtualDisplaySettings : NSObject
@property (nonatomic) unsigned int hiDPI;
@property (nonatomic, retain) NSArray *modes;
@end
@interface CGVirtualDisplayDescriptor : NSObject
@property (nonatomic, retain) NSString *name;
@property (nonatomic) unsigned int maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum;
@property (nonatomic) CGSize sizeInMillimeters;
@property (nonatomic, retain) dispatch_queue_t queue;
@end
@interface CGVirtualDisplay : NSObject
@property (nonatomic, readonly) unsigned int displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

static void list(void) {
  CGDirectDisplayID ids[8]; uint32_t count = 0;
  CGGetOnlineDisplayList(8, ids, &count);
  for (uint32_t i = 0; i < count; i++) {
    CGDisplayModeRef mode = CGDisplayCopyDisplayMode(ids[i]);
    CGRect place = CGDisplayBounds(ids[i]);
    printf("display %u: %zu x %zu points, %zu pixels wide, at %.0f, main %d\n", ids[i], CGDisplayModeGetWidth(mode), CGDisplayModeGetHeight(mode),
           CGDisplayModeGetPixelWidth(mode), place.origin.x, CGDisplayIsMain(ids[i]));
    CGDisplayModeRelease(mode);
  }
  fflush(stdout);
}

int main(void) {
  list();
  CGVirtualDisplayDescriptor *what = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
  what.name = @"Pictures"; what.maxPixelsWide = 3840; what.maxPixelsHigh = 2400;
  what.sizeInMillimeters = CGSizeMake(344, 215);
  what.vendorID = 0x3456; what.productID = 0x1234; what.serialNum = 1;
  what.queue = dispatch_get_main_queue();
  CGVirtualDisplay *display = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:what];
  CGVirtualDisplaySettings *settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
  settings.hiDPI = 1;
  settings.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:1920 height:1200 refreshRate:60]];
  printf("applied: %d, display %u\n", [display applySettings:settings], display.displayID);
  sleep(3);
  CGDirectDisplayID ids[8]; uint32_t count = 0;
  CGGetOnlineDisplayList(8, ids, &count);
  CGDisplayConfigRef change;
  CGBeginDisplayConfiguration(&change);
  CGConfigureDisplayOrigin(change, display.displayID, 0, 0);
  for (uint32_t i = 0; i < count; i++) if (ids[i] != display.displayID) CGConfigureDisplayOrigin(change, ids[i], 1920, 0);
  printf("moved: %d\n", CGCompleteDisplayConfiguration(change, kCGConfigureForSession));
  sleep(2);
  list();
  dispatch_main();
}
