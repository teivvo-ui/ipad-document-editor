#import "ExportController.h"
#import "DOCXExporter.h"
#import "PDFExporter.h"
#import "DocumentStore.h"
@interface ExportController ()
@property (nonatomic, copy) NSAttributedString *content;
@property (nonatomic, copy) NSString *documentTitle;
@property (nonatomic, strong) UISegmentedControl *formats;
@property (nonatomic, strong) UILabel *status;
@end
@implementation ExportController
- (instancetype)initWithContent:(NSAttributedString *)content title:(NSString *)title {
    if ((self=[super init])) { _content=[content copy]; _documentTitle=[title copy]; self.modalPresentationStyle=UIModalPresentationFormSheet; }
    return self;
}
- (UIButton *)button:(NSString *)title y:(CGFloat)y action:(SEL)action primary:(BOOL)primary {
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem]; b.frame=CGRectMake(30,y,440,44);
    [b setTitle:title forState:UIControlStateNormal]; b.titleLabel.font=[UIFont systemFontOfSize:17 weight:primary ? UIFontWeightSemibold : UIFontWeightRegular];
    if (primary) { b.backgroundColor=[UIColor colorWithRed:.14 green:.32 blue:.55 alpha:1]; [b setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal]; b.layer.cornerRadius=5; }
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside]; [self.view addSubview:b]; return b;
}
- (void)viewDidLoad {
    [super viewDidLoad]; self.view.backgroundColor=[UIColor whiteColor]; self.preferredContentSize=CGSizeMake(500,310);
    UILabel *heading=[[UILabel alloc] initWithFrame:CGRectMake(30,20,440,34)]; heading.text=@"Exportar documento"; heading.font=[UIFont boldSystemFontOfSize:22]; [self.view addSubview:heading];
    self.formats=[[UISegmentedControl alloc] initWithItems:@[@"Word .docx",@"PDF .pdf",@"RTF .rtf",@"TXT .txt"]];
    self.formats.frame=CGRectMake(30,66,440,34); self.formats.selectedSegmentIndex=0; [self.view addSubview:self.formats];
    [self button:@"Exportar por AirDrop" y:116 action:@selector(share:) primary:YES];
    [self button:@"Compartir con otras apps" y:166 action:@selector(share:) primary:NO];
    [self button:@"Guardar copia local" y:210 action:@selector(saveCopy:) primary:NO];
    self.status=[[UILabel alloc] initWithFrame:CGRectMake(30,260,440,35)]; self.status.font=[UIFont systemFontOfSize:12]; self.status.textColor=[UIColor grayColor]; self.status.numberOfLines=2;
    self.status.text=@"AirDrop se elige en el panel de iOS. Si no aparece, podés usar las demás opciones."; [self.view addSubview:self.status];
}
- (NSURL *)generate:(BOOL)permanent {
    NSInteger i=self.formats.selectedSegmentIndex;
    NSData *data=nil;
    NSString *ext=@[@"docx",@"pdf",@"rtf",@"txt"][i];
    if (i==0) data=[DOCXExporter dataForAttributedString:self.content title:self.documentTitle];
    else if (i==1) data=[PDFExporter dataForAttributedString:self.content];
    else if (i==2) data=[self.content dataFromRange:NSMakeRange(0,self.content.length) documentAttributes:@{NSDocumentTypeDocumentAttribute:NSRTFTextDocumentType} error:nil];
    else data=[self.content.string dataUsingEncoding:NSUTF8StringEncoding];
    if (!data.length) { self.status.text=@"No se pudo generar el archivo."; return nil; }
    NSCharacterSet *bad=[NSCharacterSet characterSetWithCharactersInString:@"/\\:?*\"<>|\n\r"];
    NSString *name=[[self.documentTitle componentsSeparatedByCharactersInSet:bad] componentsJoinedByString:@"-"];
    if (!name.length) name=@"Documento";
    NSURL *dir=permanent ? [[DocumentStore shared] exportsDirectory] : [NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
    NSString *filename=[NSString stringWithFormat:@"%@-%@.%@",name,[[NSUUID UUID] UUIDString],ext];
    NSURL *url=[dir URLByAppendingPathComponent:filename];
    NSError *error=nil;
    if (![data writeToURL:url options:NSDataWritingAtomic error:&error]) { self.status.text=error.localizedDescription ?: @"Error al guardar."; return nil; }
    return url;
}
- (void)share:(id)sender {
    NSURL *url=[self generate:NO]; if (!url) return;
    UIViewController *presenter=self.presentingViewController;
    [self dismissViewControllerAnimated:YES completion:^{
        UIActivityViewController *sheet=[[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
        UIPopoverPresentationController *popover=sheet.popoverPresentationController;
        if (popover) { popover.sourceView=presenter.view; popover.sourceRect=CGRectMake(CGRectGetMidX(presenter.view.bounds),40,1,1); popover.permittedArrowDirections=0; }
        [presenter presentViewController:sheet animated:YES completion:nil];
    }];
}
- (void)saveCopy:(id)sender {
    NSURL *url=[self generate:YES]; if (url) self.status.text=[NSString stringWithFormat:@"Copia guardada en Documents/Exports: %@",url.lastPathComponent];
}
@end
