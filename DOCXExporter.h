#import <UIKit/UIKit.h>
@interface DOCXExporter : NSObject
+ (NSData *)dataForAttributedString:(NSAttributedString *)text title:(NSString *)title;
@end
