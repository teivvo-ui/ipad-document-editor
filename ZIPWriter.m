#import "ZIPWriter.h"
#import <zlib.h>
#include <stdint.h>
static void Put16(NSMutableData *d, uint16_t v) { uint8_t b[2] = {(uint8_t)v,(uint8_t)(v>>8)}; [d appendBytes:b length:2]; }
static void Put32(NSMutableData *d, uint32_t v) { Put16(d,(uint16_t)v); Put16(d,(uint16_t)(v>>16)); }
@interface ZIPWriter ()
@property (nonatomic, strong) NSMutableArray *entries;
@end
@implementation ZIPWriter
- (instancetype)init { if ((self = [super init])) _entries = [NSMutableArray array]; return self; }
- (void)addFile:(NSString *)path data:(NSData *)data { [self.entries addObject:@{ @"path":path, @"data":data }]; }
- (NSData *)archive {
    NSMutableData *out = [NSMutableData data], *central = [NSMutableData data];
    if (self.entries.count > UINT16_MAX) return nil;
    for (NSDictionary *entry in self.entries) {
        NSData *name = [entry[@"path"] dataUsingEncoding:NSUTF8StringEncoding], *payload = entry[@"data"];
        if (name.length > UINT16_MAX || payload.length > UINT32_MAX || out.length > UINT32_MAX) return nil;
        uint32_t crc = (uint32_t)crc32(0L, Z_NULL, 0);
        crc = (uint32_t)crc32(crc, payload.bytes, (uInt)payload.length);
        uint32_t offset = (uint32_t)out.length, length = (uint32_t)payload.length;
        // ZIP local header. General purpose bit 11 denotes UTF-8 file names.
        Put32(out,0x04034b50); Put16(out,20); Put16(out,0x0800); Put16(out,0); Put16(out,0); Put16(out,0);
        Put32(out,crc); Put32(out,length); Put32(out,length); Put16(out,(uint16_t)name.length); Put16(out,0);
        [out appendData:name]; [out appendData:payload];
        Put32(central,0x02014b50); Put16(central,20); Put16(central,20); Put16(central,0x0800); Put16(central,0);
        Put16(central,0); Put16(central,0); Put32(central,crc); Put32(central,length); Put32(central,length);
        Put16(central,(uint16_t)name.length); Put16(central,0); Put16(central,0); Put16(central,0); Put16(central,0);
        Put32(central,0); Put32(central,offset); [central appendData:name];
    }
    if (out.length + central.length > UINT32_MAX) return nil;
    uint32_t centralOffset = (uint32_t)out.length;
    [out appendData:central];
    Put32(out,0x06054b50); Put16(out,0); Put16(out,0); Put16(out,(uint16_t)self.entries.count);
    Put16(out,(uint16_t)self.entries.count); Put32(out,(uint32_t)central.length); Put32(out,centralOffset); Put16(out,0);
    return out;
}
@end
