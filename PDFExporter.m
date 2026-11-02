#import "PDFExporter.h"
@implementation PDFExporter
+ (NSData *)dataForAttributedString:(NSAttributedString *)text {
    // A4 in PDF points; 20 mm margins. TextKit draws actual glyphs, not a screen image.
    const CGFloat width=595.28, height=841.89, margin=56.69;
    NSTextStorage *storage = [[NSTextStorage alloc] initWithAttributedString:text];
    NSLayoutManager *layout = [[NSLayoutManager alloc] init];
    [storage addLayoutManager:layout];
    NSMutableArray *containers = [NSMutableArray array];
    NSUInteger total = layout.numberOfGlyphs;
    NSUInteger consumed = 0;
    do {
        NSTextContainer *container = [[NSTextContainer alloc] initWithSize:CGSizeMake(width-2*margin,height-2*margin)];
        container.lineFragmentPadding = 0;
        [layout addTextContainer:container];
        [layout ensureLayoutForTextContainer:container];
        NSRange range = [layout glyphRangeForTextContainer:container];
        [containers addObject:container];
        if (NSMaxRange(range) <= consumed && total > consumed) return nil;
        consumed = NSMaxRange(range);
    } while (consumed < total && containers.count < 1000);
    if (consumed < total) return nil;
    NSMutableData *pdf = [NSMutableData data];
    UIGraphicsBeginPDFContextToData(pdf,CGRectMake(0,0,width,height),nil);
    for (NSTextContainer *container in containers) {
        UIGraphicsBeginPDFPage();
        NSRange range = [layout glyphRangeForTextContainer:container];
        CGPoint point = CGPointMake(margin,margin);
        [layout drawBackgroundForGlyphRange:range atPoint:point];
        [layout drawGlyphsForGlyphRange:range atPoint:point];
    }
    UIGraphicsEndPDFContext();
    return pdf;
}
@end
