#import <UIKit/UIKit.h>
@interface DocumentStore : NSObject
+ (instancetype)shared;
- (NSArray *)documentsInFolder:(NSString *)folder search:(NSString *)query trash:(BOOL)trash;
- (NSArray *)folders;
- (NSString *)createFolder:(NSString *)name;
- (NSDictionary *)createDocumentInFolder:(NSString *)folder;
- (NSDictionary *)documentWithID:(NSString *)identifier;
- (NSAttributedString *)loadDocument:(NSString *)identifier error:(NSError **)error;
- (BOOL)saveDocument:(NSAttributedString *)content identifier:(NSString *)identifier error:(NSError **)error;
- (void)renameDocument:(NSString *)identifier title:(NSString *)title;
- (void)moveDocument:(NSString *)identifier folder:(NSString *)folder;
- (NSDictionary *)duplicateDocument:(NSString *)identifier;
- (void)trashDocument:(NSString *)identifier;
- (void)restoreDocument:(NSString *)identifier;
- (void)deleteDocumentForever:(NSString *)identifier;
- (NSURL *)exportsDirectory;
@end
