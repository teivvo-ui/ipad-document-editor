#import "DOCXExporter.h"
#import "ZIPWriter.h"
#import <math.h>

static NSString *EscapeXML(NSString *s) {
    NSMutableString *out = [NSMutableString stringWithCapacity:s.length];
    for (NSUInteger i=0; i<s.length; i++) {
        unichar c = [s characterAtIndex:i];
        if (c == '&') [out appendString:@"&amp;"];
        else if (c == '<') [out appendString:@"&lt;"];
        else if (c == '>') [out appendString:@"&gt;"];
        else if (c == '"') [out appendString:@"&quot;"];
        else if (c == '\'') [out appendString:@"&apos;"];
        else if (c >= 0x20 || c == '\t') [out appendFormat:@"%C",c];
    }
    return out;
}
static NSData *UTF8(NSString *s) { return [s dataUsingEncoding:NSUTF8StringEncoding]; }
static NSString *RunXML(NSString *value, NSDictionary *attrs) {
    UIFont *font = attrs[NSFontAttributeName] ?: [UIFont fontWithName:@"Helvetica" size:12];
    NSString *name = font.familyName ?: @"Helvetica";
    UIFontDescriptorSymbolicTraits traits = font.fontDescriptor.symbolicTraits;
    BOOL bold = (traits & UIFontDescriptorTraitBold) != 0;
    BOOL italic = (traits & UIFontDescriptorTraitItalic) != 0;
    BOOL underline = [attrs[NSUnderlineStyleAttributeName] integerValue] != 0;
    NSMutableString *r = [NSMutableString stringWithFormat:@"<w:r><w:rPr><w:rFonts w:ascii=\"%@\" w:hAnsi=\"%@\"/>", EscapeXML(name), EscapeXML(name)];
    if (bold) [r appendString:@"<w:b/>"];
    if (italic) [r appendString:@"<w:i/>"];
    if (underline) [r appendString:@"<w:u w:val=\"single\"/>"];
    [r appendFormat:@"<w:sz w:val=\"%ld\"/>",(long)lround(font.pointSize*2)];
    [r appendString:@"</w:rPr>"];
    NSArray *pieces = [value componentsSeparatedByString:@"\u2028"];
    for (NSUInteger i=0; i<pieces.count; i++) {
        if (i) [r appendString:@"<w:br/>"];
        if ([pieces[i] length]) [r appendFormat:@"<w:t xml:space=\"preserve\">%@</w:t>", EscapeXML(pieces[i])];
    }
    [r appendString:@"</w:r>"];
    return r;
}
@implementation DOCXExporter
+ (NSData *)dataForAttributedString:(NSAttributedString *)text title:(NSString *)title {
    NSMutableString *body = [NSMutableString string];
    NSString *plain = text.string ?: @"";
    NSUInteger start = 0;
    while (start <= plain.length) {
        NSRange newline = [plain rangeOfString:@"\n" options:0 range:NSMakeRange(start,plain.length-start)];
        NSUInteger end = newline.location == NSNotFound ? plain.length : newline.location;
        NSRange para = NSMakeRange(start,end-start);
        NSDictionary *first = plain.length ? [text attributesAtIndex:MIN(start,plain.length-1) effectiveRange:NULL] : @{};
        NSParagraphStyle *style = first[NSParagraphStyleAttributeName];
        NSString *align = @"left";
        if (style.alignment == NSTextAlignmentCenter) align = @"center";
        else if (style.alignment == NSTextAlignmentRight) align = @"right";
        else if (style.alignment == NSTextAlignmentJustified) align = @"both";
        UIFont *firstFont = first[NSFontAttributeName];
        NSString *fragment = [plain substringWithRange:para];
        NSInteger listID = 0; NSUInteger markerLength = 0;
        if ([fragment hasPrefix:@"•\t"]) { listID=1; markerLength=2; }
        else {
            NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"^[0-9]+\\.\\t" options:0 error:nil];
            NSTextCheckingResult *match = [re firstMatchInString:fragment options:0 range:NSMakeRange(0,fragment.length)];
            if (match) { listID=2; markerLength=match.range.length; }
        }
        [body appendString:@"<w:p><w:pPr>"];
        if (firstFont.pointSize >= 18 && !listID) [body appendString:@"<w:pStyle w:val=\"Heading1\"/>"];
        if (listID) [body appendFormat:@"<w:numPr><w:ilvl w:val=\"0\"/><w:numId w:val=\"%ld\"/></w:numPr>",(long)listID];
        [body appendFormat:@"<w:jc w:val=\"%@\"/>",align];
        [body appendString:@"</w:pPr>"];
        NSUInteger contentStart = start+markerLength;
        if (contentStart < end) {
            NSRange content = NSMakeRange(contentStart,end-contentStart);
            [text enumerateAttributesInRange:content options:0 usingBlock:^(NSDictionary *attrs, NSRange range, BOOL *stop) {
                [body appendString:RunXML([plain substringWithRange:range],attrs)];
            }];
        }
        [body appendString:@"</w:p>"];
        if (newline.location == NSNotFound) break;
        start = end+1;
    }
    NSString *document = [NSString stringWithFormat:@"<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><w:document xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\"><w:body>%@<w:sectPr><w:pgSz w:w=\"11906\" w:h=\"16838\"/><w:pgMar w:top=\"1134\" w:right=\"1134\" w:bottom=\"1134\" w:left=\"1134\" w:header=\"0\" w:footer=\"0\" w:gutter=\"0\"/></w:sectPr></w:body></w:document>",body];
    NSString *numbering = @"<?xml version=\"1.0\" encoding=\"UTF-8\"?><w:numbering xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\"><w:abstractNum w:abstractNumId=\"1\"><w:multiLevelType w:val=\"singleLevel\"/><w:lvl w:ilvl=\"0\"><w:start w:val=\"1\"/><w:numFmt w:val=\"bullet\"/><w:lvlText w:val=\"•\"/><w:lvlJc w:val=\"left\"/></w:lvl></w:abstractNum><w:abstractNum w:abstractNumId=\"2\"><w:multiLevelType w:val=\"singleLevel\"/><w:lvl w:ilvl=\"0\"><w:start w:val=\"1\"/><w:numFmt w:val=\"decimal\"/><w:lvlText w:val=\"%1.\"/><w:lvlJc w:val=\"left\"/></w:lvl></w:abstractNum><w:num w:numId=\"1\"><w:abstractNumId w:val=\"1\"/></w:num><w:num w:numId=\"2\"><w:abstractNumId w:val=\"2\"/></w:num></w:numbering>";
    NSString *styles = @"<?xml version=\"1.0\" encoding=\"UTF-8\"?><w:styles xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\"><w:style w:type=\"paragraph\" w:default=\"1\" w:styleId=\"Normal\"><w:name w:val=\"Normal\"/></w:style><w:style w:type=\"paragraph\" w:styleId=\"Heading1\"><w:name w:val=\"heading 1\"/><w:basedOn w:val=\"Normal\"/><w:qFormat/><w:rPr><w:b/><w:sz w:val=\"40\"/></w:rPr></w:style></w:styles>";
    NSString *types = @"<?xml version=\"1.0\" encoding=\"UTF-8\"?><Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/word/document.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml\"/><Override PartName=\"/word/numbering.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml\"/><Override PartName=\"/word/styles.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml\"/></Types>";
    NSString *rels = @"<?xml version=\"1.0\" encoding=\"UTF-8\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"word/document.xml\"/></Relationships>";
    NSString *wordRels = @"<?xml version=\"1.0\" encoding=\"UTF-8\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/numbering\" Target=\"numbering.xml\"/><Relationship Id=\"rId2\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles\" Target=\"styles.xml\"/></Relationships>";
    ZIPWriter *zip = [[ZIPWriter alloc] init];
    [zip addFile:@"[Content_Types].xml" data:UTF8(types)]; [zip addFile:@"_rels/.rels" data:UTF8(rels)];
    [zip addFile:@"word/document.xml" data:UTF8(document)]; [zip addFile:@"word/numbering.xml" data:UTF8(numbering)]; [zip addFile:@"word/styles.xml" data:UTF8(styles)];
    [zip addFile:@"word/_rels/document.xml.rels" data:UTF8(wordRels)];
    return [zip archive];
}
@end
