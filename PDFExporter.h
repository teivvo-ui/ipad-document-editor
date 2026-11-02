#import <UIKit/UIKit.h>
@interface PDFExporter : NSObject
+ (NSData *)dataForAttributedString:(NSAttributedString *)text;
@end
