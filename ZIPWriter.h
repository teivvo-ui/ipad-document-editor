#import <Foundation/Foundation.h>
@interface ZIPWriter : NSObject
- (void)addFile:(NSString *)path data:(NSData *)data;
- (NSData *)archive;
@end
