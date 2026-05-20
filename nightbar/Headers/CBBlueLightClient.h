#import <Foundation/Foundation.h>
#include <stdbool.h>

typedef struct {
    int hour;
    int minute;
} CBBlueLightTime;

typedef struct {
    CBBlueLightTime fromTime;
    CBBlueLightTime toTime;
} CBBlueLightSchedule;

// NOTE: The real CoreBrightness struct uses Objective-C BOOL for these flags.
// On Apple Silicon, BOOL is `bool` (1 byte) — the layout matches `bool` here,
// and using `bool` lets the struct bridge cleanly to Swift `Bool`.
typedef struct {
    bool active;
    bool enabled;
    bool sunSchedulePermitted;
    int mode;
    CBBlueLightSchedule schedule;
    unsigned long long disableFlags;
    bool available;
} CBBlueLightStatus;

@interface CBBlueLightClient : NSObject

- (BOOL)setStrength:(float)strength commit:(BOOL)commit;
- (BOOL)setEnabled:(BOOL)enabled;
- (BOOL)setMode:(int)mode;
- (BOOL)setSchedule:(CBBlueLightSchedule *)schedule;
- (BOOL)getStrength:(float *)strength;
- (BOOL)getBlueLightStatus:(CBBlueLightStatus *)status;
- (void)setStatusNotificationBlock:(void (^)(void))block;
+ (BOOL)supportsBlueLightReduction;

@end
