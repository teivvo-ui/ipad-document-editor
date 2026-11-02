#import "DocumentStore.h"

@interface DocumentStore ()
@property (nonatomic, strong) NSMutableArray *records;
@property (nonatomic, strong) NSMutableArray *folderNames;
@property (nonatomic, strong) NSURL *root;
@end

@implementation DocumentStore
+ (instancetype)shared { static DocumentStore *s; static dispatch_once_t once; dispatch_once(&once, ^{ s = [[self alloc] init]; }); return s; }
- (instancetype)init {
    if ((self = [super init])) {
        NSURL *docs = [[[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask] firstObject];
        _root = [docs URLByAppendingPathComponent:@"MiniWriter" isDirectory:YES];
        [[NSFileManager defaultManager] createDirectoryAtURL:_root withIntermediateDirectories:YES attributes:nil error:nil];
        NSDictionary *index = [NSDictionary dictionaryWithContentsOfURL:[_root URLByAppendingPathComponent:@"index.plist"]];
        _records = [NSMutableArray array];
        for (NSDictionary *item in index[@"documents"]) [_records addObject:[item mutableCopy]];
        _folderNames = [index[@"folders"] mutableCopy] ?: [NSMutableArray array];
        // Atomic RTF may have reached disk even if the index update did not.
        for (NSURL *file in [[NSFileManager defaultManager] contentsOfDirectoryAtURL:_root includingPropertiesForKeys:nil options:0 error:nil]) {
            if (![[[file pathExtension] lowercaseString] isEqualToString:@"rtf"]) continue;
            NSString *identifier=[[file lastPathComponent] stringByDeletingPathExtension];
            BOOL indexed=NO;
            for (NSDictionary *item in _records) if ([item[@"id"] isEqualToString:identifier]) { indexed=YES; break; }
            if (!indexed) [_records addObject:[@{@"id":identifier, @"title":@"Documento recuperado", @"folder":@"", @"modified":[NSDate date], @"trashed":@NO} mutableCopy]];
        }
        [self persistIndex:NULL];
    }
    return self;
}
- (NSURL *)fileURL:(NSString *)identifier { return [self.root URLByAppendingPathComponent:[identifier stringByAppendingString:@".rtf"]]; }
- (BOOL)persistIndex:(NSError **)error {
    NSDictionary *index = @{@"documents":self.records, @"folders":self.folderNames};
    NSData *plist = [NSPropertyListSerialization dataWithPropertyList:index format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];
    return plist && [plist writeToURL:[self.root URLByAppendingPathComponent:@"index.plist"] options:NSDataWritingAtomic error:error];
}
- (NSArray *)folders { return [self.folderNames copy]; }
- (NSString *)createFolder:(NSString *)name {
    NSString *clean = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!clean.length || [self.folderNames containsObject:clean]) return nil;
    [self.folderNames addObject:clean]; [self persistIndex:NULL]; return clean;
}
- (NSArray *)documentsInFolder:(NSString *)folder search:(NSString *)query trash:(BOOL)trash {
    NSMutableArray *result = [NSMutableArray array];
    for (NSDictionary *d in self.records) {
        if ([d[@"trashed"] boolValue] != trash) continue;
        if (!trash && folder && ![d[@"folder"] isEqualToString:folder]) continue;
        if (query.length && [d[@"title"] rangeOfString:query options:NSCaseInsensitiveSearch|NSDiacriticInsensitiveSearch].location == NSNotFound) continue;
        [result addObject:[d copy]];
    }
    [result sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) { return [b[@"modified"] compare:a[@"modified"]]; }];
    return result;
}
- (NSDictionary *)createDocumentInFolder:(NSString *)folder {
    NSString *identifier = [[NSUUID UUID] UUIDString];
    NSMutableDictionary *record = [@{@"id":identifier, @"title":@"Documento sin título", @"folder":folder ?: @"", @"modified":[NSDate date], @"trashed":@NO} mutableCopy];
    [self.records addObject:record];
    NSAttributedString *empty = [[NSAttributedString alloc] initWithString:@"" attributes:@{NSFontAttributeName:[UIFont fontWithName:@"Helvetica" size:12]}];
    NSError *error; if (![self saveDocument:empty identifier:identifier error:&error]) { [self.records removeObject:record]; return nil; }
    return [record copy];
}
- (NSMutableDictionary *)mutableRecord:(NSString *)identifier {
    for (NSMutableDictionary *r in self.records) if ([r[@"id"] isEqualToString:identifier]) return r;
    return nil;
}
- (NSDictionary *)documentWithID:(NSString *)identifier { return [[self mutableRecord:identifier] copy]; }
- (NSAttributedString *)loadDocument:(NSString *)identifier error:(NSError **)error {
    NSData *data = [NSData dataWithContentsOfURL:[self fileURL:identifier] options:0 error:error];
    if (!data) return nil;
    return [[NSAttributedString alloc] initWithData:data options:@{NSDocumentTypeDocumentAttribute:NSRTFTextDocumentType} documentAttributes:NULL error:error];
}
- (BOOL)saveDocument:(NSAttributedString *)content identifier:(NSString *)identifier error:(NSError **)error {
    if (![self mutableRecord:identifier]) return NO;
    NSData *rtf = [content dataFromRange:NSMakeRange(0, content.length) documentAttributes:@{NSDocumentTypeDocumentAttribute:NSRTFTextDocumentType} error:error];
    if (!rtf && content.length==0) rtf=[@"{\\rtf1\\ansi\\deff0\\uc1 }" dataUsingEncoding:NSUTF8StringEncoding];
    if (!rtf || ![rtf writeToURL:[self fileURL:identifier] options:NSDataWritingAtomic error:error]) return NO;
    [self mutableRecord:identifier][@"modified"] = [NSDate date]; return [self persistIndex:error];
}
- (void)renameDocument:(NSString *)identifier title:(NSString *)title {
    NSString *clean = [title stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (clean.length) { [self mutableRecord:identifier][@"title"] = clean; [self persistIndex:NULL]; }
}
- (void)moveDocument:(NSString *)identifier folder:(NSString *)folder { [self mutableRecord:identifier][@"folder"] = folder ?: @""; [self persistIndex:NULL]; }
- (NSDictionary *)duplicateDocument:(NSString *)identifier {
    NSMutableDictionary *source = [self mutableRecord:identifier]; if (!source) return nil;
    NSString *newID = [[NSUUID UUID] UUIDString];
    NSURL *from = [self fileURL:identifier], *to = [self fileURL:newID];
    if (![[NSFileManager defaultManager] copyItemAtURL:from toURL:to error:nil]) return nil;
    NSMutableDictionary *copy = [source mutableCopy]; copy[@"id"] = newID; copy[@"title"] = [source[@"title"] stringByAppendingString:@" copia"]; copy[@"modified"] = [NSDate date]; copy[@"trashed"] = @NO;
    [self.records addObject:copy]; [self persistIndex:NULL]; return [copy copy];
}
- (void)trashDocument:(NSString *)identifier { [self mutableRecord:identifier][@"trashed"] = @YES; [self persistIndex:NULL]; }
- (void)restoreDocument:(NSString *)identifier { [self mutableRecord:identifier][@"trashed"] = @NO; [self persistIndex:NULL]; }
- (void)deleteDocumentForever:(NSString *)identifier {
    NSMutableDictionary *r = [self mutableRecord:identifier]; if (!r) return;
    [[NSFileManager defaultManager] removeItemAtURL:[self fileURL:identifier] error:nil];
    [self.records removeObject:r]; [self persistIndex:NULL];
}
- (NSURL *)exportsDirectory {
    NSURL *url = [[self.root URLByDeletingLastPathComponent] URLByAppendingPathComponent:@"Exports" isDirectory:YES];
    [[NSFileManager defaultManager] createDirectoryAtURL:url withIntermediateDirectories:YES attributes:nil error:nil]; return url;
}
@end
